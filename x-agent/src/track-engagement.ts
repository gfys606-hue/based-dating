import { createClient } from "@supabase/supabase-js";
import { config } from "./config.js";
import { buildOAuth1Header, percentEncode } from "./x-oauth1.js";

const supabase = createClient(config.supabaseUrl, config.supabaseKey);

// How far back to keep refreshing metrics. Engagement mostly settles in the
// first couple days, but we keep a wider window to catch late replies/RTs.
const LOOKBACK_DAYS = 14;

type XMetrics = {
  data?: Array<{
    id: string;
    public_metrics?: {
      like_count: number;
      retweet_count: number;
      reply_count: number;
      quote_count: number;
    };
  }>;
  errors?: unknown[];
};

function engagementScore(m: { like_count: number; retweet_count: number; reply_count: number; quote_count: number }) {
  // Replies and reposts signal real engagement more than a passive like.
  return m.like_count + m.retweet_count * 2 + m.reply_count * 2 + m.quote_count * 2;
}

async function fetchMetrics(ids: string[]): Promise<XMetrics> {
  const base = "https://api.x.com/2/tweets";
  const queryParams = { ids: ids.join(","), "tweet.fields": "public_metrics" };
  const authHeader = buildOAuth1Header("GET", base, queryParams, config.xCredentials);

  // Build the query string the same way it was signed, so they match exactly.
  const query = Object.entries(queryParams)
    .map(([key, value]) => `${percentEncode(key)}=${percentEncode(value)}`)
    .join("&");

  const response = await fetch(`${base}?${query}`, {
    headers: { Authorization: authHeader }
  });

  const body = await response.json();
  if (!response.ok) {
    throw new Error(`X API ${response.status}: ${JSON.stringify(body)}`);
  }
  return body as XMetrics;
}

async function main() {
  const since = new Date(Date.now() - LOOKBACK_DAYS * 24 * 60 * 60 * 1000).toISOString();

  const { data, error } = await supabase
    .from("x_posts")
    .select("id, x_post_id")
    .eq("status", "published")
    .not("x_post_id", "is", null)
    .gte("published_at", since);

  if (error) throw error;
  if (!data?.length) {
    console.log("No published posts in the lookback window.");
    return;
  }

  // X tweet lookup allows up to 100 ids per call.
  const batches: typeof data[] = [];
  for (let i = 0; i < data.length; i += 100) {
    batches.push(data.slice(i, i + 100));
  }

  let updated = 0;

  for (const batch of batches) {
    const idToRowId = new Map(batch.map(row => [row.x_post_id as string, row.id]));
    const metrics = await fetchMetrics(Array.from(idToRowId.keys()));

    for (const tweet of metrics.data ?? []) {
      const rowId = idToRowId.get(tweet.id);
      const m = tweet.public_metrics;
      if (!rowId || !m) continue;

      const { error: updateError } = await supabase
        .from("x_posts")
        .update({
          like_count: m.like_count,
          retweet_count: m.retweet_count,
          reply_count: m.reply_count,
          quote_count: m.quote_count,
          engagement_score: engagementScore(m),
          metrics_updated_at: new Date().toISOString()
        })
        .eq("id", rowId);

      if (updateError) throw updateError;
      updated++;
    }
  }

  console.log(`Updated metrics for ${updated} post(s).`);
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
