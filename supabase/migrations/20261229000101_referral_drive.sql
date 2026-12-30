-- Referral drive (Dec 2026): get existing accounts to recruit testers for the Android app,
-- so Based can hit Google Play's closed-testing bar (12 testers, kept installed, for 14 days).
--
-- Mechanics, built entirely on the invite-code system that already exists:
--  * Every current account gets 5 personal invite codes (kind='personal', label 'Referral Drive'),
--    minted directly (not through create_personal_invite's monthly cap -- this is a one-off drive).
--  * A friend who redeems one of those codes, installs the Android app (has a push_tokens row),
--    and stays active on at least 10 of the 21 days after they joined counts as "qualifying".
--    (activity_days only tracks days opened, not sessions per day, so "a couple times a day" is
--    approximated as "most days" over a 3-week window -- flagged here rather than silently assumed.)
--  * Once a referrer has 5 qualifying friends, they're marked premium_lifetime_eligible automatically
--    and Dane gets an email naming them -- but premium_lifetime itself (the actual free-forever grant,
--    once Based has a paid tier) is only ever set by Dane's own explicit admin_grant_premium_lifetime call.

alter table public.profiles add column if not exists premium_lifetime boolean not null default false;
alter table public.profiles add column if not exists premium_lifetime_eligible boolean not null default false;
alter table public.profiles add column if not exists referral_drive_sent_at timestamptz;

-- Mint this account's 5 campaign codes without touching their normal monthly invite allowance.
create or replace function private.mint_referral_drive_codes(p_user uuid)
returns text[] language plpgsql security definer set search_path = public, private as $$
declare v text; out_codes text[] := '{}';
begin
  for i in 1..5 loop
    v := new_invite_code();
    insert into invite_codes (code, kind, source_label, max_uses, owner_id, created_by, expires_at)
    values (v, 'personal', 'Referral Drive', 1, p_user, p_user, now() + interval '90 days');
    out_codes := out_codes || v;
  end loop;
  return out_codes;
end $$;

-- Sends the one-time recruiting email to every account not yet sent one, with their 5 codes.
-- Safe to run more than once: only accounts with referral_drive_sent_at is null are touched.
create or replace function public.start_referral_drive()
returns int language plpgsql security definer set search_path = public, private as $$
declare r record; codes text[]; n int := 0; html text;
begin
  for r in
    select p.id, p.display_name, u.email
    from profiles p join auth.users u on u.id = p.id
    where p.referral_drive_sent_at is null and u.email is not null
  loop
    codes := private.mint_referral_drive_codes(r.id);
    html := format(
      '<p>Hey%s,</p>'
      '<p>Based is still small and we want your read on it before it grows -- and we need a dozen people to '
      'actually install the Android app and keep using it for a couple of weeks so Google will approve it for '
      'wider testing.</p>'
      '<p>Here''s the deal: invite friends with the 5 codes below. For every friend who installs the app and '
      'sticks with it for a few weeks, that''s one step closer. Get 5 friends to stay active, and you get '
      'Based Premium free for life once it launches -- no catch.</p>'
      '<p><b>Your codes:</b> %s</p>'
      '<p>Send a friend a code, then have them:</p>'
      '<ol>'
      '<li>Sign up at <a href="https://based-social.com/app/">based-social.com/app</a> and enter the code</li>'
      '<li>Download and install the Android app at <a href="https://based-social.com/test/">based-social.com/test</a> '
      '(iPhone: open that link in Safari and add it to the home screen instead)</li>'
      '<li>Log in with the same email and actually use it for a few weeks</li>'
      '</ol>'
      '<p>That''s it. Thanks for being an early one.</p>',
      case when r.display_name is not null then ', ' || r.display_name else '' end,
      array_to_string(codes, ', '));
    perform send_email(r.email, 'Invite friends to Based, get Premium for life', html);
    update profiles set referral_drive_sent_at = now() where id = r.id;
    n := n + 1;
    perform pg_sleep(0.15); -- stay under Resend's 10 req/sec cap when sending to everyone at once
  end loop;
  return n;
end $$;

-- Re-run whenever: flips premium_lifetime_eligible on for anyone who's earned it (never off), and
-- emails Dane naming anyone newly eligible. Never sets premium_lifetime itself -- that's his call.
create or replace function public.grant_referral_rewards()
returns int language plpgsql security definer set search_path = public as $$
declare n int := 0; names text[];
begin
  with referred as (
    select r.inviter_id, r.user_id, r.redeemed_at
    from invite_redemptions r join invite_codes c on c.code = r.code
    where c.source_label = 'Referral Drive' and r.inviter_id is not null
  ),
  qualified as (
    select ref.inviter_id, ref.user_id
    from referred ref
    where exists (select 1 from push_tokens pt where pt.user_id = ref.user_id)
      and (select count(*) from activity_days a where a.user_id = ref.user_id
           and a.day between (ref.redeemed_at at time zone 'America/Edmonton')::date
                          and (ref.redeemed_at at time zone 'America/Edmonton')::date + 20) >= 10
  ),
  winners as (
    select inviter_id from qualified group by inviter_id having count(*) >= 5
  ),
  flipped as (
    update profiles set premium_lifetime_eligible = true
    where id in (select inviter_id from winners) and not premium_lifetime_eligible
    returning display_name
  )
  select array_agg(display_name), count(*) into names, n from flipped;

  if n > 0 then
    perform send_email(
      (select email from auth.users where id in (select id from profiles where is_admin)),
      'Based: referral drive -- new premium-eligible accounts',
      format('<p>%s qualified for the free-Premium-for-life referral reward (5 friends installed the app and '
             'stayed active): %s.</p><p>Nothing was granted automatically -- run admin_grant_premium_lifetime '
             'for whichever of them you want to approve.</p>', n, array_to_string(names, ', ')));
  end if;
  return n;
end $$;
select cron.schedule('grant-referral-rewards', '45 9 * * *', $$select public.grant_referral_rewards()$$);

-- Dane's own call to actually grant the reward after reviewing who's eligible.
create or replace function public.admin_grant_premium_lifetime(p_user uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  perform require_admin();
  if not (select premium_lifetime_eligible from profiles where id = p_user) then
    raise exception 'That account hasn''t qualified yet.';
  end if;
  update profiles set premium_lifetime = true where id = p_user;
end $$;

-- Admin view: how the drive is going, one row per referrer who's sent at least one code out.
create or replace function public.admin_referral_drive()
returns table (display_name text, codes_sent int, redeemed int, qualifying int, eligible boolean, premium_lifetime boolean)
language plpgsql stable security definer set search_path = public as $$
begin
  perform require_admin();
  return query
  with mine as (
    select c.owner_id, count(*) as codes_sent, count(*) filter (where c.uses > 0) as redeemed
    from invite_codes c where c.source_label = 'Referral Drive' group by c.owner_id
  ),
  referred as (
    select r.inviter_id, r.user_id, r.redeemed_at
    from invite_redemptions r join invite_codes c on c.code = r.code
    where c.source_label = 'Referral Drive' and r.inviter_id is not null
  ),
  qual as (
    select ref.inviter_id, count(*) as qualifying
    from referred ref
    where exists (select 1 from push_tokens pt where pt.user_id = ref.user_id)
      and (select count(*) from activity_days a where a.user_id = ref.user_id
           and a.day between (ref.redeemed_at at time zone 'America/Edmonton')::date
                          and (ref.redeemed_at at time zone 'America/Edmonton')::date + 20) >= 10
    group by ref.inviter_id
  )
  select p.display_name, m.codes_sent, m.redeemed, coalesce(q.qualifying, 0), p.premium_lifetime_eligible, p.premium_lifetime
  from mine m join profiles p on p.id = m.owner_id left join qual q on q.inviter_id = m.owner_id
  order by coalesce(q.qualifying, 0) desc, m.redeemed desc;
end $$;

revoke all on function public.start_referral_drive() from public, anon, authenticated;
revoke all on function public.grant_referral_rewards() from public, anon, authenticated;
revoke all on function public.admin_referral_drive() from public, anon;
revoke all on function public.admin_grant_premium_lifetime(uuid) from public, anon;
grant execute on function public.admin_referral_drive() to authenticated;
grant execute on function public.admin_grant_premium_lifetime(uuid) to authenticated;

notify pgrst, 'reload schema';
