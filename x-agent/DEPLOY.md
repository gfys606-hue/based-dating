# Deploying the X agent (GitHub Actions, in this repo)

The agent runs as three scheduled workflows at the repo root — no server, no long-running process.

## 1. Run the migration

The table lives in the same Supabase project as the rest of Based (`dzfnetcoyxjyjtmorfgk`).

- In the Supabase SQL editor, run `supabase/migrations/20261202000080_x_agent_posts.sql` (or `supabase db push` if you manage migrations via the CLI — it'll pick this one up along with anything else pending).

## 2. Set up X API access

- Create an X developer app with user-context posting enabled.
- Generate a user access token with write permission → this is `X_ACCESS_TOKEN`.
- Check your app's access tier supports tweet lookup (`GET /2/tweets`) if you want engagement tracking to work — the free tier often doesn't.

## 3. Add repository secrets

Repo → **Settings → Secrets and variables → Actions**.

Secrets (sensitive — the app's `SUPABASE_ANON_KEY` already used elsewhere in this repo is NOT enough here; the agent needs the privileged service-role key):
- `OPENAI_API_KEY`
- `SUPABASE_SERVICE_ROLE_KEY` — Supabase dashboard → Settings → API → service_role key
- `X_ACCESS_TOKEN`

Variables (optional — defaults are used if omitted):
- `X_AGENT_MODEL` (default `gpt-5`)
- `X_AGENT_AUTO_PUBLISH` (default `false` — keep this until you trust the drafts)
- `X_AGENT_POSTS_PER_DAY` (default `5`)
- `X_AGENT_MIN_HOURS_BETWEEN_POSTS` (default `2` — keep in sync with the `x-agent-publish.yml` cron interval)

(These are prefixed `X_AGENT_` to avoid clashing with any other repo variables of the same short name.)

## 4. Match the publish schedule

`x-agent-publish.yml` runs every 2 hours by default (`cron: "0 */2 * * *"`). If you change `X_AGENT_MIN_HOURS_BETWEEN_POSTS`, edit that cron line to match.

GitHub Actions cron is always UTC. `x-agent-generate.yml` defaults to 13:00 UTC (9 AM America/Halifax) — adjust if you want drafts generated at a different local time, and recheck around DST changes.

## 5. Test before trusting it

- Push to `main`, then go to the **Actions** tab and run `Based X Agent — generate` manually. Check the `x_posts` table in Supabase for new draft rows.
- With auto-publish off, manually set a row's `status` to `approved`, then run `Based X Agent — publish` manually and confirm it posts and updates the row.
- Run `Based X Agent — track engagement` manually a day or two after a post goes live and confirm `like_count`/`engagement_score` populate.
- Only flip `X_AGENT_AUTO_PUBLISH` to `true` once you're happy with the generated voice.

## How the engagement learning works

Once 10+ published posts in the last 30 days have scores, `generate.ts` pulls the 5 best- and 5 worst-performing as "what resonated" / "what didn't" signal for the model — not templates to copy. Before that threshold, it generates on brand voice alone.
