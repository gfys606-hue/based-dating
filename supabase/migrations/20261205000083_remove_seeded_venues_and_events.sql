-- Undo 20261125000075_city_spots_events.sql: remove the real, named third-party venues and their
-- real events from Spots/Events.
--  * Un-partners each seeded venue (deletes its row from `venues`, so it stops showing as a
--    "Partner venue" Spot and loses its verified badge/passes/perks). The underlying `places` row
--    is left in place (harmless, and other data may reference it), just no longer a venue.
--  * Deletes the specific real events that migration posted (matched the same way it checked for
--    duplicates: title + start time), so they no longer show in Events even if still upcoming.
--  * Safe to re-run.

-- Un-partner the venues found by osm_id.
delete from venues where place_id in (
  select id from places where osm_id in (
    'node/4838749324', 'node/12750849145', 'node/13129949701', 'node/9980944103',
    'node/12854757223', 'node/13707307562', 'node/12641820076', 'node/12765476601',
    'node/7647499486', 'node/6820739726'
  )
);

-- Un-partner the venues that had no osm_id, found by name + location instead.
delete from venues where place_id in (
  select p.id from places p
    join (values
      ('Alchemy',            53.545764::double precision, -113.496168::double precision),
      ('The Bower',          53.541047, -113.502169),
      ('Bar Trove',          53.541886, -113.491036),
      ('Dolly''s Cocktail Bar', 53.537457, -113.508770),
      ('Hellogoodbye Bar',   49.275463, -123.121328),
      ('Secrette',           43.653262,  -79.374182),
      ('Bibliothèque',       43.649128,  -79.389207),
      ('S''cream Speakeasy', 43.670272,  -79.392102),
      ('Bar Serene',         43.655240,  -79.416400),
      ('Reid''s Distillery', 43.655200,  -79.340408)
    ) as nl(name, lat, lng) on lower(p.name) = lower(nl.name)
      and abs(p.lat - nl.lat) < 0.002 and abs(p.lng - nl.lng) < 0.002
);

-- Delete the specific real events that migration posted (same title + start time it used).
delete from events where (title, starts_at) in (
  values
    ('Tech the Halls',                                 '2026-12-03 17:30 America/Edmonton'::timestamptz),
    ('Tech Talent Tuesdays',                            '2026-12-08 16:30 America/Edmonton'::timestamptz),
    ('Community Connect: founders'' networking lunch',  '2026-12-10 11:30 America/Edmonton'::timestamptz),
    ('Trooper New Year''s Eve',                         '2026-12-31 20:00 America/Edmonton'::timestamptz),
    ('The Funk Hunters',                                '2026-12-04 20:00 America/Edmonton'::timestamptz),
    ('Handel''s Messiah',                               '2026-12-11 19:30 America/Edmonton'::timestamptz),
    ('New Year''s Eve with Pro Coro Canada',             '2026-12-31 19:30 America/Edmonton'::timestamptz),
    ('Studio 54 NYE Bash',                              '2026-12-31 20:00 America/Edmonton'::timestamptz),
    ('Mezcal Workshop & Taco Tasting',                  '2026-12-10 18:30 America/Vancouver'::timestamptz),
    ('NYE Glitz & Glamour Party',                       '2026-12-31 18:00 America/Vancouver'::timestamptz),
    ('Holiday Sundays at Reid''s',                      '2026-12-06 16:00 America/Toronto'::timestamptz),
    ('Studio 32: NYE at Reid''s Distillery',            '2026-12-31 21:00 America/Toronto'::timestamptz)
);
