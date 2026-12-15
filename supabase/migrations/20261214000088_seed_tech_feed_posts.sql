-- RETRACTED (Dec 14 2026): this migration used to seed the feed with invented "someone built
-- this" posts, including ones that claimed specific ideas were pitched, backed and built on
-- Based itself. None of that happened -- it was fabricated content, which is fake social proof
-- for the platform and not something to ship. The body was replaced with this no-op rather than
-- deleted outright, so the migration history stays honest about what ran. The posts it already
-- inserted on the live database are removed by the migration right after this one
-- (20261214000089_retract_fabricated_feed_posts.sql). A daily agent that kept adding more posts
-- like these (x-agent/src/feed-generate.ts) has been removed from the repo entirely.
select 1;
