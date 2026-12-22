import { createClient } from "@supabase/supabase-js";
import { config } from "./config.js";
import { buildOAuth1Header } from "./x-oauth1.js";

const supabase = createClient(config.supabaseUrl, config.supabaseKey);

/**
 * Sends ONE already-approved DM and stops. Nothing here ever changes a row's status to
 * 'approved' — that only happens when Dane sets it himself in the Supabase Table Editor,
 * same review step as approving an x_posts draft before it goes out.
 */
async function sendDm(participantId: string, text: string) {
  const url = `https://api.x.com/2/dm_conversations/with/${participantId}/messages`;
  const authHeader = buildOAuth1Header("POST", url, {}, config.xCredentials);
  const response = await fetch(url, {
    method: "POST",
    headers: { Authorization: authHeader, "Content-Type": "application/json" },
    body: JSON.stringify({ text })
  });
  const body = await response.json();
  if (!response.ok) {
    throw new Error(
      `X API ${response.status}: ${JSON.stringify(body)} — note: sending DMs needs the app's ` +
        `"Direct Messages" permission enabled in the X developer portal, and a fresh access ` +
        `token generated after that's turned on. See DEPLOY.md.`
    );
  }
  return body;
}

async function main() {
  const { data, error } = await supabase
    .from("scout_candidates")
    .select("*")
    .eq("status", "approved")
    .is("sent_at", null)
    .order("created_at", { ascending: true })
    .limit(1);

  if (error) throw error;
  if (!data?.length) {
    console.log("Nothing approved and ready to send.");
    return;
  }

  const candidate = data[0];
  if (!candidate.dm_draft) {
    console.error(`@${candidate.x_handle} is approved but has no dm_draft — dismissing rather than sending nothing.`);
    await supabase.from("scout_candidates").update({ status: "dismissed" }).eq("id", candidate.id);
    return;
  }

  await sendDm(candidate.x_user_id, candidate.dm_draft);

  const { error: updateError } = await supabase
    .from("scout_candidates")
    .update({ status: "sent", sent_at: new Date().toISOString() })
    .eq("id", candidate.id);
  if (updateError) throw updateError;

  console.log(`Sent DM to @${candidate.x_handle}.`);
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
