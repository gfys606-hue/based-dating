-- Seed the feed (Home + Discover) with a stream of posts, about 3/4 people building
-- unconventional, scrappy solutions to real problems themselves, and about 1/4 the latest
-- big-name tech and inventions -- mixed in order rather than two separate blocks.
--  * Authored by existing non-admin members (test profiles if any exist, otherwise any other
--    active member) round-robin, never the owner -- Home hides your own posts from yourself.
--  * Spread across the last couple of days (not all at once) so it reads as an ongoing stream
--    rather than a dump.
--  * Skips a post if its exact text is already in the table, so this is safe to re-run.

do $$
declare
  v_authors uuid[];
  -- 1:1 with v_posts below, in the same order (not round-robin over a shorter list) --
  -- each post gets the topic that actually fits it.
  v_topic_slugs text[] := array[
    'diy','agriculture','robotics','space','energy-tech','product-design','ai','startups',
    'gadgets','gadgets','small-business','ai','energy-tech','evs','entrepreneurship','data',
    'side-hustles','data','software'
  ];
  v_posts text[] := array[
    -- builders (unconventional, scrappy, one person solving it themselves)
    'A guy built a $40 water filter out of sand, charcoal and a 5-gallon bucket that clears a liter of water in under a minute -- no grid, no replacement cartridges. Sometimes the breakthrough isn''t a new material, it''s refusing to buy the expensive version.',
    'A teenager on her family''s farm built a solar-powered fridge from scrap parts and a thermoelectric cooler instead of a compressor -- no fuel, no noise, runs off one panel. Her neighbors are now asking her to build them one too.',
    'An orchard owner tired of losing bees built a pollinating drone that bumps between blossoms like an actual insect, out of a hobby quadcopter and a 3D-printed brush. Didn''t wait for a lab -- just needed this year''s crop pollinated.',
    -- latest tech / inventions (the ~25% mix)
    'Starship''s booster was caught out of the sky by the launch tower''s arms instead of landing on legs or a barge. Fully reusable orbital rockets could make getting to space 100x cheaper within a decade. What would you build if a launch cost what a plane ticket does today?',
    'A mechanic converts old trucks to electric in his own shop using salvaged battery packs pulled from wrecked EVs, at a fraction of a factory conversion kit''s price. Could junkyards end up being the unlikely supply chain for the next decade of EVs?',
    'Someone designed a prosthetic leg for a three-legged dog from a 3D scan and a printer that costs less than a nice bike, then put the design file online for free. Any vet clinic with a printer can make the next one in an afternoon.',
    'The newest research models can now work through multi-hour reasoning chains on open problems instead of just answering one question at a time. We''ve gone from autocomplete to something that looks like it''s actually planning. Where''s the line between a tool and a collaborator, for you?',
    'Two college students are using mushroom mycelium to break down plastic waste instead of melting or burning it, growing the fungus directly on shredded bottles inside an old shipping container. Their first "factory" cost less than a used car.',
    'A nurse frustrated with $400 diagnostic kits built her own from a phone camera, a 3D-printed lens attachment and open-source software, for under $20 in parts. The expensive version wasn''t solving the problem -- it was pricing people out of it.',
    'A paralyzed patient is playing games and browsing the web using a cursor controlled by thought alone, a year after a brain-computer interface implant. It went from lab demo to someone''s daily life fast. Would you get one if it gave you a real edge?',
    'A welder turned shipping containers into off-grid tiny homes for under $15,000 each, insulated with recycled denim and wired for solar from day one. He''s booked eight months out, still doing it solo.',
    'A small team trained a tiny, offline model to spot crop disease from a phone photo in places with no reliable internet, instead of chasing a bigger cloud model. Is making something deliberately dumber the unconventional move that actually gets it used?',
    'A handful of fusion startups say net-positive power on the grid could be 10-15 years out, not the "always 30 years away" joke it''s been since the 1950s. If it actually lands, what changes first -- your power bill, or the whole energy map?',
    'A father built an electric, wheelchair-accessible bike for his son out of a regular e-bike frame and a welded sidecar, because nothing on the market fit what his kid actually needed. The hardest problems to solve are often the ones built for an audience of one.',
    'A fisherman''s co-op started selling straight to restaurants same-day, cutting out three layers of middlemen, using nothing but a group chat and a shared spreadsheet before anyone wrote a line of code. The business was working before the app even existed.',
    'AI models can now predict a protein''s 3D shape from its genetic sequence in seconds, work that used to take years to measure by hand in a lab. The entire predicted structure database was made free for researchers everywhere. How many diseases get cured faster because of a tool like that?',
    'A machinist builds custom prosthetic hands for kids on his home 3D printer, in whatever color or superhero theme they ask for, and charges only for materials. Kids outgrow a $10,000 prosthetic every year or two -- what changes once the replacement costs $50?',
    'A retired engineer is mapping every pothole in his city himself, with a $30 vibration sensor strapped to his bike feeding a spreadsheet, because the city''s official reporting app sat unused. Sometimes the fix is just showing up with better data than the people who were supposed to collect it.',
    'A solo developer built a translation app for sign language instead of spoken language, a niche none of the big players had touched, after watching his deaf cousin struggle at a doctor''s appointment. The audience nobody else wanted turned out to be the whole point.'
  ];
  i int;
  v_author uuid;
  v_topic_id int;
  v_kind text;
  v_created timestamptz;
  v_made int := 0;
begin
  select array_agg(id) into v_authors from (
    select id from profiles where coalesce(is_test, false) and status = 'active'
    union all
    select id from profiles
     where not coalesce(is_test, false) and not coalesce(is_admin, false) and status = 'active'
    limit 10
  ) x;

  if v_authors is null or array_length(v_authors, 1) = 0 then
    raise notice 'No non-admin member to author these as -- skipping the feed seed.';
    return;
  end if;

  for i in 1 .. array_length(v_posts, 1) loop
    if exists (select 1 from posts where body = v_posts[i]) then continue; end if;

    v_author  := v_authors[1 + ((i - 1) % array_length(v_authors, 1))];
    select id into v_topic_id from topics where slug = v_topic_slugs[1 + ((i - 1) % array_length(v_topic_slugs, 1))];
    if v_topic_id is null then select id into v_topic_id from topics where slug = 'tech'; end if;
    v_kind    := case when right(trim(v_posts[i]), 1) = '?' then 'question' else 'take' end;
    -- Spread over the last couple of days, newest last, so it reads as an ongoing stream.
    v_created := now() - (array_length(v_posts, 1) - i) * interval '4 hours' - (random() * interval '45 minutes');

    insert into posts (author_id, topic_id, kind, body, created_at)
    values (v_author, v_topic_id, v_kind, v_posts[i], v_created);
    v_made := v_made + 1;
  end loop;

  raise notice 'Seeded % feed posts (builders + latest tech mix).', v_made;
end $$;
