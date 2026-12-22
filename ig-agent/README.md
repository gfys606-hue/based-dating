# Based IG Agent

Instagram equivalent of `x-agent`'s "Based Scout" — its only job is finding potential new
members for Based, never posting content. It never DMs a stranger automatically; everything a
human needs to review goes through a draft → approve → send flow, same as X.

## What it does

- **Comment scouting** (`scout.ts`, source `"comment"`): pulls comments on Based's own recent
  Instagram posts, scores each commenter's fit with an LLM, and — only for strong-fit comments,
  capped per run — posts one short, generic public reply (never the invite itself). Every
  commenter it looks at, regardless of score, gets a row in `ig_scout_candidates` so Dane can see
  what Scout is seeing.
- **Open-DM scouting** (`scout.ts`, source `"dm"`): looks at Instagram conversations where the
  *other person* messaged Based first, and scores/drafts a reply for ones Scout hasn't seen yet.
- **Sending** (`send-dm.ts`): sends the single oldest `ig_scout_candidates` row with
  `status = 'approved'`, same one-at-a-time pattern as `x-agent/send-dm.ts`. Nothing here ever
  sets a row to `approved` — that's done by hand in the Supabase Table Editor.

## Why this is scoped differently than the X version

Three things about Instagram/Meta's platform make a literal copy of X's Scout impossible to do
both compliantly and with the kind of unattended cron-job script this repo already uses:

1. **No "search mentions across the platform" endpoint.** X's Scout works by polling
   `GET /2/users/:id/mentions` — anyone, anywhere, who @-mentions the account. Instagram's Graph
   API has no equivalent search; it only exposes comments on *your own* posts via polling.
2. **Meta forbids opening a DM with a stranger.** Instagram's messaging policy only allows a
   business account to message people who have messaged it first (the standard 24-hour window,
   extendable only for specific non-marketing use cases). There's no compliant way to "find
   someone on Instagram and DM them first" the way the agreed-on X design finds someone and
   *drafts* a DM for Dane to approve and send cold. So on Instagram, a drafted DM can only ever
   be *sent* to someone who has already opened a conversation themselves.
3. **Catching a tag/mention on someone else's own post needs a webhook, not a cron job.** Meta
   only pushes that event (the `mentions` field) to a subscribed HTTPS endpoint in real time — it
   isn't something you can poll for on a schedule the way comments or conversations are. That's
   different infrastructure (a small always-on server, not a GitHub Actions cron script) than
   everything else in this repo. **Not built here** — see "Possible follow-up" below.

So this agent covers the two sources that are both pollable and compliant (comments on Based's
own posts, and people who've already DMed first), and documents the mentions gap rather than
silently dropping it or building something that would violate Meta's terms.

## Scheduled workflows

- `.github/workflows/ig-agent-scout.yml` — every 6 hours
- `.github/workflows/ig-agent-send-dm.yml` — every 2 hours

## Setup

See `DEPLOY.md`.

## Possible follow-up: catching mentions on other people's posts

Would need a small always-on HTTPS endpoint (not a GitHub Actions job) subscribed to the
Instagram `mentions` webhook field in the Meta App Dashboard, which verifies a `hub.challenge`
on setup and then receives a payload each time someone tags Based in a post/story. That payload
only gives you a `comment_id` or `media_id` to fetch via `GET /{ig-business-id}?fields=mentioned_comment{...}` or `mentioned_media{...}` — it doesn't arrive with the commenter's full
profile, so the fetch-and-score logic here would mostly carry over once that endpoint exists.
Flagging this as a real gap rather than building it now, since it changes the deployment shape
(needs a host, not just repo secrets) — worth a separate conversation if it matters enough to
justify running a server for it.
