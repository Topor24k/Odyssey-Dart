-- Odyssey: the whole backend in one migration.
--
-- Run it once in the Supabase SQL editor (or `supabase db push`). It's safe
-- to run again: everything is created only if missing.
--
-- Security model: every table has row-level security on. People can read
-- what's public (profiles, published stories, posted plans, reactions,
-- comments) once signed in, and can only create, change or delete their own
-- things. The app only ever uses the publishable key; the secret key must
-- never ship in the app.

-- Helpers ────────────────────────────────────────────────────────────────

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- Profiles ───────────────────────────────────────────────────────────────

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  name text not null default '' check (char_length(name) <= 80),
  location text not null default '' check (char_length(location) <= 120),
  bio text not null default '' check (char_length(bio) <= 300),
  style text not null default 'Wayfarer' check (char_length(style) <= 40),
  avatar_url text,
  cover_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

drop policy if exists "profiles: signed-in people can read" on public.profiles;
create policy "profiles: signed-in people can read"
  on public.profiles for select to authenticated using (true);

drop policy if exists "profiles: you can edit yours" on public.profiles;
create policy "profiles: you can edit yours"
  on public.profiles for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

drop trigger if exists profiles_touch on public.profiles;
create trigger profiles_touch before update on public.profiles
  for each row execute function public.touch_updated_at();

-- Every new account gets a profile, named from sign up.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, name)
  values (
    new.id,
    left(coalesce(
      nullif(trim(new.raw_user_meta_data ->> 'name'), ''),
      split_part(new.email, '@', 1)
    ), 80)
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Friendships ────────────────────────────────────────────────────────────

create table if not exists public.friendships (
  requester_id uuid not null references public.profiles (id) on delete cascade,
  addressee_id uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  primary key (requester_id, addressee_id),
  check (requester_id <> addressee_id)
);

create index if not exists friendships_addressee on public.friendships (addressee_id);

alter table public.friendships enable row level security;

drop policy if exists "friendships: both sides can see" on public.friendships;
create policy "friendships: both sides can see"
  on public.friendships for select to authenticated
  using ((select auth.uid()) in (requester_id, addressee_id));

drop policy if exists "friendships: you can ask" on public.friendships;
create policy "friendships: you can ask"
  on public.friendships for insert to authenticated
  with check (requester_id = (select auth.uid()) and status = 'pending');

drop policy if exists "friendships: the one asked can accept" on public.friendships;
create policy "friendships: the one asked can accept"
  on public.friendships for update to authenticated
  using (addressee_id = (select auth.uid()))
  with check (addressee_id = (select auth.uid()) and status = 'accepted');

drop policy if exists "friendships: either side can end" on public.friendships;
create policy "friendships: either side can end"
  on public.friendships for delete to authenticated
  using ((select auth.uid()) in (requester_id, addressee_id));

-- Stories ────────────────────────────────────────────────────────────────

-- Photos are stored as text: "asset:<name>" for a cover that ships with the
-- app, or the public URL of an upload in the media bucket.
create table if not exists public.stories (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  collaborator_ids uuid[] not null default '{}',
  title text not null default '' check (char_length(title) <= 200),
  subtitle text not null default '' check (char_length(subtitle) <= 300),
  cover text not null,
  blocks jsonb not null default '[]'::jsonb,
  place text not null default '',
  lat double precision not null,
  lng double precision not null,
  published boolean not null default false,
  posted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists stories_feed on public.stories (published, posted_at desc);
create index if not exists stories_author on public.stories (author_id);

alter table public.stories enable row level security;

drop policy if exists "stories: published, or yours" on public.stories;
create policy "stories: published, or yours"
  on public.stories for select to authenticated
  using (
    published
    or author_id = (select auth.uid())
    or (select auth.uid()) = any (collaborator_ids)
  );

drop policy if exists "stories: you write as yourself" on public.stories;
create policy "stories: you write as yourself"
  on public.stories for insert to authenticated
  with check (author_id = (select auth.uid()));

drop policy if exists "stories: writers can edit" on public.stories;
create policy "stories: writers can edit"
  on public.stories for update to authenticated
  using (author_id = (select auth.uid()) or (select auth.uid()) = any (collaborator_ids))
  with check (author_id = (select auth.uid()) or (select auth.uid()) = any (collaborator_ids));

drop policy if exists "stories: the author can delete" on public.stories;
create policy "stories: the author can delete"
  on public.stories for delete to authenticated
  using (author_id = (select auth.uid()));

-- Who wrote it, and when it was started, never change.
create or replace function public.keep_story_origin()
returns trigger
language plpgsql
as $$
begin
  new.author_id := old.author_id;
  new.created_at := old.created_at;
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists stories_origin on public.stories;
create trigger stories_origin before update on public.stories
  for each row execute function public.keep_story_origin();

-- Plans ──────────────────────────────────────────────────────────────────

-- Days are a JSON list: [{id, note, photos: [photo], stops: [{id, name,
-- minutes, lat, lng}]}]. A plan changes as one piece, so it's stored as one.
create table if not exists public.plans (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  companion_ids uuid[] not null default '{}',
  title text not null check (char_length(title) <= 200),
  summary text not null default '' check (char_length(summary) <= 500),
  cover text not null,
  start_date date not null,
  days jsonb not null default '[]'::jsonb,
  posted boolean not null default false,
  posted_at timestamptz,
  copied_from uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists plans_feed on public.plans (posted, posted_at desc);
create index if not exists plans_author on public.plans (author_id);

alter table public.plans enable row level security;

drop policy if exists "plans: posted, yours, or you're coming" on public.plans;
create policy "plans: posted, yours, or you're coming"
  on public.plans for select to authenticated
  using (
    posted
    or author_id = (select auth.uid())
    or (select auth.uid()) = any (companion_ids)
  );

drop policy if exists "plans: you plan as yourself" on public.plans;
create policy "plans: you plan as yourself"
  on public.plans for insert to authenticated
  with check (author_id = (select auth.uid()));

-- Editable until posted; posting is the last change.
drop policy if exists "plans: the author edits until posted" on public.plans;
create policy "plans: the author edits until posted"
  on public.plans for update to authenticated
  using (author_id = (select auth.uid()) and not posted)
  with check (author_id = (select auth.uid()));

drop policy if exists "plans: the author can delete" on public.plans;
create policy "plans: the author can delete"
  on public.plans for delete to authenticated
  using (author_id = (select auth.uid()));

drop trigger if exists plans_origin on public.plans;
create trigger plans_origin before update on public.plans
  for each row execute function public.keep_story_origin();

-- Schedule ───────────────────────────────────────────────────────────────

create table if not exists public.schedule_items (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  title text not null check (char_length(title) <= 200),
  place text not null default '',
  starts_at timestamptz not null,
  length_minutes integer not null default 60 check (length_minutes > 0),
  people_ids uuid[] not null default '{}',
  note text,
  created_at timestamptz not null default now()
);

create index if not exists schedule_owner on public.schedule_items (owner_id, starts_at);

alter table public.schedule_items enable row level security;

drop policy if exists "schedule: yours, or you're invited" on public.schedule_items;
create policy "schedule: yours, or you're invited"
  on public.schedule_items for select to authenticated
  using (owner_id = (select auth.uid()) or (select auth.uid()) = any (people_ids));

drop policy if exists "schedule: you add yours" on public.schedule_items;
create policy "schedule: you add yours"
  on public.schedule_items for insert to authenticated
  with check (owner_id = (select auth.uid()));

drop policy if exists "schedule: you change yours" on public.schedule_items;
create policy "schedule: you change yours"
  on public.schedule_items for update to authenticated
  using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));

drop policy if exists "schedule: you remove yours" on public.schedule_items;
create policy "schedule: you remove yours"
  on public.schedule_items for delete to authenticated
  using (owner_id = (select auth.uid()));

-- Reactions, comments, saves ─────────────────────────────────────────────

-- post_id is a story's or a plan's id.
create table if not exists public.reactions (
  post_id uuid not null,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  reaction text not null check (reaction in ('love', 'inspired', 'wantToGo', 'wow')),
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

alter table public.reactions enable row level security;

drop policy if exists "reactions: signed-in people can read" on public.reactions;
create policy "reactions: signed-in people can read"
  on public.reactions for select to authenticated using (true);

drop policy if exists "reactions: you react as yourself" on public.reactions;
create policy "reactions: you react as yourself"
  on public.reactions for insert to authenticated
  with check (user_id = (select auth.uid()));

drop policy if exists "reactions: you change yours" on public.reactions;
create policy "reactions: you change yours"
  on public.reactions for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

drop policy if exists "reactions: you take yours back" on public.reactions;
create policy "reactions: you take yours back"
  on public.reactions for delete to authenticated
  using (user_id = (select auth.uid()));

create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null,
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  parent_id uuid references public.comments (id) on delete cascade,
  text text not null check (char_length(text) between 1 and 2000),
  created_at timestamptz not null default now()
);

create index if not exists comments_post on public.comments (post_id, created_at);

alter table public.comments enable row level security;

drop policy if exists "comments: signed-in people can read" on public.comments;
create policy "comments: signed-in people can read"
  on public.comments for select to authenticated using (true);

drop policy if exists "comments: you comment as yourself" on public.comments;
create policy "comments: you comment as yourself"
  on public.comments for insert to authenticated
  with check (author_id = (select auth.uid()));

drop policy if exists "comments: you delete yours" on public.comments;
create policy "comments: you delete yours"
  on public.comments for delete to authenticated
  using (author_id = (select auth.uid()));

create table if not exists public.comment_reactions (
  comment_id uuid not null references public.comments (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  reaction text not null check (reaction in ('love', 'inspired', 'wantToGo', 'wow')),
  created_at timestamptz not null default now(),
  primary key (comment_id, user_id)
);

alter table public.comment_reactions enable row level security;

drop policy if exists "comment reactions: signed-in people can read" on public.comment_reactions;
create policy "comment reactions: signed-in people can read"
  on public.comment_reactions for select to authenticated using (true);

drop policy if exists "comment reactions: you react as yourself" on public.comment_reactions;
create policy "comment reactions: you react as yourself"
  on public.comment_reactions for insert to authenticated
  with check (user_id = (select auth.uid()));

drop policy if exists "comment reactions: you change yours" on public.comment_reactions;
create policy "comment reactions: you change yours"
  on public.comment_reactions for update to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

drop policy if exists "comment reactions: you take yours back" on public.comment_reactions;
create policy "comment reactions: you take yours back"
  on public.comment_reactions for delete to authenticated
  using (user_id = (select auth.uid()));

create table if not exists public.saves (
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  post_id uuid not null,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);

alter table public.saves enable row level security;

drop policy if exists "saves: only yours" on public.saves;
create policy "saves: only yours"
  on public.saves for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- A deleted story or plan takes its reactions, comments and saves with it.
create or replace function public.forget_post()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.reactions where post_id = old.id;
  delete from public.comments where post_id = old.id;
  delete from public.saves where post_id = old.id;
  return old;
end;
$$;

drop trigger if exists stories_forget on public.stories;
create trigger stories_forget after delete on public.stories
  for each row execute function public.forget_post();

drop trigger if exists plans_forget on public.plans;
create trigger plans_forget after delete on public.plans
  for each row execute function public.forget_post();

-- Photos ─────────────────────────────────────────────────────────────────

-- One public bucket. Each person uploads only into the folder named after
-- their user id; anyone with a link can view (the links are unguessable).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'media', 'media', true, 10485760,
  array['image/jpeg', 'image/png', 'image/webp', 'image/heic']
)
on conflict (id) do nothing;

drop policy if exists "media: upload into your folder" on storage.objects;
create policy "media: upload into your folder"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "media: replace in your folder" on storage.objects;
create policy "media: replace in your folder"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "media: delete from your folder" on storage.objects;
create policy "media: delete from your folder"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
