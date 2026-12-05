-- get_friends() only returned a friend once their profile reached status = 'active' (finished
-- onboarding: photos uploaded and approved, etc). That's fine for regular members, but it meant
-- the owner's auto-friended testers (owner_auto_friend trigger, 2026-12-03) stayed invisible in
-- the owner's own Friends list until they finished setting up their profile.
-- The owner wants to see every real account as a confirmed friend as soon as the account exists
-- (signed up / email-confirmed), not after they finish picture uploads and the rest of onboarding.
-- So: when the viewer is the owner (is_admin), drop the status = 'active' requirement; every other
-- viewer keeps the existing active-only behaviour.

create or replace function public.get_friends()
returns table (user_id uuid, name text, photo text, friendship_id uuid, since timestamptz,
               is_inner boolean, their_inner boolean, plans jsonb, circles jsonb,
               last_message text, last_from_me boolean, last_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  v_is_owner boolean;
begin
  if me is null then raise exception 'Please log in again.'; end if;
  select is_admin into v_is_owner from profiles where id = me;
  return query
  with mine as (
    select f.*, case when f.user_a = me then f.user_b else f.user_a end as other,
           case when f.user_a = me then f.a_inner else f.b_inner end as my_inner
    from friendships f
    where f.status = 'accepted' and me in (f.user_a, f.user_b)
  )
  select p.id, p.display_name,
         (select ph.storage_path from photos ph where ph.user_id = p.id and ph.position = 1 and ph.review_status = 'approved'),
         m.id, m.responded_at, m.my_inner, in_inner_circle(p.id, me),
         x.extras -> 'plans', x.extras -> 'circles',
         lm.body, lm.sender_id = me, lm.created_at
  from mine m
  join profiles p on p.id = m.other and (p.status = 'active' or coalesce(v_is_owner, false))
  cross join lateral (select friend_card_extras(p.id, me) as extras) x
  left join lateral (select fm.body, fm.sender_id, fm.created_at from friend_messages fm
                     where fm.friendship_id = m.id order by fm.created_at desc limit 1) lm on true
  where not exists (select 1 from blocks b where (b.blocker = me and b.blocked = p.id) or (b.blocker = p.id and b.blocked = me))
  order by m.my_inner desc, coalesce(lm.created_at, m.responded_at) desc;
end $$;
