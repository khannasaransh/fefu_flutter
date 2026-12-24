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

-- Who may use which table at all. New projects give no access by themselves and
-- older ones give too much, so start from none.
revoke all on public.records, public.air_hours, public.air_cells
  from anon, authenticated, service_role;
grant select, insert on public.records to authenticated;
grant select, insert, update on public.air_hours, public.air_cells to service_role;
