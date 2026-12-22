-- Sent / Read receipts for friend messages (Dec 22 2026), free for everyone — unlike the
-- Premium-gated "Seen" on dating matches (mark_match_read() in 20261020000036_premium_gifts.sql),
-- which this mirrors but does NOT gate behind Premium.

alter table public.friend_messages add column if not exists read_at timestamptz;

create or replace function public.mark_friend_read(p_friendship uuid)
returns void language sql security definer set search_path = public as $$
  update friend_messages set read_at = now()
   where friendship_id = p_friendship and sender_id <> auth.uid() and read_at is null
     and is_friend_thread(p_friendship);
$$;

revoke all on function public.mark_friend_read(uuid) from public, anon;
grant execute on function public.mark_friend_read(uuid) to authenticated;
