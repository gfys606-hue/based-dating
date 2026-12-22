# Based X Agent

An AI content agent for Based's X (Twitter) account. Generates brand-aligned posts, stores them in the same Supabase project as the rest of Based (table `x_posts`, service-role only — see `supabase/migrations/20261202000080_x_agent_posts.sql` at the repo root), and publishes approved posts through the X API. Learns from engagement over time.

## What it does

- Generates original X posts around the Based brand (`src/brand.ts`)
- Supports approval mode by default; autonomous publishing when `AUTO_PUBLISH=true`
- Avoids automated replies, mass follows, mass likes, and other risky engagement automation
- Tracks engagement (likes, retweets, replies, quotes) on published posts
- Feeds back what's working (and what isn't) into future generation, once there's enough data
- **Scout** (`scout.ts`): finds potential new members from people who mention the account on X,
  scores how well they fit (builder/founder signal, Calgary, active poster vs. lurker), and
  drafts a personalized invite DM — see "Scout: finding new members" below. It posts a short
  public reply automatically for strong-fit candidates (capped per run), but the invite DM
  itself is **never sent without approval** — see the note in that section.

## Running in this repo

This folder is self-contained but shares the main Based Supabase project. Scheduling is handled by GitHub Actions at the repo root:
- `.github/workflows/x-agent-generate.yml` — daily, generates a day's worth of drafts
- `.github/workflows/x-agent-publish.yml` — every 2 hours, publishes the next ready post
- `.github/workflows/x-agent-track-engagement.yml` — every 6 hours, scores published posts
- `.github/workflows/x-agent-scout.yml` — every 6 hours, finds and scores new-member candidates
- `.github/workflows/x-agent-send-dm.yml` — every 2 hours, sends the next *approved* candidate's DM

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

## Scout: finding new members

`scout.ts` looks at recent mentions of the Based account, and for each person who hasn't been
seen before:
1. Asks the model to score fit 0–10 (builder/founder signal, Calgary location as a plus not a
   requirement, real activity vs. lurking) and write one line explaining why.
2. If the fit is strong (`SCOUT_MIN_SCORE_TO_REPLY`, default 7) **and** this run hasn't already
   hit its reply cap (`SCOUT_MAX_REPLIES_PER_RUN`, default 3), posts one short, generic, on-brand
   public reply under their mention — an acknowledgement, never the invite itself.
3. Drafts a short, specific invite DM in Based's voice (also only above the fit threshold).
4. Records all of this in `scout_candidates` (service-role only, same as `x_posts`) with
   `status = 'drafted'`.

**Nothing is ever DMed automatically.** Review candidates in the Supabase Table Editor
(`scout_candidates`, ordered by `fit_score`), edit `dm_draft` if you want to, then set `status`
to `approved`. `send-dm.ts` only ever sends the oldest `approved` row with no `sent_at` yet — one
per run — and marks it `sent`. Set a row's `status` to `dismissed` to skip it without sending.

This mirrors the existing draft → approve → publish pattern for `x_posts`, and keeps the same
reasoning: a human decides what actually reaches a stranger.

## Important

This is deliberately a content-and-publishing agent, not an engagement-spam bot — Scout's public
replies are capped and generic for the same reason. X's rules and API capabilities can change, so
review current X automation rules before enabling autonomous behavior, and don't raise
`SCOUT_MAX_REPLIES_PER_RUN` without first checking X's current automation/spam policy.
