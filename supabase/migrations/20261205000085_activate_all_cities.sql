-- Open every city at once, for now (Dec 5 2026): Calgary and Halifax were already active;
-- Edmonton, Vancouver, Toronto, Austin and Miami were still "coming soon." Same effect as
-- calling admin_set_city_active(slug, true) for each one still closed.
-- Safe to re-run.

update cities set active = true where active = false;

-- Same linking step admin_set_city_active does on open: attach any pre-existing
-- waitlist signups (by city name/slug text) to their now-open city row.
update waitlist w set city_slug = c.slug
from cities c
where w.city_slug is null
  and lower(btrim(w.city)) in (c.slug, lower(c.name));
