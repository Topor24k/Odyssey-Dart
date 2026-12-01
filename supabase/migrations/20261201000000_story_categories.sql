-- Odyssey: categories on stories (beach, food, mountains...), up to three
-- each. Run after the earlier migrations, in the Supabase SQL editor. Safe
-- to run again.
--
-- Paragraph alignment needs no change here: it's saved inside each story's
-- existing "blocks" column.

alter table public.stories
  add column if not exists categories text[] not null default '{}';

alter table public.stories drop constraint if exists stories_categories_check;
alter table public.stories add constraint stories_categories_check check (
  cardinality(categories) <= 3
  and categories <@ array[
    'beach', 'island_hopping', 'mountains', 'nature', 'diving', 'food',
    'culture', 'city', 'festival', 'road_trip', 'stay', 'adventure'
  ]::text[]
);

-- For finding stories by category later on.
create index if not exists stories_categories
  on public.stories using gin (categories);
