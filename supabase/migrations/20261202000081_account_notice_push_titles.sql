-- New-account and deleted-account owner notices (20261126000079_owner_account_notices.sql) already exist
-- and already push, but fall back to the generic "Based" push title. Give them their own title, the same
-- way 'site_visit' already has one, so they read clearly on the owner's phone.

create or replace function public.tg_notification_push()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform send_push(new.user_id,
    case new.kind
      when 'match'            then 'New match'
      when 'call_proposed'    then 'Call request'
      when 'call_accepted'    then 'Call confirmed'
      when 'call_rescheduled' then 'Call moved'
      when 'call_soon'        then 'Call starting soon'
      when 'no_show'          then 'Missed call'
      when 'call_missed'      then 'Missed call'
      when 'match_expired'    then 'Match expired'
      when 'match_ended'      then 'Match ended'
      when 'contact_unlocked' then 'Numbers unlocked'
      when 'paused'           then 'Account paused'
      when 'unpaused'         then 'You''re visible again'
      when 'waitlist'         then 'Waitlist'
      when 'site_visit'       then 'Site visit'
      when 'new_account'      then 'New account'
      when 'account_deleted'  then 'Account deleted'
      else 'Based' end,
    new.body,
    jsonb_build_object('kind', new.kind));
  return null;
end $$;
