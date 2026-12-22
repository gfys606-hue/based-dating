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
  // Instagram Graph API — a long-lived Page/System User access token (these don't expire on
  // their own the way a user-context token does, which matters for a cron job running
  // unattended). IG_BUSINESS_ID is the Instagram professional account's "ig-user-id", not the
  // @handle. See DEPLOY.md for how to get both.
  ig: {
    accessToken: required("IG_ACCESS_TOKEN"),
    businessId: required("IG_BUSINESS_ID")
  },
  graphApiVersion: process.env.GRAPH_API_VERSION || "v21.0",
  model: process.env.MODEL || "gpt-5",
  // Scout: how many of the account's most recent posts to pull comments from each run, and how
  // far back (by comment timestamp) to consider a comment "new".
  scoutMediaLookback: Number(process.env.SCOUT_MEDIA_LOOKBACK || 10),
  scoutLookbackHours: Number(process.env.SCOUT_LOOKBACK_HOURS || 24),
  // Fit score (0-10, from the model) needed before Scout will reply publicly to a comment.
  scoutMinScoreToReply: Number(process.env.SCOUT_MIN_SCORE_TO_REPLY || 7),
  // Hard cap on automatic public comment replies per run, so this never looks like a
  // reply-spam bot even if a run finds a lot of good-fit candidates at once.
  scoutMaxRepliesPerRun: Number(process.env.SCOUT_MAX_REPLIES_PER_RUN || 3),
  // How many open DM conversations (started by the other person) to assess per run.
  scoutMaxConversationsPerRun: Number(process.env.SCOUT_MAX_CONVERSATIONS_PER_RUN || 25)
};
