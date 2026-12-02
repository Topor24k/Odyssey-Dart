-- Odyssey: map data saved to your account, so it follows you to a new phone
-- and survives a reinstall. Run after the earlier migrations, in the
-- Supabase SQL editor. Safe to run again.
--
--   map_pins               saved places, trip and wishlist pins   only you
--   map_photos             photos you pin on the map              you and your friends
--   map_visited_countries  the countries you've been to           only you
--   map_trails             your recorded journey trail            only you
--
-- Photo files live in the "media" bucket in your own folder, like story
-- photos, with their hidden details removed. With the privacy blur on (the
-- default) the app saves only a location rounded to about 1 km.

-- Limits, so one account can't fill the database ─────────────────────────

create or replace function public.check_map_limits()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_table_name = 'map_pins' and (
    select count(*) from public.map_pins where owner_id = new.owner_id
  ) >= 1000 then
    raise exception 'You can save up to 1,000 map pins.' using errcode = '23514';
  end if;
  if tg_table_name = 'map_photos' and (
    select count(*) from public.map_photos where owner_id = new.owner_id
  ) >= 2000 then
    raise exception 'You can pin up to 2,000 map photos.' using errcode = '23514';
  end if;
  return new;
end;
$$;

-- Saved pins ─────────────────────────────────────────────────────────────

create table if not exists public.map_pins (
  owner_id uuid not null default auth.uid()
    references public.profiles (id) on delete cascade,
  id text not null check (char_length(id) between 1 and 64),
  name text not null check (char_length(btrim(name)) between 1 and 100),
  lat double precision not null check (lat between -11 and 29),
  lng double precision not null check (lng between 92 and 141),
  country text not null default '' check (char_length(country) <= 64),
  place_id text check (char_length(place_id) <= 200),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (owner_id, id)
);

alter table public.map_pins enable row level security;

drop policy if exists "map pins: only yours" on public.map_pins;
create policy "map pins: only yours"
  on public.map_pins for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

drop trigger if exists map_pins_touch on public.map_pins;
create trigger map_pins_touch before update on public.map_pins
  for each row execute function public.touch_updated_at();

drop trigger if exists map_pins_limit on public.map_pins;
create trigger map_pins_limit before insert on public.map_pins
  for each row execute function public.check_map_limits();

-- Map photos ─────────────────────────────────────────────────────────────

create table if not exists public.map_photos (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid()
    references public.profiles (id) on delete cascade,
  -- Only a file in the owner's own folder of the media bucket.
  photo_url text not null check (
    char_length(photo_url) <= 500
    and photo_url like
      'https://%/storage/v1/object/public/media/' || owner_id::text || '/%'
  ),
  lat double precision not null check (lat between -11 and 29),
  lng double precision not null check (lng between 92 and 141),
  country text not null check (country in (
    'BN', 'KH', 'ID', 'LA', 'MY', 'MM', 'PH', 'SG', 'TH', 'TL', 'VN'
  )),
  taken_at timestamptz not null,
  created_at timestamptz not null default now()
);

create index if not exists map_photos_owner
  on public.map_photos (owner_id, taken_at desc);

alter table public.map_photos enable row level security;

-- Yours, or a friend's, unless either of you blocked the other.
drop policy if exists "map photos: yours or your friends'" on public.map_photos;
create policy "map photos: yours or your friends'"
  on public.map_photos for select to authenticated
  using (
    owner_id = (select auth.uid())
    or (
      not public.blocked_between(owner_id)
      and public.all_friends(owner_id, array[(select auth.uid())])
    )
  );

drop policy if exists "map photos: you add yours" on public.map_photos;
create policy "map photos: you add yours"
  on public.map_photos for insert to authenticated
  with check (owner_id = (select auth.uid()));

drop policy if exists "map photos: you delete yours" on public.map_photos;
create policy "map photos: you delete yours"
  on public.map_photos for delete to authenticated
  using (owner_id = (select auth.uid()));

drop trigger if exists map_photos_limit on public.map_photos;
create trigger map_photos_limit before insert on public.map_photos
  for each row execute function public.check_map_limits();

-- Visited countries ──────────────────────────────────────────────────────

create table if not exists public.map_visited_countries (
  owner_id uuid not null default auth.uid()
    references public.profiles (id) on delete cascade,
  country text not null check (country in (
    'BN', 'KH', 'ID', 'LA', 'MY', 'MM', 'PH', 'SG', 'TH', 'TL', 'VN'
  )),
  created_at timestamptz not null default now(),
  primary key (owner_id, country)
);

alter table public.map_visited_countries enable row level security;

drop policy if exists "visited countries: only yours"
  on public.map_visited_countries;
create policy "visited countries: only yours"
  on public.map_visited_countries for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

-- Journey trail ──────────────────────────────────────────────────────────

-- One trail each: starting a new one replaces it. Points are [lat, lng]
-- pairs; photos map a map photo's id to its nearest point.
create table if not exists public.map_trails (
  owner_id uuid primary key default auth.uid()
    references public.profiles (id) on delete cascade,
  points jsonb not null default '[]'::jsonb check (
    jsonb_typeof(points) = 'array' and jsonb_array_length(points) <= 20000
  ),
  photos jsonb not null default '{}'::jsonb
    check (jsonb_typeof(photos) = 'object'),
  saved_at timestamptz not null,
  updated_at timestamptz not null default now(),
  check (pg_column_size(points) < 1048576 and pg_column_size(photos) < 65536)
);

alter table public.map_trails enable row level security;

drop policy if exists "map trails: only yours" on public.map_trails;
create policy "map trails: only yours"
  on public.map_trails for all to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

drop trigger if exists map_trails_touch on public.map_trails;
create trigger map_trails_touch before update on public.map_trails
  for each row execute function public.touch_updated_at();
