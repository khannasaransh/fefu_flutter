-- A lung bought for someone else (ADR-0054). It has two rows in purchases: the
-- payment of the giver, and what the receiver got for its code. The second one
-- has the store "gift", and the id of the first as its token, so that no gift
-- can be used twice.
alter table public.purchases
  drop constraint purchases_store_check,
  add constraint purchases_store_check check (store in ('google', 'apple', 'gift')),
  drop constraint purchases_item_check,
  add constraint purchases_item_check
    check (item in ('lung_1', 'lung_2', 'lung_3', 'lung_4', 'lung_more', 'lung_gift')),
  -- In the row of the giver, what the receiver types in. In that of the
  -- receiver, what brings their lung back after a new install.
  add column code text unique,
  add constraint purchases_code_check
    check ((code is not null) = (item = 'lung_gift' or store = 'gift'));

-- Uses a gift, all or nothing. False when someone else was faster, it was given
-- back, or this user has paid for a lung or used another gift by now.
create function public.use_gift(gift uuid, receiver uuid, own_code text)
  returns boolean language plpgsql set search_path = '' as $$
begin
  -- One at a time for each user, or two phones could use two gifts.
  perform pg_advisory_xact_lock(hashtextextended(receiver::text, 0));
  perform 1 from public.purchases
    where id = gift and item = 'lung_gift' and not refunded for update;
  if not found or exists (
    select 1 from public.purchases
    where user_id = receiver and item <> 'lung_gift' and not refunded
  ) then
    return false;
  end if;
  insert into public.purchases (store, token, item, buyer, user_id, bought_at, confirmed, code)
    values ('gift', gift::text, 'lung_1', gen_random_uuid(), receiver, now(), true, own_code)
    on conflict (store, token) do nothing;
  return found;
end $$;

revoke all on function public.use_gift from public, anon, authenticated;
grant execute on function public.use_gift to service_role;
