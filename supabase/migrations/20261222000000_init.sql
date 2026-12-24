-- User records. Append-only: there are no update or delete policies (ADR-0010).
create table public.records (
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  id text not null,
  kind text not null,
  at bigint not null,
  day integer not null,
  payload jsonb not null,
  primary key (user_id, id)
);
alter table public.records enable row level security;
create policy "read own records" on public.records
  for select to authenticated using (user_id = (select auth.uid()));
create policy "add own records" on public.records
  for insert to authenticated with check (user_id = (select auth.uid()));

-- Shared air-quality cache. Row level security with no policies means only the
-- server function, using the service role, can reach it.
create table public.air_hours (
  cell text not null,
  hour integer not null,
  pm25 real not null,
  primary key (cell, hour)
);
create table public.air_cells (
  cell text primary key,
  fetched_at timestamptz not null,
  from_day integer not null,
  to_day integer not null
);
alter table public.air_hours enable row level security;
alter table public.air_cells enable row level security;

-- Calls to the air-quality provider so far today, per user. Its free plan allows
-- 10,000 a day for the whole app (ADR-0041).
create table public.air_calls (
  day date not null,
  user_id uuid not null references auth.users on delete cascade,
  calls integer not null,
  primary key (day, user_id)
);
alter table public.air_calls enable row level security;

-- Counts calls before they are made. False, and nothing counted, when they would
-- go over the limit of one user or of everyone together.
create function public.spend_air_calls(spender uuid, amount integer)
  returns boolean language plpgsql set search_path = '' as $$
declare
  today date := (now() at time zone 'utc')::date;
  mine integer;
  everyone integer;
begin
  -- One at a time, or many at the same moment would all see the same sum.
  perform pg_advisory_xact_lock(hashtext('spend_air_calls'));
  delete from public.air_calls where day < today;
  select coalesce(sum(calls) filter (where user_id = spender), 0), coalesce(sum(calls), 0)
    into mine, everyone from public.air_calls where day = today;
  if mine + amount > 200 or everyone + amount > 9000 then
    return false;
  end if;
  insert into public.air_calls values (today, spender, amount)
    on conflict (day, user_id) do update set calls = air_calls.calls + excluded.calls;
  return true;
end $$;

-- Who may use which table at all. New projects give no access by themselves and
-- older ones give too much, so start from none.
revoke all on public.records, public.air_hours, public.air_cells, public.air_calls
  from anon, authenticated, service_role;
revoke all on function public.spend_air_calls from public, anon, authenticated;
grant select, insert on public.records to authenticated;
grant select, insert, update on public.air_hours, public.air_cells to service_role;
grant select, insert, update, delete on public.air_calls to service_role;
grant execute on function public.spend_air_calls to service_role;
