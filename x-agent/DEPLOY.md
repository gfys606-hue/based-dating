# Deploying the X agent (GitHub Actions, in this repo)

The agent runs as five scheduled workflows at the repo root — no server, no long-running process.

## 1. Run the migrations

The tables live in the same Supabase project as the rest of Based (`dzfnetcoyxjyjtmorfgk`).

- In the Supabase SQL editor, run `supabase/migrations/20261202000080_x_agent_posts.sql` and `supabase/migrations/20261222000094_scout_candidates.sql` (or `supabase db push` if you manage migrations via the CLI — it'll pick these up along with anything else pending).

## 2. Set up X API access

The agent uses OAuth 1.0a, not OAuth 2.0 — those tokens don't expire, which matters since this runs unattended on a schedule rather than with someone there to re-authorize it every couple hours.

1. In the [X developer portal](https://developer.x.com), create a Project and an App (Free tier supports posting).
2. In the App's **User authentication settings**, turn on OAuth 1.0a (or just set read/write permissions — enabling user auth with Read and Write is what matters here) and set permissions to **Read and write**.
3. On the **Keys and tokens** tab:
   - Copy **API Key and Secret** → `X_API_KEY`, `X_API_KEY_SECRET`
   - Under **Access Token and Secret**, click Generate (or Regenerate, if permissions just changed) → `X_ACCESS_TOKEN`, `X_ACCESS_TOKEN_SECRET`
4. Check your app's access tier supports tweet lookup (`GET /2/tweets`) if you want engagement tracking to work — the free tier often doesn't. Posting works regardless.
5. Scout needs two more things on top of posting:
   - The mentions lookup (`GET /2/users/:id/mentions`) — check your tier supports this the same way you'd check tweet lookup.
   - **Direct Messages permission**: in the app's **User authentication settings**, the permission level needs to include Direct Messages (not just Read and write). After changing it, regenerate the Access Token and Secret on the **Keys and tokens** tab — permission changes don't apply to tokens that already exist — and update `X_ACCESS_TOKEN`/`X_ACCESS_TOKEN_SECRET` everywhere (local `.env` and the repo secret) to the new values.
   - If DM sending isn't set up yet, that's fine — `scout.ts` (finding/scoring candidates, drafting DMs, public replies) works independently of `send-dm.ts` (actually sending one). You can run Scout and review candidates in Supabase before ever touching DM permissions.

## 3. Add repository secrets

Repo → **Settings → Secrets and variables → Actions**.

Secrets (sensitive — the app's `SUPABASE_ANON_KEY` already used elsewhere in this repo is NOT enough here; the agent needs the privileged service-role key):
- `OPENAI_API_KEY`
- `SUPABASE_SERVICE_ROLE_KEY` — Supabase dashboard → Settings → API → service_role key
- `X_API_KEY`
- `X_API_KEY_SECRET`
- `X_ACCESS_TOKEN`
- `X_ACCESS_TOKEN_SECRET`

Variables (optional — defaults are used if omitted):
- `X_AGENT_MODEL` (default `gpt-5`)
- `X_AGENT_AUTO_PUBLISH` (default `false` — keep this until you trust the drafts)
- `X_AGENT_POSTS_PER_DAY` (default `5`)
- `X_AGENT_MIN_HOURS_BETWEEN_POSTS` (default `2` — keep in sync with the `x-agent-publish.yml` cron interval)
- `SCOUT_LOOKBACK_HOURS` (default `12` — keep at least as wide as the scout cron interval below, so no mention window gets skipped)
- `SCOUT_MIN_SCORE_TO_REPLY` (default `7`, out of 10)
- `SCOUT_MAX_REPLIES_PER_RUN` (default `3`)

(These are prefixed `X_AGENT_` to avoid clashing with any other repo variables of the same short name — `SCOUT_*` variables are specific enough not to need the prefix.)

## 4. Match the schedules

`x-agent-publish.yml` runs every 2 hours by default (`cron: "0 */2 * * *"`). If you change `X_AGENT_MIN_HOURS_BETWEEN_POSTS`, edit that cron line to match.

`x-agent-scout.yml` runs every 6 hours by default. If you change it, keep `SCOUT_LOOKBACK_HOURS` at least that wide (overlap is harmless — candidates are skipped if already known). `x-agent-send-dm.yml` runs every 2 hours and just sends whatever's already approved, so its schedule isn't coupled to anything else.

GitHub Actions cron is always UTC. `x-agent-generate.yml` defaults to 13:00 UTC (9 AM America/Halifax) — adjust if you want drafts generated at a different local time, and recheck around DST changes.

## 5. Test before trusting it

- Push to `main`, then go to the **Actions** tab and run `Based X Agent — generate` manually. Check the `x_posts` table in Supabase for new draft rows.
- With auto-publish off, manually set a row's `status` to `approved`, then run `Based X Agent — publish` manually and confirm it posts and updates the row.
- Run `Based X Agent — track engagement` manually a day or two after a post goes live and confirm `like_count`/`engagement_score` populate.
- Only flip `X_AGENT_AUTO_PUBLISH` to `true` once you're happy with the generated voice.
- Run `Based Scout — find candidates` manually and check `scout_candidates` for new rows with sensible `fit_score`/`fit_notes`/`dm_draft` values. Read a few drafted DMs yourself before trusting the voice.
- Only once you're happy with the drafts and have set up DM permission (step 2.5 above): manually set a row's `status` to `approved`, run `Based Scout — send approved DM` manually, and confirm the DM actually sends and the row updates to `sent`.

## How the engagement learning works

Once 10+ published posts in the last 30 days have scores, `generate.ts` pulls the 5 best- and 5 worst-performing as "what resonated" / "what didn't" signal for the model — not templates to copy. Before that threshold, it generates on brand voice alone.
