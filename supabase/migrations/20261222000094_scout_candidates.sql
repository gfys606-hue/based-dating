-- Based Scout (Dec 22 2026): finds potential new members by watching who mentions/replies to
-- the Based X account, scores fit, and drafts a personalized invite DM. Lives in x-agent/ at the
-- repo root, alongside the existing content agent (same Supabase project, same service-role-only
-- pattern as x_posts — see 20261202000080_x_agent_posts.sql).
--
-- IMPORTANT, by design: nothing here ever auto-DMs a stranger. A public reply (low-risk, visible,
-- not unsolicited — someone already mentioned the account) can happen automatically, capped per
-- run. The DM itself is only ever a draft: Dane reviews it here and flips status to 'approved'
-- (same approval pattern as x_posts) before send-dm.ts will send anything.

create table public.scout_candidates (
  id                   uuid primary key default gen_random_uuid(),
  x_user_id            text not null unique,
  x_handle             text not null,
  name                 text,
  bio                  text,
  location             text,
  source               text not null check (source in ('mention', 'reply')),
  source_post_id       text,
  fit_score            numeric,   -- 0-10, from the model: builder/founder signal, Calgary, active poster
  fit_notes            text,      -- one-line reasoning, for Dane to skim before approving
  dm_draft             text,      -- drafted invite DM in Based's voice; null if fit_score is too low
  status               text not null default 'drafted'
                       check (status in ('drafted', 'approved', 'sent', 'dismissed')),
  replied_publicly_at  timestamptz,  -- public reply under their post, done automatically if fit is strong
  sent_at              timestamptz,  -- DM actually sent — only ever set by send-dm.ts, after approval
  created_at           timestamptz not null default now()
);

create index scout_candidates_status_idx on public.scout_candidates(status);
create index scout_candidates_fit_score_idx on public.scout_candidates(fit_score);

alter table public.scout_candidates enable row level security;
-- No policies: only the service-role key (used by the x-agent scripts) can read/write.
-- Dane reviews and approves candidates directly in the Supabase Table Editor.
