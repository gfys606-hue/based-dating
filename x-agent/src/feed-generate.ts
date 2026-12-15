// Daily refresh for the in-app feed (Home + Discover): generates a handful of new posts
// to the `posts` table, about 3 in 4 scrappy/unconventional builder stories and 1 in 4
// latest-tech/invention posts, authored by existing non-admin members (never the owner --
// Home hides your own posts from yourself). Doesn't touch X/Twitter at all; kept separate
// from the rest of this package's config so it needs none of the X credentials.
import "dotenv/config";
import OpenAI from "openai";
import { createClient } from "@supabase/supabase-js";

function required(name: string): string {
  const value = process.env[name];
  if (!value) throw new Error(`Missing ${name} in .env`);
  return value;
}

const openaiKey = required("OPENAI_API_KEY");
const supabaseUrl = required("SUPABASE_URL");
const supabaseKey = required("SUPABASE_SERVICE_ROLE_KEY");
const model = process.env.MODEL || "gpt-5";
const postsPerDay = Number(process.env.FEED_POSTS_PER_DAY || 4);
// Keep the same mix the cold-start seed used: mostly scrappy builder stories, a quarter
// latest-tech/invention headlines.
const BUILDER_SHARE = 0.75;

const openai = new OpenAI({ apiKey: openaiKey });
const supabase = createClient(supabaseUrl, supabaseKey);

// Topics that actually exist in the `topics` table and fit this content (confirmed against
// the migrations that seed it -- see 20260926000001_schema.sql and 20261025000047_custom_topics.sql).
const TOPIC_SLUGS = [
  "diy", "agriculture", "robotics", "space", "energy-tech", "product-design", "ai", "startups",
  "gadgets", "small-business", "evs", "entrepreneurship", "data", "side-hustles", "software",
  "cybersecurity", "tech",
];

async function generateOne(kind: "builder" | "tech"): Promise<string> {
  const brief =
    kind === "builder"
      ? `Write about ONE real-feeling story of an ordinary person (or two), not a company and not ` +
        `a big lab, solving a real problem themselves in a scrappy, unconventional way. Think: a $40 ` +
        `DIY water filter, a pollinating drone built from a hobby quadcopter, a mechanic converting ` +
        `trucks to electric with salvaged battery packs, a nurse building her own $20 diagnostic kit. ` +
        `Specific and concrete -- never generic "someone built an app" filler.`
      : `Write about ONE real, well-known recent advance in technology or invention -- space, AI, ` +
        `robotics, energy, biotech, or materials. Specific and concrete, not vague hype.`;

  const prompt = `
You write short posts for the social feed of Based Social, a members-only social app for people
who build things and want real connection, not an audience.

${brief}

Rules:
- 1 to 3 sentences, 500 characters maximum (aim for 200-350).
- Third person, matter-of-fact, a little wry -- not an ad, not a press release, not AI-sounding.
- About half the time, end with a short question that invites a reply.
- No hashtags, no emoji, no links.
- Never invent a specific person's name, a specific company, or a specific statistic unless it's
  genuinely well known and true -- when in doubt, keep it unnamed ("a mechanic", "a small team").
- Return ONLY the post text, nothing else.
`;

  const response = await openai.responses.create({ model, input: prompt });
  const text = response.output_text.trim().replace(/^["']|["']$/g, "");
  if (!text || text.length > 500) throw new Error(`Invalid generated post (${text.length} chars): ${text}`);
  return text;
}

async function topicIds(): Promise<{ id: number; slug: string }[]> {
  const { data, error } = await supabase.from("topics").select("id, slug").in("slug", TOPIC_SLUGS);
  if (error) throw error;
  if (!data || data.length === 0) throw new Error("None of the expected topic slugs exist in `topics`.");
  return data;
}

function pickTopicId(body: string, topics: { id: number; slug: string }[]): number {
  const lower = body.toLowerCase();
  const hit = topics.find(t => lower.includes(t.slug.replace("-", " ")) || lower.includes(t.slug));
  const fallback = topics.find(t => t.slug === "tech") ?? topics[Math.floor(Math.random() * topics.length)];
  return (hit ?? fallback).id;
}

/// Same rule the cold-start SQL seed used: prefer test profiles, otherwise any other
/// non-admin active member. Never the owner's own account.
async function pickAuthors(): Promise<string[]> {
  const testers = await supabase.from("profiles").select("id").eq("is_test", true).eq("status", "active").limit(10);
  if (testers.data && testers.data.length > 0) return testers.data.map(r => r.id as string);
  const members = await supabase.from("profiles").select("id").eq("is_admin", false).eq("status", "active").limit(10);
  return (members.data ?? []).map(r => r.id as string);
}

async function main() {
  const [authors, topics] = await Promise.all([pickAuthors(), topicIds()]);
  if (authors.length === 0) {
    console.log("No non-admin member to author today's posts as -- skipping.");
    return;
  }

  for (let i = 0; i < postsPerDay; i++) {
    const kind = Math.random() < BUILDER_SHARE ? "builder" : "tech";
    const body = await generateOne(kind);
    const topicId = pickTopicId(body, topics);
    const author = authors[Math.floor(Math.random() * authors.length)];
    const postKind = body.trim().endsWith("?") ? "question" : "take";

    const { error } = await supabase.from("posts").insert({ author_id: author, topic_id: topicId, kind: postKind, body });
    if (error) throw error;
    console.log(`[${kind}] ${body}`);
  }
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
