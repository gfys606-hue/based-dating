-- get_friends() already lets the owner (is_admin) see friends who haven't finished onboarding
-- yet (20261205000084_owner_sees_onboarding_friends.sql), but get_profile() was never given the
-- same exception: it still returned null ("Profile unavailable") for any account with
-- status <> 'active', even to the owner. That's why the owner couldn't open a new member's
-- profile from their Friends list while that member was still mid-onboarding.
-- Same body as 20261220000091_profile_building_and_help.sql, with an admin bypass on the
-- status check (every other viewer keeps the existing active-only behaviour).

create or replace function public.get_profile(p_user uuid)
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  v_is_owner boolean;
  p profiles;
  st stances;
  va record;
begin
  select is_admin into v_is_owner from profiles where id = me;
  select * into p from profiles where id = p_user;
  if p.id is null or (p.status <> 'active' and p.id <> me and not coalesce(v_is_owner, false)) then
    return null;
  end if;
  if exists (select 1 from blocks b where (b.blocker = me and b.blocked = p_user) or (b.blocker = p_user and b.blocked = me)) then
    return null;
  end if;
  select * into st from stances where user_id = p_user;
  select a.storage_path, a.duration_ms, a.created_at, q.text as question into va
    from voice_answers a join voice_questions q on q.id = a.question_id where a.user_id = p_user;

  return jsonb_build_object(
    'id', p.id,
    'name', p.display_name,
    'age', extract(year from age(p.birthdate))::int,
    'is_me', p.id = me,
    'bio', p.bio,
    'building', p.building,
    'can_help_with', p.can_help_with,
    'photos', (select coalesce(jsonb_agg(ph.storage_path order by ph.position), '[]')
                 from photos ph where ph.user_id = p.id and ph.review_status = 'approved'),
    'interests', (select coalesce(jsonb_agg(jsonb_build_object(
                     'name', t.name,
                     'shared', exists (select 1 from user_topics m where m.user_id = me and m.topic_id = t.id))
                   order by t.name), '[]')
                  from user_topics ut join topics t on t.id = ut.topic_id where ut.user_id = p.id),
    'recent_activity', (select coalesce(jsonb_agg(x order by x.created_at desc), '[]') from (
                  select po.id, po.kind, po.body, t.name as topic, po.created_at
                  from posts po join topics t on t.id = po.topic_id
                  where po.author_id = p.id and po.status = 'visible'
                  order by po.created_at desc limit 10) x),
    'voice', case when va.storage_path is null then null else jsonb_build_object(
                 'question', va.question, 'path', va.storage_path, 'duration_ms', va.duration_ms,
                 'next_at', case when p.id = me then va.created_at + interval '24 hours' end) end,
    'stance', case when st.user_id is null then null else jsonb_build_object(
                 'statement', st.statement,
                 'my_verdict', (select verdict from stance_reactions where stance_user = p.id and reactor = me),
                 'agree', case when p.id = me then (select count(*) from stance_reactions where stance_user = p.id and verdict = 'agree') end,
                 'disagree', case when p.id = me then (select count(*) from stance_reactions where stance_user = p.id and verdict = 'disagree') end) end,
    'lately', lately(p.id),
    -- "Joined through <venue>": only for venue codes, and only if they haven't hidden it
    'joined_via', (select r.source_label from invite_redemptions r
                   where r.user_id = p.id and r.code_kind in ('single','limited','community') and r.source_label is not null
                     and coalesce(p.show_venue_badge, true)),
    -- Barred by 3+ unrelated venues in the last 12 months (lifted bars don't count)
    'venue_mark', venue_bar_groups(p.id) >= 3,
    -- Dating status is only visible to you and to other people who have dating on
    'dating_on', case when p.id = me or coalesce((select dating_on from profiles where id = me), false)
                      then p.dating_on end,
    'show_venue_badge', case when p.id = me and exists (select 1 from invite_redemptions r where r.user_id = p.id
                                 and r.code_kind in ('single','limited','community') and r.source_label is not null)
                             then coalesce(p.show_venue_badge, true) end
  );
end $$;
