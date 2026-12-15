-- Seed the feed (Home + Discover) with a stream of posts, a 3-way mix:
--   ~50% a Based idea that actually got built -- someone pitched it here, it got backed,
--        and now they're posting the result (promotes Based's own Ideas/Pitches loop)
--   ~37% people building unconventional, scrappy solutions to real problems themselves
--   ~13% the latest big-name tech and inventions
-- Interleaved in posting order rather than grouped into three blocks.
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
    'diy','gadgets','agriculture','software','robotics','small-business','space','startups',
    'energy-tech','diy','product-design','diy','ai','software','startups','gadgets',
    'gadgets','entrepreneurship','small-business','data','ai','diy','energy-tech','software',
    'evs','agriculture','entrepreneurship','software','data','product-design','side-hustles',
    'software','data','gadgets','software','diy','software','software'
  ];
  v_posts text[] := array[
    -- builders (unconventional, scrappy, one person solving it themselves)
    'A guy built a $40 water filter out of sand, charcoal and a 5-gallon bucket that clears a liter of water in under a minute -- no grid, no replacement cartridges. Sometimes the breakthrough isn''t a new material, it''s refusing to buy the expensive version.',
    -- Based-built: idea posted here, then actually built
    'Posted this as a half-formed idea on Based''s Ideas board two months ago: a vending machine that dispenses spare phone chargers for a dollar. Built three units, installed them at two gyms downtown. The idea only existed because someone backed it here first.',
    'A teenager on her family''s farm built a solar-powered fridge from scrap parts and a thermoelectric cooler instead of a compressor -- no fuel, no noise, runs off one panel. Her neighbors are now asking her to build them one too.',
    'Pitched a tool on Based for splitting group trip expenses without the group chat math fights. Built the MVP over a weekend, forty people from here are already using it. Turns out the hardest part was never the code.',
    'An orchard owner tired of losing bees built a pollinating drone that bumps between blossoms like an actual insect, out of a hobby quadcopter and a 3D-printed brush. Didn''t wait for a lab -- just needed this year''s crop pollinated.',
    'Someone''s Based pitch was a reusable mesh bag that replaces produce bags at the grocery store. She sewed the first hundred herself after three people backed the idea here. A small grocery chain just placed an order.',
    -- latest tech / inventions
    'Starship''s booster was caught out of the sky by the launch tower''s arms instead of landing on legs or a barge. Fully reusable orbital rockets could make getting to space 100x cheaper within a decade. What would you build if a launch cost what a plane ticket does today?',
    'Floated an idea on Based for a simple app that matches people who want a workout partner at the same gym, same time slot. Built it in two weeks, it''s already running at three gyms in the city. The idea sat for a year before posting it here got it moving.',
    'A mechanic converts old trucks to electric in his own shop using salvaged battery packs pulled from wrecked EVs, at a fraction of a factory conversion kit''s price. Could junkyards end up being the unlikely supply chain for the next decade of EVs?',
    'Pitched a composting bin design on Based built from a food-grade barrel and a hand crank, no electricity needed. A few people backed it, now there''s a batch of twenty built and already sold out in a weekend.',
    'Someone designed a prosthetic leg for a three-legged dog from a 3D scan and a printer that costs less than a nice bike, then put the design file online for free. Any vet clinic with a printer can make the next one in an afternoon.',
    'Someone posted an idea here about a wall-mounted bike rack you can build from scrap pipe for under $15. Turned it into a cut-sheet and a short video, and now neighbors are building their own off the post.',
    'The newest research models can now work through multi-hour reasoning chains on open problems instead of just answering one question at a time. We''ve gone from autocomplete to something that looks like it''s actually planning. Where''s the line between a tool and a collaborator, for you?',
    'Pitched a tool for small landlords to split utility bills fairly across units without a spreadsheet fight every month. Built it after three people backed the idea on Based, and now it''s running in six buildings.',
    'Two college students are using mushroom mycelium to break down plastic waste instead of melting or burning it, growing the fungus directly on shredded bottles inside an old shipping container. Their first "factory" cost less than a used car.',
    'An idea posted here about a $25 soil-moisture sensor for backyard gardens turned into an actual product after two people offered to help build it. The first batch of fifty sold out before the second batch was even finished.',
    'A nurse frustrated with $400 diagnostic kits built her own from a phone camera, a 3D-printed lens attachment and open-source software, for under $20 in parts. The expensive version wasn''t solving the problem -- it was pricing people out of it.',
    'Pitched the idea of a shared tool library for the neighborhood on Based -- ladders, pressure washers, things nobody needs more than twice a year. Got backed, built the intake system in a weekend, and there are 40 members already.',
    'A paralyzed patient is playing games and browsing the web using a cursor controlled by thought alone, a year after a brain-computer interface implant. It went from lab demo to someone''s daily life fast. Would you get one if it gave you a real edge?',
    'Someone''s Based pitch was a simple dashboard for food trucks to see which corners actually sell on which days, instead of guessing. Built it off the idea, and three trucks are using it to plan their week now.',
    'A welder turned shipping containers into off-grid tiny homes for under $15,000 each, insulated with recycled denim and wired for solar from day one. He''s booked eight months out, still doing it solo.',
    'Posted an idea here for a foldable cargo trailer that fits in a single garage spot, welded the first prototype after someone backed it. Now building the second batch for the people who backed the idea.',
    'A small team trained a tiny, offline model to spot crop disease from a phone photo in places with no reliable internet, instead of chasing a bigger cloud model. Is making something deliberately dumber the unconventional move that actually gets it used?',
    'Pitched a low-cost hearing-test app using just a phone''s speaker and headphones, nothing fancy. Built it after the idea got backed here, and a local clinic is now using it for first-pass screening.',
    'A handful of fusion startups say net-positive power on the grid could be 10-15 years out, not the "always 30 years away" joke it''s been since the 1950s. If it actually lands, what changes first -- your power bill, or the whole energy map?',
    'A father built an electric, wheelchair-accessible bike for his son out of a regular e-bike frame and a welded sidecar, because nothing on the market fit what his kid actually needed. The hardest problems to solve are often the ones built for an audience of one.',
    'An idea for a community seed-swap box, built from an old newspaper box nobody wanted, got backed on Based and now there are six of them around the neighborhood.',
    'A fisherman''s co-op started selling straight to restaurants same-day, cutting out three layers of middlemen, using nothing but a group chat and a shared spreadsheet before anyone wrote a line of code. The business was working before the app even existed.',
    'Someone pitched a tool here for splitting a single Based idea into tasks other people could actually build pieces of, instead of one person doing everything. Built it. Ironically, it''s now how most ideas on here get built.',
    'AI models can now predict a protein''s 3D shape from its genetic sequence in seconds, work that used to take years to measure by hand in a lab. The entire predicted structure database was made free for researchers everywhere. How many diseases get cured faster because of a tool like that?',
    'Posted an idea for an electric assist kit that bolts onto an old wheelchair, and built the first one for a backer''s father after the idea got traction here. Now taking orders for five more.',
    'A machinist builds custom prosthetic hands for kids on his home 3D printer, in whatever color or superhero theme they ask for, and charges only for materials. Kids outgrow a $10,000 prosthetic every year or two -- what changes once the replacement costs $50?',
    'Pitched a shared spreadsheet-turned-app for babysitting co-ops to track hours without anyone keeping score by memory. Built it in a week after three parents backed the idea, and now four co-ops use it.',
    'A retired engineer is mapping every pothole in his city himself, with a $30 vibration sensor strapped to his bike feeding a spreadsheet, because the city''s official reporting app sat unused. Sometimes the fix is just showing up with better data than the people who were supposed to collect it.',
    'An idea for a simple sensor that texts you when your sump pump fails, before the basement floods, got backed here and built within a month. The guy who pitched it flooded his own basement twice before building the fix.',
    'A solo developer built a translation app for sign language instead of spoken language, a niche none of the big players had touched, after watching his deaf cousin struggle at a doctor''s appointment. The audience nobody else wanted turned out to be the whole point.',
    'Someone pitched turning a shipping pallet into a modular garden bed kit anyone could flat-pack and assemble. Got backed, built a hundred of them, and sold out twice.',
    'Pitched an idea for a shared repair log so neighbors stop re-diagnosing the same furnace problem every winter. Built it after it got backed on Based, and now three streets are using it.'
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
    v_created := now() - (array_length(v_posts, 1) - i) * interval '2 hours' - (random() * interval '30 minutes');

    insert into posts (author_id, topic_id, kind, body, created_at)
    values (v_author, v_topic_id, v_kind, v_posts[i], v_created);
    v_made := v_made + 1;
  end loop;

  raise notice 'Seeded % feed posts (Based-built + builders + latest tech mix).', v_made;
end $$;
