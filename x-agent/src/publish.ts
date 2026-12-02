import { createClient } from "@supabase/supabase-js";
import { config } from "./config.js";
import { buildOAuth1Header } from "./x-oauth1.js";

const supabase = createClient(config.supabaseUrl, config.supabaseKey);

async function publish(text: string) {
  const url = "https://api.x.com/2/tweets";
  // No query params on this request, so none go into the signature.
  const authHeader = buildOAuth1Header("POST", url, {}, config.xCredentials);

  const response = await fetch(url, {
    method: "POST",
    headers: {
      "Authorization": authHeader,
      "Content-Type": "application/json"
    },
    body: JSON.stringify({ text })
  });

  const body = await response.json();

  if (!response.ok) {
    throw new Error(`X API ${response.status}: ${JSON.stringify(body)}`);
  }

  return body.data.id as string;
}

async function main() {
  const { data, error } = await supabase
    .from("x_posts")
    .select("*")
    .eq("status", config.autoPublish ? "draft" : "approved")
    .is("published_at", null)
    .order("created_at", { ascending: true })
    .limit(1);

  if (error) throw error;
  if (!data?.length) {
    console.log("Nothing ready to publish.");
    return;
  }

  const post = data[0];

  if (!config.autoPublish && post.status !== "approved") {
    console.log("Approval required before publishing.");
    return;
  }

  const xId = await publish(post.text);

  const { error: updateError } = await supabase
    .from("x_posts")
    .update({
      status: "published",
      published_at: new Date().toISOString(),
      x_post_id: xId
    })
    .eq("id", post.id);

  if (updateError) throw updateError;

  console.log(`Published ${xId}: ${post.text}`);
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
