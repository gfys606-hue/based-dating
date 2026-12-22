# Deploying the IG agent (GitHub Actions, in this repo)

The agent runs as two scheduled workflows at the repo root — no server, no long-running process
(see README.md for why the "catch a mention on someone else's post" idea isn't included — that
one *would* need a server).

## 1. Run the migration

Same Supabase project as the rest of Based (`dzfnetcoyxjyjtmorfgk`).

- In the Supabase SQL editor, run `supabase/migrations/20261222000095_ig_scout_candidates.sql`
  (or `supabase db push` if you manage migrations via the CLI).

## 2. Set up Instagram Graph API access

This needs an Instagram **Business or Creator** account linked to a Facebook Page, and a Meta
Developer App — you said this part is already set up, so the steps below are about pulling the
two values this agent actually needs out of that setup, not creating it from scratch.

1. In [Meta Business Suite](https://business.facebook.com) or the App Dashboard, confirm the
   Instagram account is connected to a Facebook Page you control.
2. Get `IG_BUSINESS_ID` (the Instagram account's numeric id, not the @handle): in the App
   Dashboard's Graph API Explorer, call `GET /me/accounts` with a Page token, then
   `GET /{page-id}?fields=instagram_business_account` — the returned id is `IG_BUSINESS_ID`.
3. Get `IG_ACCESS_TOKEN`: use a **System User access token** (Meta Business Settings → System
   Users) rather than a personal user token — a System User token doesn't expire on its own,
   which matters since this runs unattended on a schedule. It needs these permissions:
   - `instagram_basic`
   - `instagram_manage_comments` (read + reply to comments)
   - `instagram_manage_messaging` (read conversations, send messages)
   - `pages_show_list` / `pages_read_engagement` (to resolve the Page ↔ IG account link)
4. If any of those permissions show as requiring **App Review** for Advanced Access (likely for
   `instagram_manage_messaging` once you're past a small testing scope), submit for review with a
   short screen recording of the comment-reply and DM-reply flows. Standard Access usually covers
   a handful of test users/roles on the app without review — fine for trying this out before
   going live.
5. `GRAPH_API_VERSION` — use whatever's current in the [Graph API changelog](https://developers.facebook.com/docs/graph-api/changelog)
   when you set this up; versions deprecate roughly every two years, so this will need bumping
   occasionally (`.env.example` defaults to `v21.0`, which was current when this was written in
   December 2026 — verify before relying on it).

## 3. Add repository secrets

Repo → **Settings → Secrets and variables → Actions**.

Secrets:
- `OPENAI_API_KEY` (reuse the same one as x-agent)
- `SUPABASE_SERVICE_ROLE_KEY` (reuse the same one as x-agent)
- `IG_ACCESS_TOKEN`
- `IG_BUSINESS_ID`

Variables (optional — defaults are used if omitted):
- `GRAPH_API_VERSION` (default `v21.0`)
- `IG_SCOUT_MEDIA_LOOKBACK` (default `10` — how many recent posts to pull comments from per run)
- `IG_SCOUT_LOOKBACK_HOURS` (default `24` — keep at least as wide as the scout cron interval)
- `SCOUT_MIN_SCORE_TO_REPLY` (default `7`, out of 10 — shared variable name with x-agent is fine,
  both default to the same value; set separately if you want different bars)
- `SCOUT_MAX_REPLIES_PER_RUN` (default `3`)
- `IG_SCOUT_MAX_CONVERSATIONS_PER_RUN` (default `25`)

## 4. Test before trusting it

- Push to `main`, go to the **Actions** tab, run `IG Scout — find candidates` manually, and check
  `ig_scout_candidates` in Supabase for new rows with sensible `fit_score`/`fit_notes`/`dm_draft`
  values. Read a few drafted DMs yourself before trusting the voice.
- Before approving any `source = 'comment'` row for sending: confirm that person has actually
  opened a DM conversation with Based themselves (check the Instagram inbox) — Meta's rules don't
  allow messaging someone who's only commented and never messaged first. A `source = 'dm'` row is
  always safe to approve, since it only exists because they messaged first.
- Manually set one such row's `status` to `approved`, run `IG Scout — send approved DM` manually,
  and confirm it sends and the row updates to `sent`.
