import OpenAI from "openai";
import { createClient } from "@supabase/supabase-js";
import { config } from "./config.js";
import { BRAND } from "./brand.js";
import { getPerformanceSummary, formatPerformanceSection } from "./performance.js";

const openai = new OpenAI({ apiKey: config.openaiKey });
const supabase = createClient(config.supabaseUrl, config.supabaseKey);

async function generatePost(performanceSection: string) {
  const prompt = `
You are the content engine for ${BRAND.name}.

Brand:
${JSON.stringify(BRAND, null, 2)}
${performanceSection}
Create ONE original X post.

Rules:
- Maximum 270 characters unless a longer post is clearly necessary.
- No hashtags unless they genuinely improve discovery.
- No generic "10 tips" content.
- Do not sound like an AI.
- Do not beg people to sign up.
- Make the reader think, react, or identify with the idea.
- Keep the product in the background most of the time.
- Every few posts may naturally reference ${BRAND.site}.
- Never invent statistics, users, partnerships, funding, features, or claims.
- Do not copy recognizable wording from other accounts.
- Return ONLY the post text.
`;

  const response = await openai.responses.create({
    model: config.model,
    input: prompt
  });

  const text = response.output_text.trim().replace(/^["']|["']$/g, "");

  if (!text || text.length > 280) {
    throw new Error(`Invalid generated post (${text.length} chars): ${text}`);
  }

  const { error } = await supabase.from("x_posts").insert({
    text,
    status: "draft"
  });

  if (error) throw error;
  console.log(text);
}

async function main() {
  const performanceSummary = await getPerformanceSummary();
  const performanceSection = formatPerformanceSection(performanceSummary);

  if (performanceSummary) {
    console.log(`Using engagement learnings from ${performanceSummary.sampleSize} recent posts.`);
  } else {
    console.log("Not enough published posts with metrics yet — generating without engagement learnings.");
  }

  for (let i = 0; i < config.postsPerDay; i++) {
    await generatePost(performanceSection);
  }
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
