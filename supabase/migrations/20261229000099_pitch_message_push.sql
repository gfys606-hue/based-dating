-- Pitch messages ("Let's talk" chats, now also surfaced in Talk) only ever reached the generic
-- notify()/tg_notification_push() pipeline, which falls back to a plain "Based" title for any
-- kind it doesn't recognize, and only fires once per 30 minutes per sender. Friend chats and
-- dating matches both push immediately, every message, with the sender's name as the title and
-- the actual message as the body (tg_friend_message_push / tg_message_push in
-- 20261002000016_friends.sql / 20260929000013_push.sql). Bring pitch messages in line with that,
-- on top of (not instead of) the existing in-app notice, which stays as it was.

create or replace function public.tg_pitch_message_after()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  t pitch_threads;
  v_other uuid;
begin
  select * into t from pitch_threads where id = new.thread_id;
  v_other := case when new.sender_id = t.author_id then t.other_id else t.author_id end;
  if not exists (select 1 from pitch_messages m where m.thread_id = new.thread_id and m.id <> new.id
                 and m.sender_id = new.sender_id and m.created_at > now() - interval '30 minutes') then
    perform notify(v_other, 'pitch_message',
                   (select display_name from profiles where id = new.sender_id) || ' sent you a message about a pitch.');
  end if;
  -- Push every message right away, the same way friend and match chats do.
  perform send_push(v_other,
    (select display_name from profiles where id = new.sender_id),
    left(new.body, 120),
    jsonb_build_object('kind', 'pitch_message', 'thread_id', new.thread_id));
  return new;
end $$;
