# Based X Agent

An AI content agent for Based's X (Twitter) account. Generates brand-aligned posts, stores them in the same Supabase project as the rest of Based (table `x_posts`, service-role only — see `supabase/migrations/20261202000080_x_agent_posts.sql` at the repo root), and publishes approved posts through the X API. Learns from engagement over time.

## What it does

- Generates original X posts around the Based brand (`src/brand.ts`)
- Supports approval mode by default; autonomous publishing when `AUTO_PUBLISH=true`
- Avoids automated replies, mass follows, mass likes, and other risky engagement automation
- Tracks engagement (likes, retweets, replies, quotes) on published posts
- Feeds back what's working (and what isn't) into future generation, once there's enough data

## Running in this repo

This folder is self-contained but shares the main Based Supabase project. Scheduling is handled by GitHub Actions at the repo root:
- `.github/workflows/x-agent-generate.yml` — daily, generates a day's worth of drafts
- `.github/workflows/x-agent-publish.yml` — every 2 hours, publishes the next ready post
- `.github/workflows/x-agent-track-engagement.yml` — every 6 hours, scores published posts

See `DEPLOY.md` in this folder for one-time setup (secrets, running the migration, testing).

## Local development

1. `cd x-agent`
2. Copy `.env.example` to `.env` and fill in credentials
3. `npm install`
4. `npm run generate` — creates drafts
5. `npm run publish` — publishes the next approved (or draft, if `AUTO_PUBLISH=true`) post
6. `npm run track-engagement` — updates engagement scores on recent posts

Keep `AUTO_PUBLISH=false` until you've tested the voice and content.

## X credentials

Uses OAuth 1.0a (`X_API_KEY`, `X_API_KEY_SECRET`, `X_ACCESS_TOKEN`, `X_ACCESS_TOKEN_SECRET`) rather than OAuth 2.0 — those tokens don't expire, which suits a scheduled job better than a short-lived user-context token would. See `DEPLOY.md` for exactly where to find each value in the X developer portal. The agent only needs posting (and, for engagement tracking, read) access — don't give it credentials for unrelated actions.

**Note:** reading tweet metrics requires an X API tier with tweet lookup access — the free tier has historically only allowed posting. If `track-engagement` fails with 401/403, that's likely why; posting is unaffected either way.

## Important

This is deliberately a content-and-publishing agent, not an engagement-spam bot. X's rules and API capabilities can change, so review current X automation rules before enabling autonomous behavior.

## In-app feed agent (unrelated to X)

This folder also holds `src/feed-generate.ts`, a separate daily job that refreshes the
app's own Home/Discover feed (Supabase table `posts`) with a mix of scrappy/unconventional
builder stories and latest-tech posts. It shares this package's dependencies but needs none
of the X credentials above -- only `OPENAI_API_KEY`, `SUPABASE_URL` and
`SUPABASE_SERVICE_ROLE_KEY`. Scheduled by `.github/workflows/feed-generate.yml` (daily); run
locally with `npm run feed-generate`.
