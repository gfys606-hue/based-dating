-- Pitch conversations ("Let's talk" on a pitch) lived only inside Pitches, in their own
-- "Chats" sub-tab -- easy to lose track of since every other conversation (matches, friends)
-- shows up in one place, Talk. Add 'last_from_me' to get_my_pitch_threads() so the app can
-- show these in the Talk inbox too, alongside everything else, the same way friend chats do.
-- Same body as 20261105000058_pitch_cards.sql, plus the one extra field. The return type is
-- changing, so the old signature has to be dropped first (create or replace can't do that);
-- no grant/revoke here, since the original migration never restricted this function, so
-- recreating it plain leaves permissions exactly as they were (default EXECUTE).

drop function if exists public.get_my_pitch_threads();

create function public.get_my_pitch_threads()
returns table (thread_id uuid, pitch_id uuid, pitch_idea text, other_id uuid, other_name text, other_photo text,
               i_am_author boolean, last_message text, last_message_at timestamptz, last_from_me boolean)
language plpgsql stable security definer set search_path = public as $$
declare me uuid := require_tester();
begin
  return query
  select t.id, pt.id, pt.idea, o.id, o.display_name,
         (select ph.storage_path from photos ph where ph.user_id = o.id and ph.position = 1 and ph.review_status = 'approved'),
         t.author_id = me, lm.body, lm.created_at, lm.sender_id = me
  from pitch_threads t
  join pitches pt on pt.id = t.pitch_id
  join profiles o on o.id = case when t.author_id = me then t.other_id else t.author_id end
  left join lateral (select m.body, m.created_at, m.sender_id from pitch_messages m
                     where m.thread_id = t.id order by m.created_at desc limit 1) lm on true
  where me in (t.author_id, t.other_id)
    and o.status = 'active'
    and not ideas_blocked(me, o.id)
  order by coalesce(lm.created_at, t.created_at) desc;
end $$;

notify pgrst, 'reload schema';
