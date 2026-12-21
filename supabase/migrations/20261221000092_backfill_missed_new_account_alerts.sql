-- Fixes the gap the owner hit (Dec 20-21 2026): accounts that joined before the new-account
-- alert existed (Nov 26) were deleting without the owner ever having been told they signed up.
-- The auto-friend trigger (Dec 3) already got a one-time backfill for this same reason;
-- this gives the alert the same treatment, plus a safety net so a future failure is visible
-- instead of silently swallowed.

-- ---------------------------------------------------------------------
-- Visibility: where a failed alert goes, instead of vanishing
-- ---------------------------------------------------------------------
create table if not exists public.admin_alert_failures (
  id         bigserial primary key,
  kind       text not null,
  detail     text,
  created_at timestamptz not null default now()
);
alter table public.admin_alert_failures enable row level security;  -- owner reads through admin_departures()/admin only
revoke all on public.admin_alert_failures from anon, authenticated;

-- ---------------------------------------------------------------------
-- New-account trigger: log instead of silently swallowing a failed notify()
-- ---------------------------------------------------------------------
create or replace function public.tg_owner_new_account()
returns trigger language plpgsql security definer set search_path = public, auth as $$
declare
  v_owner uuid;
  v_email text;
begin
  if coalesce(new.is_admin, false) then return new; end if;
  select email into v_email from auth.users where id = new.id;
  for v_owner in select id from profiles where is_admin and status <> 'banned' and id <> new.id loop
    begin
      perform notify(v_owner, 'new_account',
        'New account: ' || coalesce(nullif(trim(new.display_name), ''), 'someone') ||
        coalesce(' (' || v_email || ')', '') || ' just joined Based.');
    exception when others then
      insert into public.admin_alert_failures (kind, detail)
      values ('new_account', 'profile ' || new.id || ': ' || sqlerrm);
    end;
  end loop;
  return new;
exception when others then
  insert into public.admin_alert_failures (kind, detail) values ('new_account', 'profile ' || new.id || ': ' || sqlerrm);
  return new;
end $$;

-- ---------------------------------------------------------------------
-- Deletion trigger: same safety net
-- ---------------------------------------------------------------------
create or replace function public.tg_log_account_deletion()
returns trigger language plpgsql security definer set search_path = public, auth as $$
declare
  v_owner uuid;
  v_name  text;
  v_city  text;
  v_admin boolean;
begin
  select p.display_name, p.city, coalesce(p.is_admin, false) into v_name, v_city, v_admin
  from public.profiles p where p.id = old.id;

  insert into public.account_deletions (user_id, email, name, city, joined_at)
  values (old.id, old.email, v_name, v_city, old.created_at);

  if not coalesce(v_admin, false) then
    for v_owner in select id from public.profiles where is_admin and status <> 'banned' and id <> old.id loop
      begin
        perform public.notify(v_owner, 'account_deleted',
          coalesce(nullif(trim(v_name), ''), 'Someone') ||
          coalesce(' (' || old.email || ')', '') ||
          coalesce(' in ' || initcap(v_city), '') || ' deleted their account.');
      exception when others then
        insert into public.admin_alert_failures (kind, detail)
        values ('account_deleted', 'user ' || old.id || ': ' || sqlerrm);
      end;
    end loop;
  end if;
  return old;
exception when others then
  insert into public.admin_alert_failures (kind, detail) values ('account_deleted', 'user ' || old.id || ': ' || sqlerrm);
  return old;
end $$;

-- ---------------------------------------------------------------------
-- Backfill: one catch-up "New account" alert for every real account that joined
-- before Nov 26 2026 and never got one, dated to when they actually joined so it
-- sits in the right place in the alert history rather than all showing up as "just now".
-- Safe to re-run: skips anyone who already has a matching alert.
-- ---------------------------------------------------------------------
do $$
declare
  v_profile record;
  v_owner   uuid;
  v_email   text;
begin
  for v_profile in
    select p.id, p.display_name, p.city, p.created_at
    from public.profiles p
    where p.created_at < '2026-11-26'
      and coalesce(p.is_admin, false) = false
  loop
    select email into v_email from auth.users where id = v_profile.id;
    for v_owner in select id from public.profiles where is_admin and status <> 'banned' and id <> v_profile.id loop
      if not exists (
        select 1 from public.notifications n
        where n.user_id = v_owner and n.kind = 'new_account'
          and n.created_at between v_profile.created_at and v_profile.created_at + interval '10 minutes'
      ) then
        insert into public.notifications (user_id, kind, body, created_at)
        values (v_owner, 'new_account',
          'New account (backfilled): ' || coalesce(nullif(trim(v_profile.display_name), ''), 'someone') ||
          coalesce(' (' || v_email || ')', '') ||
          coalesce(' in ' || initcap(v_profile.city), '') || ' joined Based.',
          v_profile.created_at);
      end if;
    end loop;
  end loop;
end $$;
