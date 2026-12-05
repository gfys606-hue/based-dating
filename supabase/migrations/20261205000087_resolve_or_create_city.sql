-- Testing: let a signup/profile resolve its own city from a GPS fix, instead of only picking
-- from the admin-curated list.
--  1) Snap to the nearest existing city if it's within 200 km (same radius set_city already
--     uses to confirm you're really near the city you're claiming -- 20261111000067).
--  2) Otherwise create a brand-new city right where they are, active immediately (no waitlist
--     gate) -- for testing only; revisit before this is a real growth lever.
-- The device supplies the place name (reverse-geocoded client-side), since Postgres has no way
-- to turn coordinates into a name on its own.

create or replace function public.resolve_or_create_city(
  p_lat double precision, p_lng double precision, p_name text default null, p_region text default null
) returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_nearest cities;
  v_slug    text;
  v_city    cities;
begin
  if p_lat is null or p_lng is null then
    raise exception 'Need a location to find or create a city.';
  end if;

  select c.* into v_nearest
  from cities c
  where c.lat is not null and c.lng is not null
  order by haversine_km(p_lat, p_lng, c.lat, c.lng) asc
  limit 1;

  if v_nearest.slug is not null and haversine_km(p_lat, p_lng, v_nearest.lat, v_nearest.lng) <= 200 then
    if not v_nearest.active then
      update cities set active = true where slug = v_nearest.slug;
    end if;
    return jsonb_build_object('slug', v_nearest.slug, 'name', v_nearest.name, 'region', v_nearest.region, 'created', false);
  end if;

  if coalesce(trim(p_name), '') = '' then
    raise exception 'Couldn''t tell what city you''re in -- try picking one from the list instead.';
  end if;
  v_slug := trim(both '-' from regexp_replace(lower(trim(p_name)), '[^a-z0-9]+', '-', 'g'));
  if coalesce(v_slug, '') = '' then
    raise exception 'Couldn''t tell what city you''re in -- try picking one from the list instead.';
  end if;

  insert into cities (slug, name, region, lat, lng, active, sort)
  values (v_slug, trim(p_name), nullif(trim(p_region), ''), p_lat, p_lng, true, 500)
  on conflict (slug) do update
    set active = true,
        lat = coalesce(cities.lat, excluded.lat),
        lng = coalesce(cities.lng, excluded.lng)
  returning * into v_city;

  return jsonb_build_object('slug', v_city.slug, 'name', v_city.name, 'region', v_city.region, 'created', true);
end $$;

revoke all on function public.resolve_or_create_city(double precision, double precision, text, text) from public, anon;
grant execute on function public.resolve_or_create_city(double precision, double precision, text, text) to authenticated;
