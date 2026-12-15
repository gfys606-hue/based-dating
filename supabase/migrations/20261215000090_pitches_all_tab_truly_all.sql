-- The "All" tab in Pitches is meant to show every posted pitch, not just ones that fit your
-- interests or city. The final select in get_pitches already did that correctly (it only
-- excludes your own pitches for p_view = 'all'), but the earlier "scored" CTE dropped any
-- pitch outside your city that didn't also match your ask, a friend, a thread you're in, or
-- "fit" -- and it did this unconditionally, before p_view was even considered. That silently
-- removed pitches from "All" too. Scope that city/fit restriction to the "for you" view only.

create or replace function public.get_pitches(p_view text default 'for_you', p_ask text default null, p_limit int default 40)
returns table (
  pitch_id uuid, author_id uuid, author_name text, author_photo text, idea text, stage text, stage_label text,
  asks text[], ask_labels text[], ask_note text, about text, created_at timestamptz, status text,
  mine boolean, why text, thread_id uuid)
language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := require_tester();
  v profiles;
  int_words text[];
  my_words text[];
begin
  select * into v from profiles where id = me;
  if effective_tier(me) = 'invisible' then return; end if;

  select idea_words(string_agg(t.name, ' ')) into int_words
  from user_topics ut join topics t on t.id = ut.topic_id where ut.user_id = me;
  select coalesce(array_agg(distinct w), '{}') into my_words
  from ideas i, unnest(i.words) w
  where i.author_id = me and i.status <> 'removed' and i.created_at > now() - interval '90 days';

  return query
  with base as (
    select pt.*,
           pt.author_id = me as is_mine,
           are_friends(me, pt.author_id) as friend,
           pitch_fit(me, pt.asks) as fit,
           word_overlap(pt.words, int_words) as int_ov,
           word_overlap(pt.words, my_words) as idea_ov,
           exists (select 1 from pitch_threads th where th.pitch_id = pt.id and th.other_id = me) as talking
    from pitches pt
    join profiles a on a.id = pt.author_id and a.status = 'active'
    where pt.created_at > now() - interval '120 days'
      and (pt.author_id = me and pt.status <> 'removed'
           or pt.status = 'live'
           or pt.status = 'closed' and exists (select 1 from pitch_threads th where th.pitch_id = pt.id and th.other_id = me))
      and (pt.author_id = me or (effective_tier(pt.author_id) <> 'invisible'
                                 and not ideas_blocked(me, pt.author_id)
                                 and not exists (select 1 from pitch_hidden h where h.user_id = me and h.pitch_id = pt.id)))
      and (p_ask is null or p_ask = any(pt.asks))
  ), scored as (
    select b.*,
           (b.is_mine or b.talking or b.fit is not null or b.friend or b.int_ov >= 1 or b.idea_ov >= 2) as relevant,
           ( case when b.fit is not null then 5 else 0 end
           + b.idea_ov * 1.5 + b.int_ov
           + case when b.friend then 2 else 0 end
           + case when b.city = v.city then 1 else 0 end
           - extract(epoch from (now() - b.created_at)) / 86400.0 / 7.0 ) as score
    from base b
    -- "All" means all: every pitch, any city, interest match or not. Only "For you" narrows to
    -- your city unless it truly fits you (or it's yours / a friend's / you're talking).
    where coalesce(p_view, 'for_you') = 'all'
       or b.city is not distinct from v.city or b.is_mine or b.talking or b.friend or b.fit is not null
  ), picked as (
    select s.*, row_number() over (partition by s.relevant order by s.created_at desc) as filler_rank
    from scored s
  )
  select p.id, p.author_id, a.display_name,
         (select ph.storage_path from photos ph where ph.user_id = p.author_id and ph.position = 1 and ph.review_status = 'approved'),
         p.idea, p.stage, pitch_label('stages', p.stage),
         p.asks, array(select pitch_label('asks', x) from unnest(p.asks) x),
         p.ask_note, p.about, p.created_at, p.status, p.is_mine,
         case
           when p.is_mine then 'Your pitch'
           when p.fit is not null then p.fit
           when p.friend then 'Your friend'
           when p.idea_ov >= 2 then 'Close to an idea of yours'
           when p.int_ov >= 1 then 'Touches on what you''re into'
           when p.talking then 'You''re talking about this'
           else 'New in ' || coalesce((select c.name from cities c where c.slug = p.city), 'your city') end,
         (select th.id from pitch_threads th where th.pitch_id = p.id and th.other_id = me)
  from picked p
  join profiles a on a.id = p.author_id
  where case when coalesce(p_view, 'for_you') = 'all'
             then not p.is_mine
             else not p.is_mine and (p.relevant or p.filler_rank <= 8) end
  order by case when coalesce(p_view, 'for_you') = 'all' then 0 else (case when p.relevant then 1 else 0 end) end desc,
           case when coalesce(p_view, 'for_you') = 'all' then extract(epoch from p.created_at) else p.score end desc
  limit least(coalesce(p_limit, 40), 60);
end $$;
