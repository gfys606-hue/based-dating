-- No member cap, and no member numbers for anyone but the owner (Dec 23 2026):
--  * Every city's cap is removed, so no sign-up is ever turned away because a city is full.
--  * The lookups the website and app use (signed out or signed in) no longer return the cap,
--    how many members a city has, how many spots are left, how many are waiting, or a place in line.
--  * The owner's admin screens still show real numbers, and can still set a cap later (blank = none).
-- Safe to re-run.

-- ---------------------------------------------------------------------
-- 1) Remove the cap everywhere (city_spots_left() returns null = no cap)
-- ---------------------------------------------------------------------
update public.cities set member_cap = null where member_cap is not null;

-- Approving an opening used to create a cap when the city had none
create or replace function public.admin_approve_opening(p_id bigint, p_n int default null)
returns int language plpgsql security definer set search_path = public as $$
declare
  me uuid := require_admin();
  r city_opening_requests;
  v_n int;
  v_admitted int;
begin
  select * into r from city_opening_requests where id = p_id and status = 'pending' for update;
  if r.id is null then raise exception 'That request isn''t pending anymore.'; end if;
  v_n := greatest(1, coalesce(p_n, r.suggested_n));
  update cities set member_cap = member_cap + v_n where slug = r.city and member_cap is not null;
  v_admitted := admit_from_line(r.city, coalesce(city_spots_left(r.city), v_n));
  update city_opening_requests set status = 'approved', decided_n = v_admitted, decided_by = me, decided_at = now()
  where id = p_id;
  return v_admitted;
end $$;

-- ---------------------------------------------------------------------
-- 2) Public and member lookups: open or not, never a number
-- ---------------------------------------------------------------------
create or replace function public.city_door(p_city text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  v_city text;
  c cities;
  w waitlist;
begin
  v_city := coalesce((select slug from cities where slug = p_city and active),
                     case when me is null then default_city() else joining_city(me) end);
  select * into c from cities where slug = v_city;
  if c.slug is null then return null; end if;
  select * into w from waitlist where user_id = me;
  return jsonb_build_object(
    'slug', c.slug, 'name', c.name, 'region', c.region,
    'open', coalesce(city_spots_left(c.slug), 1) > 0,
    'my_status', w.status,
    'my_vouched', coalesce(w.vouches, 0) > 0);
end $$;

create or replace function public.my_city()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object('slug', c.slug, 'name', c.name, 'region', c.region, 'bars_ok', bars_ok())
  from profiles p join cities c on c.slug = p.city where p.id = auth.uid();
$$;

drop function if exists public.waitlist_cities();
create function public.waitlist_cities()
returns table (slug text, name text, region text, open boolean)
language sql stable security definer set search_path = public as $$
  select c.slug, c.name, c.region, c.active
  from cities c where c.active or c.on_waitlist
  order by c.active desc, c.sort, c.name;
$$;

create or replace function public.join_waitlist(p_email text, p_name text default null, p_note text default null,
                                                p_city text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  e text := lower(btrim(coalesce(p_email, '')));
  v_city text := coalesce((select slug from cities where slug = p_city and active), default_city());
  me uuid := auth.uid();
begin
  if e !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'Enter a real email.'; end if;
  if me is not null and exists (select 1 from waitlist where user_id = me and email <> e) then
    update waitlist set email = e where user_id = me;
  end if;
  insert into waitlist (email, name, note, city, city_slug, user_id)
  values (e, left(nullif(btrim(p_name), ''), 60), left(nullif(btrim(p_note), ''), 300),
          (select name from cities where slug = v_city), v_city, me)
  on conflict ((lower(email))) do update
    set user_id   = coalesce(waitlist.user_id, excluded.user_id),
        name      = coalesce(excluded.name, waitlist.name),
        note      = coalesce(excluded.note, waitlist.note),
        city_slug = coalesce(waitlist.city_slug, excluded.city_slug);
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------------
-- Permissions (same as before; waitlist_cities was recreated)
-- ---------------------------------------------------------------------
revoke all on function public.waitlist_cities() from public;
grant execute on function public.waitlist_cities() to anon, authenticated;
revoke all on function public.city_members(text) from public, anon, authenticated;

notify pgrst, 'reload schema';

-- Shows the result: every city should read "no cap"
select name, coalesce(member_cap::text, 'no cap') as cap from public.cities order by sort, name;
