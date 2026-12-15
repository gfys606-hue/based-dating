-- Seed the feed (Home + Discover) with a stream of posts about revolutionary tech and
-- inventions, so the feed has real content to scroll through.
--  * Authored by existing non-admin members (test profiles if any exist, otherwise any other
--    active member) round-robin, never the owner -- Home hides your own posts from yourself.
--  * Spread across the last couple of days (not all at once) so it reads as an ongoing stream
--    rather than a dump.
--  * Skips a post if its exact text is already in the table, so this is safe to re-run.

do $$
declare
  v_authors uuid[];
  v_topic_slugs text[] := array[
    'space','ai','robotics','energy-tech','evs','gadgets','product-design',
    'data','software','cybersecurity','ai','space','robotics','energy-tech'
  ];
  v_posts text[] := array[
    'Starship''s booster was caught out of the sky by the launch tower''s arms instead of landing on legs or a barge. Fully reusable orbital rockets could make getting to space 100x cheaper within a decade. What would you build if a launch cost what a plane ticket does today?',
    'The newest research models can now work through multi-hour reasoning chains on open problems instead of just answering one question at a time. We''ve gone from autocomplete to something that looks like it''s actually planning. Where''s the line between a tool and a collaborator, for you?',
    'Humanoid robots are doing warehouse shift work now -- folding, sorting, shelf-stocking -- on the same hardware that does backflips in the demo reel. Years before they show up in anyone''s home, they''re quietly becoming coworkers.',
    'A handful of fusion startups say net-positive power on the grid could be 10-15 years out, not the "always 30 years away" joke it''s been since the 1950s. If it actually lands, what changes first -- your power bill, or the whole energy map?',
    'Solid-state batteries are leaving the lab for real production cars, promising roughly double the range and a fraction of the charge time of today''s lithium-ion packs. Would a 10-minute full charge finally get you off gas?',
    'A paralyzed patient is playing games and browsing the web using a cursor controlled by thought alone, a year after a brain-computer interface implant. It went from lab demo to someone''s daily life fast. Would you get one if it gave you a real edge?',
    'Spatial computing headsets are starting to replace a laptop for actual daily work -- docs, calls, even workouts, all floating wherever you point -- instead of feeling like a gimmick. Does that replace your laptop, or stay a novelty?',
    'AI models can now predict a protein''s 3D shape from its genetic sequence in seconds, work that used to take years to measure by hand in a lab. The entire predicted structure database was made free for researchers everywhere. How many diseases get cured faster because of a tool like that?',
    'Coding assistants are shipping entire pull requests on their own now, with a human just reviewing the diff before merge. Software is quietly becoming something you describe instead of type line by line. Does that change what you''d tell a kid to study?',
    'Quantum computers aren''t breaking real-world encryption yet, but governments are already switching to "post-quantum" standards -- because data stolen today could just get decrypted later once they can. Store now, decrypt later is a strange kind of time bomb.',
    'A surgical robot performed a fully autonomous keyhole procedure on a test subject with no human hand on the controls, just supervision. We''re not far from an AI doing the cutting while the surgeon watches the margins. Comforting, or unsettling?',
    'A startup is 3D-printing entire rocket engines as single pieces of metal, turning what used to be thousands of welded parts into one print job measured in days. Manufacturing is turning out to be the real bottleneck getting unstuck, not the physics.',
    'Humanoid robots folding laundry and sorting packages in real warehouses, not just stage demos, feels like the quiet part of the robotics story. The first humanoid robot most people meet in person might be a coworker, not a toy.',
    'A lab-grown diamond semiconductor reportedly beat silicon on heat tolerance by a wide margin, which could let chips run hotter and faster without melting down. Half of "revolutionary" tech starts in materials science nobody outside the lab ever hears about.'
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
    raise notice 'No non-admin member to author these as -- skipping the tech-feed seed.';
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

  raise notice 'Seeded % tech/invention posts.', v_made;
end $$;
