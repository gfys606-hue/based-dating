// Sends transactional email through Resend (https://resend.com).
// Called only by the database (send_email() in migration 20261229000100_email_nudges.sql), never by the app.
//
// Deploy:  supabase functions deploy send-email --project-ref dzfnetcoyxjyjtmorfgk --use-api --no-verify-jwt
// Secret:  RESEND_API_KEY = an API key from resend.com/api-keys
//          EMAIL_FROM     = the "from" address, e.g. "Based <hello@based-social.com>"
//                           (the domain must be verified in Resend first -- until then, use
//                           "Based <onboarding@resend.dev>", Resend's shared sandbox sender,
//                           which works with no setup but looks less official to recipients)
//          EMAIL_REPLY_TO = (optional) where replies should land, since EMAIL_FROM is typically
//                           a send-only address with no real inbox behind it. Defaults to
//                           dane@based-social.com (a real Purelymail inbox).
//
// Body: { "to": "...", "subject": "...", "html": "..." }
import { createClient } from "npm:@supabase/supabase-js@2";

const admin = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
const RESEND_API_KEY = Deno.env.get("RESEND_API_KEY") ?? "";
const EMAIL_FROM = Deno.env.get("EMAIL_FROM") ?? "Based <onboarding@resend.dev>";
const EMAIL_REPLY_TO = Deno.env.get("EMAIL_REPLY_TO") ?? "dane@based-social.com";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "POST only" }, 405);

  // Only our database knows this secret (generated in private.settings, same pattern as push).
  const secret = req.headers.get("x-email-secret") ?? "";
  const { data: ok } = await admin.rpc("email_secret_ok", { p_secret: secret });
  if (ok !== true) return json({ error: "forbidden" }, 403);

  if (!RESEND_API_KEY) return json({ skipped: "RESEND_API_KEY not set" });

  const { to, subject, html } = await req.json().catch(() => ({}));
  if (!to || !subject || !html) return json({ error: "missing to/subject/html" }, 400);

  const res = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: { "Content-Type": "application/json", Authorization: `Bearer ${RESEND_API_KEY}` },
    body: JSON.stringify({ from: EMAIL_FROM, to: [to], subject, html, reply_to: EMAIL_REPLY_TO }),
  });
  if (!res.ok) {
    const err = await res.text();
    console.error("resend", res.status, err);
    return json({ error: err }, 502);
  }
  return json({ sent: true });
});
