-- Every real account on Based becomes an accepted friend of the owner's account automatically
-- (hub-and-spoke: everyone <-> the owner, never user <-> user). For testing: lets the owner see
-- and message anyone without the normal request/accept flow. Does NOT connect users to each other.

create or replace function public.tg_owner_auto_friend()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_owner uuid;
begin
  if coalesce(new.is_admin, false) then return new; end if;
  for v_owner in select id from public.profiles where is_admin loop
    insert into public.friendships (user_a, user_b, requested_by, status, responded_at)
    values (least(v_owner, new.id), greatest(v_owner, new.id), v_owner, 'accepted', now())
    on conflict (user_a, user_b) do update set status = 'accepted', responded_at = now()
    where friendships.status <> 'accepted';
  end loop;
  return new;
exception when others then
  return new;  -- never block a sign-up over this
end $$;

drop trigger if exists owner_auto_friend on public.profiles;
create trigger owner_auto_friend after insert on public.profiles
for each row execute function public.tg_owner_auto_friend();

-- Backfill: everyone already signed up becomes a friend of the owner's account too.
insert into public.friendships (user_a, user_b, requested_by, status, responded_at)
select least(o.id, p.id), greatest(o.id, p.id), o.id, 'accepted', now()
from public.profiles p
cross join (select id from public.profiles where is_admin) o
where not coalesce(p.is_admin, false) and p.id <> o.id
on conflict (user_a, user_b) do update set status = 'accepted', responded_at = now()
where friendships.status <> 'accepted';
