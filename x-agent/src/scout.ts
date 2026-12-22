import OpenAI from "openai";
import { createClient } from "@supabase/supabase-js";
import { config } from "./config.js";
import { BRAND } from "./brand.js";
import { buildOAuth1Header, percentEncode } from "./x-oauth1.js";

const openai = new OpenAI({ apiKey: config.openaiKey });
const supabase = createClient(config.supabaseUrl, config.supabaseKey);

type XUser = {
  id: string;
  username: string;
  name: string;
  description?: string;
  location?: string;
};

type XMention = {
  id: string;
  author_id: string;
  text: string;
};

function xGet(url: string, queryParams: Record<string, string>) {
  const authHeader = buildOAuth1Header("GET", url, queryParams, config.xCredentials);
  const query = Object.entries(queryParams)
    .map(([key, value]) => `${percentEncode(key)}=${percentEncode(value)}`)
    .join("&");
  return fetch(`${url}?${query}`, { headers: { Authorization: authHeader } });
}

async function xGetJson<T>(url: string, queryParams: Record<string, string>): Promise<T> {
  const response = await xGet(url, queryParams);
  const body = await response.json();
  if (!response.ok) throw new Error(`X API ${response.status} on ${url}: ${JSON.stringify(body)}`);
  return body as T;
}

async function me(): Promise<XUser> {
  const body = await xGetJson<{ data: XUser }>("https://api.x.com/2/users/me", {});
  return body.data;
}

/** Recent mentions of the Based account, with the mentioning user's profile inlined. */
async function recentMentions(userId: string, sinceISO: string): Promise<{ mentions: XMention[]; usersById: Map<string, XUser> }> {
  const body = await xGetJson<{
    data?: XMention[];
    includes?: { users?: XUser[] };
  }>(`https://api.x.com/2/users/${userId}/mentions`, {
    start_time: sinceISO,
    max_results: "25",
    expansions: "author_id",
    "tweet.fields": "author_id",
    "user.fields": "description,location"
  });
  const usersById = new Map((body.includes?.users ?? []).map(u => [u.id, u]));
  return { mentions: body.data ?? [], usersById };
}

async function replyTo(tweetId: string, text: string): Promise<string> {
  const url = "https://api.x.com/2/tweets";
  const authHeader = buildOAuth1Header("POST", url, {}, config.xCredentials);
  const response = await fetch(url, {
    method: "POST",
    headers: { Authorization: authHeader, "Content-Type": "application/json" },
    body: JSON.stringify({ text, reply: { in_reply_to_tweet_id: tweetId } })
  });
  const body = await response.json();
  if (!response.ok) throw new Error(`X API ${response.status}: ${JSON.stringify(body)}`);
  return body.data.id as string;
}

type Assessment = { fitScore: number; fitNotes: string; dmDraft: string | null };

/**
 * One call does three jobs: score fit (0-10), explain why in one line, and — only if the fit
 * is strong — draft a short, non-generic invite DM in Based's voice. Below-threshold candidates
 * still get recorded (fitScore + fitNotes) so Dane can see what Scout is seeing and tune things,
 * they just don't get a drafted DM or a reply.
 */
async function assess(candidate: XUser, mentionText: string): Promise<Assessment> {
  const prompt = `
You are helping find potential members for ${BRAND.name} (${BRAND.site}), by looking at people
who have mentioned its X account.

Brand and who it's for:
${JSON.stringify(BRAND, null, 2)}

Based is invite-only and currently only open in Calgary, Alberta. The best-fit candidates are
builders, founders, and people with serious ideas or projects in progress — NOT passive
lurkers, and not people who just happened to reply once with no real signal of being a builder.
Calgary / Alberta location is a strong positive signal but not a hard requirement — being an
exceptional overall fit can outweigh an unknown or non-Calgary location, since the door may open
to their city later.

Candidate's X profile:
- Handle: @${candidate.username}
- Display name: ${candidate.name}
- Bio: ${candidate.description || "(none)"}
- Location (self-reported, may be blank or a joke): ${candidate.location || "(none)"}

The post where they mentioned the account:
"${mentionText}"

Return ONLY this JSON, no other text:
{
  "fit_score": <0-10 integer>,
  "fit_notes": "<one short sentence on why, for a human reviewing this later>",
  "dm_draft": "<a short (under 400 character), warm, specific, non-generic invite DM referencing something real from their bio/post — in Based's voice (direct, confident, not desperate, no hashtags, no hard sell) — OR null if fit_score is below 7>"
}
`;

  const response = await openai.responses.create({ model: config.model, input: prompt });
  const raw = response.output_text.trim().replace(/^```json\s*|```$/g, "");
  const parsed = JSON.parse(raw) as { fit_score: number; fit_notes: string; dm_draft: string | null };
  return { fitScore: parsed.fit_score, fitNotes: parsed.fit_notes, dmDraft: parsed.dm_draft ?? null };
}

async function main() {
  const self = await me();
  const since = new Date(Date.now() - config.scoutLookbackHours * 60 * 60 * 1000).toISOString();

  const { mentions, usersById } = await recentMentions(self.id, since);
  if (!mentions.length) {
    console.log("No new mentions in the lookback window.");
    return;
  }

  // One candidate per author — their most recent mention is enough signal.
  const latestByAuthor = new Map<string, XMention>();
  for (const m of mentions) {
    if (m.author_id === self.id) continue; // ignore the account's own tweets/replies
    latestByAuthor.set(m.author_id, m);
  }

  const { data: known, error: knownError } = await supabase
    .from("scout_candidates")
    .select("x_user_id")
    .in("x_user_id", Array.from(latestByAuthor.keys()));
  if (knownError) throw knownError;
  const alreadyKnown = new Set((known ?? []).map(r => r.x_user_id as string));

  let repliesThisRun = 0;
  let inserted = 0;

  for (const [authorId, mention] of latestByAuthor) {
    if (alreadyKnown.has(authorId)) continue;
    const profile = usersById.get(authorId);
    if (!profile) continue;

    let assessment: Assessment;
    try {
      assessment = await assess(profile, mention.text);
    } catch (err) {
      console.error(`Skipping @${profile.username} — couldn't assess: ${err}`);
      continue;
    }

    let repliedAt: string | null = null;
    if (assessment.fitScore >= config.scoutMinScoreToReply && repliesThisRun < config.scoutMaxRepliesPerRun) {
      try {
        // Short, public, on-brand acknowledgement — never the invite itself. The invite only
        // ever goes out as a DM, and only after Dane approves it.
        await replyTo(mention.id, "Appreciate the mention — good to see builders paying attention.");
        repliedAt = new Date().toISOString();
        repliesThisRun++;
      } catch (err) {
        console.error(`Reply to @${profile.username} failed (continuing): ${err}`);
      }
    }

    const { error: insertError } = await supabase.from("scout_candidates").insert({
      x_user_id: authorId,
      x_handle: profile.username,
      name: profile.name,
      bio: profile.description ?? null,
      location: profile.location ?? null,
      source: "mention",
      source_post_id: mention.id,
      fit_score: assessment.fitScore,
      fit_notes: assessment.fitNotes,
      dm_draft: assessment.dmDraft,
      status: "drafted",
      replied_publicly_at: repliedAt
    });
    if (insertError) {
      console.error(`Couldn't save @${profile.username}: ${insertError.message}`);
      continue;
    }
    inserted++;
  }

  console.log(`Scout: ${inserted} new candidate(s) recorded, ${repliesThisRun} public repl${repliesThisRun === 1 ? "y" : "ies"} sent.`);
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
