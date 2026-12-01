-- Apply once to the proxy's Supabase project before deploying the function.
create table if not exists public.map_route_quota (
  user_id uuid primary key references auth.users(id) on delete cascade,
  window_start timestamptz not null,
  count integer not null check (count >= 0)
);
alter table public.map_route_quota enable row level security;
revoke all on public.map_route_quota from anon, authenticated;

create or replace function public.consume_map_route_request() returns boolean
language plpgsql security definer set search_path = '' as $$
declare allowed integer;
begin
  if auth.uid() is null then return false; end if;
  insert into public.map_route_quota(user_id, window_start, count)
  values (auth.uid(), clock_timestamp(), 1)
  on conflict (user_id) do update set
    count = case when public.map_route_quota.window_start < clock_timestamp() - interval '1 minute'
      then 1 else public.map_route_quota.count + 1 end,
    window_start = case when public.map_route_quota.window_start < clock_timestamp() - interval '1 minute'
      then clock_timestamp() else public.map_route_quota.window_start end
  where public.map_route_quota.count < 30
     or public.map_route_quota.window_start < clock_timestamp() - interval '1 minute'
  returning count into allowed;
  return allowed is not null;
end;
$$;
revoke all on function public.consume_map_route_request() from public, anon;
grant execute on function public.consume_map_route_request() to authenticated;
