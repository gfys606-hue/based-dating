import { createClient } from "@supabase/supabase-js";
import { config } from "./config.js";
import { sendMessage } from "./ig-api.js";

const supabase = createClient(config.supabaseUrl, config.supabaseKey);

/**
 * Sends ONE already-approved message and stops. Nothing here ever changes a row's status to
 * 'approved' — that only happens when Dane sets it himself in the Supabase Table Editor, same
 * review step used for the X agent's scout_candidates and x_posts tables.
 *
 * Important difference from X: a 'comment'-sourced candidate can only be messaged if they have
 * since opened a conversation with Based themselves (Meta's messaging rules don't allow opening
 * a DM with someone who hasn't contacted the account first) — this script does not check that,
 * so only approve a 'comment' row's send once you know Based can actually message them. A
 * 'dm'-sourced candidate is always safe to send to, since their row only exists because they
 * messaged first.
 */
async function main() {
  const { data, error } = await supabase
    .from("ig_scout_candidates")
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
    console.error(`@${candidate.ig_username} is approved but has no dm_draft — dismissing rather than sending nothing.`);
    await supabase.from("ig_scout_candidates").update({ status: "dismissed" }).eq("id", candidate.id);
    return;
  }

  await sendMessage(candidate.ig_user_id, candidate.dm_draft);

  const { error: updateError } = await supabase
    .from("ig_scout_candidates")
    .update({ status: "sent", sent_at: new Date().toISOString() })
    .eq("id", candidate.id);
  if (updateError) throw updateError;

  console.log(`Sent DM to @${candidate.ig_username}.`);
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
