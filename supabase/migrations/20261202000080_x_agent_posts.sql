-- Based X Agent: drafts, publishing history and engagement scores for the
-- automated X (Twitter) content agent. Lives in x-agent/ at the repo root.
-- Service-role only — no client policies, so the app and its users never see this.

create table public.x_posts (
  id                  uuid primary key default gen_random_uuid(),
  text                text not null,
  status              text not null default 'draft'
                      check (status in ('draft','approved','published','rejected')),
  scheduled_for       timestamptz,
  published_at        timestamptz,
  x_post_id           text,
  created_at          timestamptz not null default now(),
  -- engagement tracking (filled in after publishing by x-agent's track-engagement script)
  like_count          int,
  retweet_count       int,
  reply_count         int,
  quote_count         int,
  engagement_score    numeric,
  metrics_updated_at  timestamptz
);

create index x_posts_status_idx on public.x_posts(status);
create index x_posts_scheduled_idx on public.x_posts(scheduled_for);
create index x_posts_published_idx on public.x_posts(published_at);
create index x_posts_engagement_idx on public.x_posts(engagement_score);

alter table public.x_posts enable row level security;
-- No policies: only the service-role key (used by the x-agent scripts) can read/write.
