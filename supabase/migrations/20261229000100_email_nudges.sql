-- Email nudges for people who started signing up and never finished (no photos, no interests,
-- stuck at status = 'onboarding'). Same shape as push notifications (20260929000013_push.sql):
-- a private shared secret, a send_* function that fires an edge function through pg_net
-- (fire-and-forget, never blocks or breaks anything else), and a daily cron job.
--
-- This sends nothing on its own: the send-email edge function needs RESEND_API_KEY set
-- (Supabase dashboard -> Edge Functions -> send-email -> Secrets) before any mail goes out.
-- Until then, send_email() silently calls an edge function that returns {skipped: ...}.

insert into private.settings values ('email_secret', encode(gen_random_bytes(24), 'hex')) on conflict do nothing;
insert into private.settings values ('email_url', 'https://dzfnetcoyxjyjtmorfgk.supabase.co/functions/v1/send-email') on conflict do nothing;

create or replace function public.email_secret_ok(p_secret text)
returns boolean language sql stable security definer set search_path = public, private as $$
  select exists (select 1 from private.settings where key = 'email_secret' and value = p_secret);
$$;

create or replace function public.send_email(p_to text, p_subject text, p_html text)
returns void language plpgsql security definer set search_path = public, private, extensions as $$
begin
  perform net.http_post(
    url     := (select value from private.settings where key = 'email_url'),
    body    := jsonb_build_object('to', p_to, 'subject', p_subject, 'html', p_html),
    headers := jsonb_build_object('Content-Type', 'application/json',
                                  'x-email-secret', (select value from private.settings where key = 'email_secret')));
exception when others then
  null; -- an email problem must never break anything else
end $$;

-- Tracks who's been nudged, so nobody gets emailed twice.
alter table public.profiles add column if not exists onboarding_nudge_sent_at timestamptz;

-- Finds real signups stuck in onboarding for 48+ hours (never uploaded a photo and/or never
-- picked interests) who haven't been nudged yet, and emails each one once. Honest copy only --
-- never claims their profile is complete, since it isn't.
create or replace function public.nudge_stalled_signups()
returns int language plpgsql security definer set search_path = public as $$
declare
  r record;
  n int := 0;
begin
  for r in
    select p.id, p.display_name, u.email
    from profiles p
    join auth.users u on u.id = p.id
    where p.status = 'onboarding'
      and p.onboarding_nudge_sent_at is null
      and p.created_at < now() - interval '48 hours'
      and u.email is not null
  loop
    perform send_email(r.email, 'Finish setting up Based',
      format('<p>Hey%s,</p><p>You started signing up for Based but didn''t finish setting up your profile.</p>'
             '<p><a href="https://based-social.com/app/">Pick up where you left off</a> -- it only takes a couple of minutes.</p>',
             case when r.display_name is not null then ', ' || r.display_name else '' end));
    update profiles set onboarding_nudge_sent_at = now() where id = r.id;
    n := n + 1;
  end loop;
  return n;
end $$;

revoke all on function public.email_secret_ok(text) from public, anon, authenticated;
grant execute on function public.email_secret_ok(text) to service_role;
revoke all on function public.send_email(text, text, text) from public, anon, authenticated;
revoke all on function public.nudge_stalled_signups() from public, anon, authenticated;

select cron.schedule('nudge-stalled-signups', '0 17 * * *', $$select public.nudge_stalled_signups()$$);
