import "dotenv/config";

function required(name: string): string {
  const value = process.env[name];
  if (!value) throw new Error(`Missing ${name} in .env`);
  return value;
}

export const config = {
  openaiKey: required("OPENAI_API_KEY"),
  supabaseUrl: required("SUPABASE_URL"),
  supabaseKey: required("SUPABASE_SERVICE_ROLE_KEY"),
  // OAuth 1.0a — these don't expire, unlike OAuth 2.0 user-context tokens,
  // which matters for a cron job running unattended every 2-6 hours.
  xCredentials: {
    apiKey: required("X_API_KEY"),
    apiKeySecret: required("X_API_KEY_SECRET"),
    accessToken: required("X_ACCESS_TOKEN"),
    accessTokenSecret: required("X_ACCESS_TOKEN_SECRET")
  },
  model: process.env.MODEL || "gpt-5",
  autoPublish: process.env.AUTO_PUBLISH === "true",
  postsPerDay: Number(process.env.POSTS_PER_DAY || 5),
  minHoursBetweenPosts: Number(process.env.MIN_HOURS_BETWEEN_POSTS || 2),
  timezone: process.env.TIMEZONE || "America/Halifax",
  // Scout: how far back to look for new mentions each run (overlap with the previous run is
  // fine — candidates are upserted on x_user_id, so re-seeing someone is a no-op).
  scoutLookbackHours: Number(process.env.SCOUT_LOOKBACK_HOURS || 12),
  // Fit score (0-10, from the model) needed before Scout will reply publicly. Kept higher than
  // the bar for merely drafting a DM, since a public reply is visible and automatic.
  scoutMinScoreToReply: Number(process.env.SCOUT_MIN_SCORE_TO_REPLY || 7),
  // Hard cap on automatic public replies per run, so this never looks like a reply-spam bot
  // even if a run finds a lot of good-fit candidates at once.
  scoutMaxRepliesPerRun: Number(process.env.SCOUT_MAX_REPLIES_PER_RUN || 3)
};
