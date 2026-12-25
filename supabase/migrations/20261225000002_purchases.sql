-- What was paid for lungs (ADR-0052). A row stays when its user deletes their
-- account, but then it names nobody: without it, a paid lung could not come
-- back, and one that died could come back for free.
create table public.purchases (
  id uuid primary key default gen_random_uuid(),
  store text not null check (store in ('google', 'apple')),
  -- What the store finds the payment by. Whoever has it could claim it.
  token text not null check (length(token) between 1 and 2000),
  item text not null check (item in ('lung_1', 'lung_2', 'lung_3', 'lung_4', 'lung_more')),
  -- The same for payments from one store account. It says nothing about whose.
  buyer uuid not null,
  user_id uuid references auth.users on delete set null,
  bought_at timestamptz not null,
  refunded boolean not null default false,
  -- What became of its lung: replaced for free, or dead of a crisis for good.
  replaced boolean not null default false,
  spent boolean not null default false,
  -- Goes up when it moves to another account.
  rev integer not null default 1,
  -- Whether the store knows that it arrived.
  confirmed boolean not null,
  checked_at timestamptz not null default now(),
  unique (store, token)
);
create index on public.purchases (user_id);
create index on public.purchases (buyer);
alter table public.purchases enable row level security;

-- Questions to the stores so far today, per user, so that nobody can try out
-- the tokens of others.
create table public.purchase_checks (
  day date not null,
  user_id uuid not null references auth.users on delete cascade,
  checks integer not null,
  primary key (day, user_id)
);
alter table public.purchase_checks enable row level security;

-- Counts questions before they are asked. False when they are too many.
create function public.spend_purchase_checks(spender uuid, amount integer)
  returns boolean language plpgsql set search_path = '' as $$
declare
  today date := (now() at time zone 'utc')::date;
  mine integer;
begin
  delete from public.purchase_checks where day < today;
  insert into public.purchase_checks as c values (today, spender, amount)
    on conflict (day, user_id) do update set checks = c.checks + excluded.checks
    returning checks into mine;
  return mine <= 100;
end $$;

revoke all on public.purchases, public.purchase_checks from anon, authenticated, service_role;
revoke all on function public.spend_purchase_checks from public, anon, authenticated;
grant select, insert, update on public.purchases to service_role;
grant select, insert, update, delete on public.purchase_checks to service_role;
grant execute on function public.spend_purchase_checks to service_role;
