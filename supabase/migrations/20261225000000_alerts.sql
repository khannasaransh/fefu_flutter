-- Phones that want bad-air alerts (ADR-0045). Where a phone is comes from the
-- user's last record of a place, so that there is no second copy of it here.
create table public.alert_phones (
  -- Its Firebase installation id. Sending to it also takes our key.
  address text primary key check (length(address) between 1 and 200),
  user_id uuid not null references auth.users on delete cascade,
  -- Days with no room for an alert, counted from 1970-01-01.
  full_days integer[] not null check (cardinality(full_days) <= 14),
  told_on integer,
  renewed_on date not null default (now() at time zone 'utc')::date
);
create index on public.alert_phones (user_id);
alter table public.alert_phones enable row level security;

-- Turns alerts on for a phone, or renews them. Gives the last day it was told,
-- so that the phone can count that. The phone may have had another account
-- before, which has no use for it any more.
create function public.keep_alerts(phone text, busy_days integer[]) returns integer
  language plpgsql security definer set search_path = '' as $$
declare
  me uuid := (select auth.uid());
  told integer;
begin
  insert into public.alert_phones as p (address, user_id, full_days)
    values (phone, me, busy_days)
    on conflict (address) do update
      set user_id = me, full_days = busy_days, renewed_on = excluded.renewed_on
    returning p.told_on into told;
  -- Nobody has more, so whoever goes on adding some gains nothing.
  delete from public.alert_phones where address in (
    select address from public.alert_phones where user_id = me and address <> phone
      order by renewed_on desc offset 9
  );
  return told;
end $$;

create function public.stop_alerts(phone text) returns void
  language sql security definer set search_path = '' as $$
  delete from public.alert_phones
    where address = phone and user_id = (select auth.uid());
$$;

-- A coordinate from a record, or null if it is none. Users write their records
-- themselves, and one that cannot be read must not stop everyone's alerts.
create function public.coordinate(value jsonb, most integer) returns double precision
  language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(value) = 'number' then
    case when value::numeric between -most and most then value::double precision end
  end;
$$;

-- For the server function: every phone and where its lung is now. Before that,
-- it forgets phones that nobody has opened the app on for 270 days. By then
-- Firebase has given up their addresses, too. It runs with the rights of its owner,
-- because the server's key may not read records.
create function public.alert_phones_now() returns table (
  address text, user_id uuid, lat double precision, lon double precision,
  place text, full_days integer[], told_on integer
) language sql security definer set search_path = '' as $$
  delete from public.alert_phones
    where renewed_on < (now() at time zone 'utc')::date - 270;
  select p.address, p.user_id, r.lat, r.lon, r.label, p.full_days, p.told_on
    from public.alert_phones p
    cross join lateral (
      select public.coordinate(payload->'lat', 90) as lat,
          public.coordinate(payload->'lon', 180) as lon,
          coalesce(payload->>'label', 'Your area') as label
        from public.records
        where records.user_id = p.user_id and kind = 'place'
        order by at desc limit 1
    ) r
    where r.lat is not null and r.lon is not null;
$$;

-- Notes that a phone is told on this day. False if it already was.
create function public.claim_alert(phone text, day integer) returns boolean
  language sql set search_path = '' as $$
  with claimed as (
    update public.alert_phones set told_on = day
      where address = phone and coalesce(told_on, 0) < day returning 1
  ) select exists (select 1 from claimed);
$$;

revoke all on public.alert_phones from anon, authenticated, service_role;
revoke all on function public.keep_alerts, public.stop_alerts, public.alert_phones_now,
  public.claim_alert, public.coordinate from public, anon, authenticated, service_role;
grant select, update, delete on public.alert_phones to service_role;
grant execute on function public.keep_alerts, public.stop_alerts to authenticated;
grant execute on function public.alert_phones_now, public.claim_alert to service_role;
