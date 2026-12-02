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
  xAccessToken: required("X_ACCESS_TOKEN"),
  model: process.env.MODEL || "gpt-5",
  autoPublish: process.env.AUTO_PUBLISH === "true",
  postsPerDay: Number(process.env.POSTS_PER_DAY || 5),
  minHoursBetweenPosts: Number(process.env.MIN_HOURS_BETWEEN_POSTS || 2),
  timezone: process.env.TIMEZONE || "America/Halifax"
};
