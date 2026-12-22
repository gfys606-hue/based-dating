import OpenAI from "openai";
import { createClient } from "@supabase/supabase-js";
import { config } from "./config.js";
import { BRAND } from "./brand.js";
import {
  recentOwnMedia,
  commentsOn,
  replyToComment,
  recentConversations,
  lookupProfile
} from "./ig-api.js";

const openai = new OpenAI({ apiKey: config.openaiKey });
const supabase = createClient(config.supabaseUrl, config.supabaseKey);

type Assessment = { fitScore: number; fitNotes: string; dmDraft: string | null };

/**
 * NOTE on scope: unlike X, Instagram's Graph API has no "search mentions of my account across
 * the whole platform" endpoint, and Meta's platform rules forbid a business account from
 * opening a DM with a stranger who hasn't contacted it first. So this covers the two sources
 * that ARE both pollable and compliant:
 *   1. Comments on Based's own posts (anyone commenting is fair game for a public reply + a
 *      scored, drafted DM for later — never sent until Dane approves it).
 *   2. People who have already DMed Based first (a drafted reply only, inside the existing
 *      conversation — never a cold-opened DM).
 * Catching someone who *tags/mentions* Based in their own post requires a webhook receiver
 * (Meta pushes a "mentions" field to a subscribed HTTPS endpoint — it can't be polled), which
 * is different infrastructure than the cron-job scripts this repo runs. Documented as a
 * follow-up in README.md rather than silently skipped.
 */

async function assess(input: {
  source: "comment" | "dm";
  username: string;
  text: string;
}): Promise<Assessment> {
  const prompt = `
You are helping find potential members for ${BRAND.name} (${BRAND.site}), by looking at people
who have ${input.source === "comment" ? "commented on one of its Instagram posts" : "sent its Instagram account a direct message"}.

Brand and who it's for:
${JSON.stringify(BRAND, null, 2)}

Based is invite-only and currently only open in Calgary, Alberta. The best-fit candidates are
builders, founders, and people with serious ideas or projects in progress — NOT passive
lurkers, and not people who just happened to leave one low-signal comment or message.
Calgary / Alberta location is a strong positive signal but not a hard requirement — being an
exceptional overall fit can outweigh an unknown or non-Calgary location, since the door may open
to their city later. Instagram rarely exposes a bio or location for these calls, so judge mostly
from what they actually wrote.

Handle: @${input.username}
What they wrote: "${input.text}"

Return ONLY this JSON, no other text:
{
  "fit_score": <0-10 integer>,
  "fit_notes": "<one short sentence on why, for a human reviewing this later>",
  "dm_draft": "<a short (under 400 character), warm, specific, non-generic invite DM referencing something real from what they wrote — in Based's voice (direct, confident, not desperate, no hashtags, no hard sell) — OR null if fit_score is below 7>"
}
`;

  const response = await openai.responses.create({ model: config.model, input: prompt });
  const raw = response.output_text.trim().replace(/^```json\s*|```$/g, "");
  const parsed = JSON.parse(raw) as { fit_score: number; fit_notes: string; dm_draft: string | null };
  return { fitScore: parsed.fit_score, fitNotes: parsed.fit_notes, dmDraft: parsed.dm_draft ?? null };
}

async function alreadyKnown(igUserIds: string[]): Promise<Set<string>> {
  if (!igUserIds.length) return new Set();
  const { data, error } = await supabase.from("ig_scout_candidates").select("ig_user_id").in("ig_user_id", igUserIds);
  if (error) throw error;
  return new Set((data ?? []).map(r => r.ig_user_id as string));
}

async function scoutComments() {
  const since = Date.now() - config.scoutLookbackHours * 60 * 60 * 1000;
  const media = await recentOwnMedia(config.scoutMediaLookback);

  const candidates: { commentId: string; mediaId: string; igsid: string; username: string; text: string }[] = [];
  for (const m of media) {
    const comments = await commentsOn(m.id);
    for (const c of comments) {
      if (!c.from?.id || new Date(c.timestamp).getTime() < since) continue;
      candidates.push({
        commentId: c.id,
        mediaId: m.id,
        igsid: c.from.id,
        username: c.username || c.from.username || c.from.id,
        text: c.text
      });
    }
  }

  const known = await alreadyKnown(candidates.map(c => c.igsid));
  const seenThisRun = new Set<string>();
  let repliesThisRun = 0;
  let inserted = 0;

  for (const c of candidates) {
    if (known.has(c.igsid) || seenThisRun.has(c.igsid)) continue;
    seenThisRun.add(c.igsid);

    let assessment: Assessment;
    try {
      assessment = await assess({ source: "comment", username: c.username, text: c.text });
    } catch (err) {
      console.error(`Skipping comment from @${c.username} — couldn't assess: ${err}`);
      continue;
    }

    let repliedAt: string | null = null;
    if (assessment.fitScore >= config.scoutMinScoreToReply && repliesThisRun < config.scoutMaxRepliesPerRun) {
      try {
        // Short, public, on-brand acknowledgement — never the invite itself. The invite only
        // ever goes out as a DM, and only after Dane approves it.
        await replyToComment(c.commentId, "Appreciate you — good to see builders paying attention.");
        repliedAt = new Date().toISOString();
        repliesThisRun++;
      } catch (err) {
        console.error(`Reply to @${c.username} failed (continuing): ${err}`);
      }
    }

    const { error } = await supabase.from("ig_scout_candidates").insert({
      ig_user_id: c.igsid,
      ig_username: c.username,
      source: "comment",
      source_post_id: c.commentId,
      source_text: c.text,
      fit_score: assessment.fitScore,
      fit_notes: assessment.fitNotes,
      dm_draft: assessment.dmDraft,
      status: "drafted",
      replied_publicly_at: repliedAt
    });
    if (error) {
      console.error(`Couldn't save @${c.username}: ${error.message}`);
      continue;
    }
    inserted++;
  }

  console.log(`Scout (comments): ${inserted} new candidate(s), ${repliesThisRun} public repl${repliesThisRun === 1 ? "y" : "ies"} sent.`);
}

async function scoutOpenConversations() {
  const conversations = await recentConversations(config.scoutMaxConversationsPerRun);

  const prospects: { igsid: string; username: string; text: string }[] = [];
  for (const convo of conversations) {
    const messages = convo.messages?.data ?? [];
    const last = messages[0]; // Graph API returns newest first within a conversation
    if (!last?.from?.id || last.from.id === config.ig.businessId) continue; // last word was already ours
    if (!last.message) continue;
    prospects.push({ igsid: last.from.id, username: last.from.username || last.from.id, text: last.message });
  }

  const known = await alreadyKnown(prospects.map(p => p.igsid));
  let inserted = 0;

  for (const p of prospects) {
    if (known.has(p.igsid)) continue;

    let assessment: Assessment;
    try {
      assessment = await assess({ source: "dm", username: p.username, text: p.text });
    } catch (err) {
      console.error(`Skipping DM from @${p.username} — couldn't assess: ${err}`);
      continue;
    }

    const profile = await lookupProfile(p.igsid);

    const { error } = await supabase.from("ig_scout_candidates").insert({
      ig_user_id: p.igsid,
      ig_username: profile.username || p.username,
      source: "dm",
      source_post_id: null,
      source_text: p.text,
      fit_score: assessment.fitScore,
      fit_notes: assessment.fitNotes,
      dm_draft: assessment.dmDraft,
      status: "drafted"
    });
    if (error) {
      console.error(`Couldn't save @${p.username}: ${error.message}`);
      continue;
    }
    inserted++;
  }

  console.log(`Scout (open DMs): ${inserted} new candidate(s) recorded.`);
}

async function main() {
  await scoutComments();
  await scoutOpenConversations();
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
