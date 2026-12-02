import { createClient } from "@supabase/supabase-js";
import { config } from "./config.js";

const supabase = createClient(config.supabaseUrl, config.supabaseKey);

const LOOKBACK_DAYS = 30;
const MIN_SAMPLE_SIZE = 10; // don't draw lessons from too little data
const TOP_N = 5;
const BOTTOM_N = 5;

export type PerformanceSummary = {
  sampleSize: number;
  topPosts: Array<{ text: string; score: number }>;
  bottomPosts: Array<{ text: string; score: number }>;
};

/**
 * Pulls the best- and worst-performing recent posts so generate.ts can learn
 * from what actually landed, instead of guessing at engagement strategy.
 * Returns null when there isn't enough data yet to draw a real conclusion.
 */
export async function getPerformanceSummary(): Promise<PerformanceSummary | null> {
  const since = new Date(Date.now() - LOOKBACK_DAYS * 24 * 60 * 60 * 1000).toISOString();

  const { data, error } = await supabase
    .from("x_posts")
    .select("text, engagement_score")
    .eq("status", "published")
    .not("engagement_score", "is", null)
    .gte("published_at", since)
    .order("engagement_score", { ascending: false });

  if (error) throw error;
  if (!data || data.length < MIN_SAMPLE_SIZE) return null;

  const ranked = data as Array<{ text: string; engagement_score: number }>;

  return {
    sampleSize: ranked.length,
    topPosts: ranked.slice(0, TOP_N).map(r => ({ text: r.text, score: r.engagement_score })),
    bottomPosts: ranked.slice(-BOTTOM_N).map(r => ({ text: r.text, score: r.engagement_score })).reverse()
  };
}

export function formatPerformanceSection(summary: PerformanceSummary | null): string {
  if (!summary) return "";

  const topList = summary.topPosts.map(p => `- (score ${p.score}) "${p.text}"`).join("\n");
  const bottomList = summary.bottomPosts.map(p => `- (score ${p.score}) "${p.text}"`).join("\n");

  return `
Engagement learnings from the last ${summary.sampleSize} published posts (score = likes + 2x(retweets+replies+quotes)):

Highest-performing posts — lean into whatever pattern connects these (topic, structure, tone, length):
${topList}

Lowest-performing posts — avoid repeating whatever pattern connects these:
${bottomList}

Use these as signal about what resonates, not as templates to copy. Do not reuse their exact wording.
`;
}
