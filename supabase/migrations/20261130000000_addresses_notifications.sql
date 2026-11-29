-- Odyssey: private addresses and notifications. Run after the first two
-- migrations, in the Supabase SQL editor. Safe to run again.

-- Addresses ──────────────────────────────────────────────────────────────

-- Your full address. Only you can read or change it; your profile shows
-- just the city and province (profiles.location).
create table if not exists public.addresses (
  user_id uuid primary key default auth.uid() references public.profiles (id) on delete cascade,
  country text not null default 'Philippines' check (char_length(country) <= 80),
  region text not null default '' check (char_length(region) <= 120),
  province text not null default '' check (char_length(province) <= 120),
  city text not null default '' check (char_length(city) <= 120),
  barangay text not null default '' check (char_length(barangay) <= 120),
  street text not null default '' check (char_length(street) <= 200),
  updated_at timestamptz not null default now()
);

alter table public.addresses enable row level security;

drop policy if exists "addresses: only yours" on public.addresses;
create policy "addresses: only yours"
  on public.addresses for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop trigger if exists addresses_touch on public.addresses;
create trigger addresses_touch before update on public.addresses
  for each row execute function public.touch_updated_at();

-- City and province can be longer than the old limit allowed.
alter table public.profiles drop constraint if exists profiles_location_check;
alter table public.profiles add constraint profiles_location_check
  check (char_length(location) <= 200);

-- Notifications ──────────────────────────────────────────────────────────

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  actor_id uuid not null references public.profiles (id) on delete cascade,
  kind text not null check (kind in (
    'reaction', 'comment', 'reply', 'comment_reaction', 'friend_request',
    'friend_accepted', 'co_writer', 'companion', 'schedule_invite', 'plan_copied'
  )),
  post_id uuid,
  comment_id uuid,
  detail text not null default '',
  read boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists notifications_recent
  on public.notifications (user_id, created_at desc);

alter table public.notifications enable row level security;

drop policy if exists "notifications: yours to read" on public.notifications;
create policy "notifications: yours to read"
  on public.notifications for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "notifications: yours to mark read" on public.notifications;
create policy "notifications: yours to mark read"
  on public.notifications for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

drop policy if exists "notifications: yours to clear" on public.notifications;
create policy "notifications: yours to clear"
  on public.notifications for delete to authenticated
  using (user_id = (select auth.uid()));
-- No insert policy: only the triggers below create notifications.

-- One helper does the inserting; it never notifies you about yourself.
create or replace function public.notify(
  recipient uuid,
  actor uuid,
  what text,
  post uuid default null,
  comment uuid default null,
  about text default ''
) returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if recipient is null or actor is null or recipient = actor then
    return;
  end if;
  insert into public.notifications (user_id, actor_id, kind, post_id, comment_id, detail)
  values (recipient, actor, what, post, comment, left(coalesce(about, ''), 140));
end;
$$;

revoke all on function public.notify(uuid, uuid, text, uuid, uuid, text) from public, anon, authenticated;

-- Reactions on your posts.
create or replace function public.on_reaction()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform public.notify(public.post_author(new.post_id), new.user_id, 'reaction', new.post_id, null, new.reaction);
    return new;
  end if;
  -- Taking a reaction back takes its notification with it.
  delete from public.notifications
  where kind = 'reaction' and actor_id = old.user_id and post_id = old.post_id;
  return old;
end;
$$;

drop trigger if exists reactions_notify on public.reactions;
create trigger reactions_notify after insert or delete on public.reactions
  for each row execute function public.on_reaction();

-- Comments on your posts, and replies to your comments.
create or replace function public.on_comment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  owner uuid := public.post_author(new.post_id);
  parent_author uuid;
begin
  if new.parent_id is not null then
    select author_id into parent_author from public.comments where id = new.parent_id;
    perform public.notify(parent_author, new.author_id, 'reply', new.post_id, new.id, new.text);
  end if;
  if owner is distinct from parent_author then
    perform public.notify(owner, new.author_id, 'comment', new.post_id, new.id, new.text);
  end if;
  return new;
end;
$$;

drop trigger if exists comments_notify on public.comments;
create trigger comments_notify after insert on public.comments
  for each row execute function public.on_comment();

-- Reactions on your comments.
create or replace function public.on_comment_reaction()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  c record;
begin
  if tg_op = 'INSERT' then
    select author_id, post_id into c from public.comments where id = new.comment_id;
    perform public.notify(c.author_id, new.user_id, 'comment_reaction', c.post_id, new.comment_id, new.reaction);
    return new;
  end if;
  delete from public.notifications
  where kind = 'comment_reaction' and actor_id = old.user_id and comment_id = old.comment_id;
  return old;
end;
$$;

drop trigger if exists comment_reactions_notify on public.comment_reactions;
create trigger comment_reactions_notify after insert or delete on public.comment_reactions
  for each row execute function public.on_comment_reaction();

-- Friend requests and accepted requests.
create or replace function public.on_friendship()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform public.notify(new.addressee_id, new.requester_id, 'friend_request');
    return new;
  elsif tg_op = 'UPDATE' then
    if new.status = 'accepted' and old.status <> 'accepted' then
      perform public.notify(new.requester_id, new.addressee_id, 'friend_accepted');
      delete from public.notifications
      where kind = 'friend_request' and user_id = new.addressee_id and actor_id = new.requester_id;
    end if;
    return new;
  end if;
  -- A withdrawn or declined request disappears from their list.
  delete from public.notifications
  where kind = 'friend_request' and user_id = old.addressee_id and actor_id = old.requester_id;
  return old;
end;
$$;

drop trigger if exists friendships_notify on public.friendships;
create trigger friendships_notify after insert or update or delete on public.friendships
  for each row execute function public.on_friendship();

-- Being added to a story, a trip, or a schedule item; your plan copied.
create or replace function public.on_tagged()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  added uuid[];
  owner uuid;
  person uuid;
  what text;
  title text;
  source_author uuid;
begin
  if tg_table_name = 'stories' then
    owner := new.author_id; what := 'co_writer'; title := new.title;
    added := array(select unnest(new.collaborator_ids)
      except select unnest(case when tg_op = 'UPDATE' then old.collaborator_ids else '{}'::uuid[] end));
  elsif tg_table_name = 'plans' then
    owner := new.author_id; what := 'companion'; title := new.title;
    added := array(select unnest(new.companion_ids)
      except select unnest(case when tg_op = 'UPDATE' then old.companion_ids else '{}'::uuid[] end));
    if tg_op = 'INSERT' and new.copied_from is not null then
      select author_id into source_author from public.plans where id = new.copied_from;
      perform public.notify(source_author, owner, 'plan_copied', new.copied_from, null, new.title);
    end if;
  else
    owner := new.owner_id; what := 'schedule_invite'; title := new.title;
    added := array(select unnest(new.people_ids)
      except select unnest(case when tg_op = 'UPDATE' then old.people_ids else '{}'::uuid[] end));
  end if;
  foreach person in array added loop
    perform public.notify(person, owner, what,
      case when tg_table_name = 'schedule_items' then null else new.id end, null, title);
  end loop;
  return new;
end;
$$;

drop trigger if exists stories_notify on public.stories;
create trigger stories_notify after insert or update on public.stories
  for each row execute function public.on_tagged();

drop trigger if exists plans_notify on public.plans;
create trigger plans_notify after insert or update on public.plans
  for each row execute function public.on_tagged();

drop trigger if exists schedule_notify on public.schedule_items;
create trigger schedule_notify after insert or update on public.schedule_items
  for each row execute function public.on_tagged();

-- Live updates: new notifications reach the app while it's open.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'notifications'
  ) then
    alter publication supabase_realtime add table public.notifications;
  end if;
end;
$$;
