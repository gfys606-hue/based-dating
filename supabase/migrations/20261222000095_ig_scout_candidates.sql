-- Instagram equivalent of scout_candidates (20261222000094), used by ig-agent/. Same
-- service-role-only pattern: no RLS policies, only the ig-agent scripts (via
-- SUPABASE_SERVICE_ROLE_KEY) read or write this table.

create table public.ig_scout_candidates (
  id                   uuid primary key default gen_random_uuid(),
  ig_user_id           text not null unique,
  ig_username          text not null,
  source               text not null check (source in ('comment', 'dm')),
  source_post_id       text,
  source_text          text,
  fit_score            numeric,
  fit_notes            text,
  dm_draft             text,
  status               text not null default 'drafted'
                       check (status in ('drafted', 'approved', 'sent', 'dismissed')),
  replied_publicly_at  timestamptz,
  sent_at              timestamptz,
  created_at           timestamptz not null default now()
);

create index ig_scout_candidates_status_idx on public.ig_scout_candidates(status);
create index ig_scout_candidates_fit_score_idx on public.ig_scout_candidates(fit_score);

alter table public.ig_scout_candidates enable row level security;
-- No policies: only the service-role key (used by the ig-agent scripts) can read/write.
