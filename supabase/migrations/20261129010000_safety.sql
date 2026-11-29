-- Odyssey: safety rules. Run after 20261129000000_odyssey.sql, in the
-- Supabase SQL editor. Safe to run again.
--
-- Adds:
--   • blocking — a blocked person can't comment on, react to, or send a
--     friend request to the person who blocked them;
--   • reports — anyone can report a post, comment or person; you review
--     them in Table Editor → reports (the app can't read them);
--   • tagging only friends — co-writers, travel companions and schedule
--     guests must be accepted friends, so no one can push things onto a
--     stranger's account;
--   • comments and reactions only on posts the person can actually see;
--   • size limits on story and plan bodies;
--   • deleting your own account, with everything in it.

-- Blocks ─────────────────────────────────────────────────────────────────

create table if not exists public.blocks (
  blocker_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

alter table public.blocks enable row level security;

drop policy if exists "blocks: only yours" on public.blocks;
create policy "blocks: only yours"
  on public.blocks for all to authenticated
  using (blocker_id = (select auth.uid()))
  with check (blocker_id = (select auth.uid()));

-- Helpers (they read past row security, so they only answer yes/no) ────

create or replace function public.post_author(post uuid)
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select author_id from public.stories where id = post
  union all
  select author_id from public.plans where id = post
  limit 1;
$$;

-- Can the signed-in person see this story or plan?
create or replace function public.can_see_post(post uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.stories s
    where s.id = post
      and (s.published or s.author_id = auth.uid() or auth.uid() = any (s.collaborator_ids))
  ) or exists (
    select 1 from public.plans p
    where p.id = post
      and (p.posted or p.author_id = auth.uid() or auth.uid() = any (p.companion_ids))
  );
$$;

-- Has [owner] blocked the signed-in person (or been blocked by them)?
create or replace function public.blocked_between(owner uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.blocks b
    where (b.blocker_id = owner and b.blocked_id = auth.uid())
       or (b.blocker_id = auth.uid() and b.blocked_id = owner)
  );
$$;

-- Are all of [ids] accepted friends of [owner]?
create or replace function public.all_friends(owner uuid, ids uuid[])
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(bool_and(exists (
    select 1 from public.friendships f
    where f.status = 'accepted'
      and ((f.requester_id = owner and f.addressee_id = x)
        or (f.addressee_id = owner and f.requester_id = x))
  )), true)
  from unnest(ids) as x;
$$;

-- Reports ────────────────────────────────────────────────────────────────

create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  target_type text not null check (target_type in ('story', 'plan', 'comment', 'person')),
  target_id uuid not null,
  reason text not null check (char_length(reason) between 1 and 1000),
  created_at timestamptz not null default now()
);

create index if not exists reports_target on public.reports (target_type, target_id);

alter table public.reports enable row level security;

drop policy if exists "reports: anyone signed in can report" on public.reports;
create policy "reports: anyone signed in can report"
  on public.reports for insert to authenticated
  with check (reporter_id = (select auth.uid()));
-- No select policy on purpose: reports are read in the dashboard only.

-- Tighter rules on comments, reactions and friend requests ──────────────

drop policy if exists "comments: you comment as yourself" on public.comments;
create policy "comments: you comment as yourself"
  on public.comments for insert to authenticated
  with check (
    author_id = (select auth.uid())
    and public.can_see_post(post_id)
    and not public.blocked_between(public.post_author(post_id))
  );

-- A reply must belong to the same post as the comment it answers.
create or replace function public.check_reply()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.parent_id is not null and not exists (
    select 1 from public.comments c
    where c.id = new.parent_id and c.post_id = new.post_id
  ) then
    raise exception 'A reply has to be on the same post.' using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists comments_reply on public.comments;
create trigger comments_reply before insert on public.comments
  for each row execute function public.check_reply();

drop policy if exists "reactions: you react as yourself" on public.reactions;
create policy "reactions: you react as yourself"
  on public.reactions for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and public.can_see_post(post_id)
    and not public.blocked_between(public.post_author(post_id))
  );

drop policy if exists "comment reactions: you react as yourself" on public.comment_reactions;
create policy "comment reactions: you react as yourself"
  on public.comment_reactions for insert to authenticated
  with check (
    user_id = (select auth.uid())
    and exists (
      select 1 from public.comments c
      where c.id = comment_id
        and public.can_see_post(c.post_id)
        and not public.blocked_between(c.author_id)
    )
  );

drop policy if exists "friendships: you can ask" on public.friendships;
create policy "friendships: you can ask"
  on public.friendships for insert to authenticated
  with check (
    requester_id = (select auth.uid())
    and status = 'pending'
    and not public.blocked_between(addressee_id)
  );

-- Only friends can be tagged ─────────────────────────────────────────────

create or replace function public.check_tagged_friends()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  owner uuid;
  tagged uuid[];
  before_ids uuid[];
begin
  if tg_table_name = 'stories' then
    owner := new.author_id;
    tagged := new.collaborator_ids;
    select s.collaborator_ids into before_ids from public.stories s where s.id = new.id;
  elsif tg_table_name = 'plans' then
    owner := new.author_id;
    tagged := new.companion_ids;
    select p.companion_ids into before_ids from public.plans p where p.id = new.id;
  else
    owner := new.owner_id;
    tagged := new.people_ids;
    select i.people_ids into before_ids from public.schedule_items i where i.id = new.id;
  end if;
  -- Only people being added now have to be friends; someone tagged before
  -- an unfriending stays.
  tagged := array(
    select unnest(tagged)
    except
    select unnest(coalesce(before_ids, '{}'::uuid[]))
  );
  if not public.all_friends(owner, tagged) then
    raise exception 'Only friends can be added.' using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists stories_tagged on public.stories;
create trigger stories_tagged before insert or update on public.stories
  for each row execute function public.check_tagged_friends();

drop trigger if exists plans_tagged on public.plans;
create trigger plans_tagged before insert or update on public.plans
  for each row execute function public.check_tagged_friends();

drop trigger if exists schedule_tagged on public.schedule_items;
create trigger schedule_tagged before insert or update on public.schedule_items
  for each row execute function public.check_tagged_friends();

-- Size limits (about 256 KB of text per story or plan; photos are links) ─

alter table public.stories drop constraint if exists stories_blocks_size;
alter table public.stories add constraint stories_blocks_size
  check (pg_column_size(blocks) < 262144);

alter table public.plans drop constraint if exists plans_days_size;
alter table public.plans add constraint plans_days_size
  check (pg_column_size(days) < 262144);

-- Photos: you can list your own folder (the app needs this to delete your
-- photos when you delete your account). Viewing stays by link only.
drop policy if exists "media: list your folder" on storage.objects;
create policy "media: list your folder"
  on storage.objects for select to authenticated
  using (
    bucket_id = 'media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

-- Deleting your account ──────────────────────────────────────────────────

-- Deletes the signed-in account. Everything hangs off it and goes too:
-- profile, stories, plans, schedule, comments, reactions, saves, friends,
-- blocks and reports. The app removes your photos from storage first.
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if me is null then
    raise exception 'Not signed in.' using errcode = '42501';
  end if;
  delete from auth.users where id = me;
end;
$$;

revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
