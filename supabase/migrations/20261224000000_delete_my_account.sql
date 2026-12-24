-- Deletes the account of whoever asks, with everything that belongs to it: each
-- table that names a user is emptied by its own "on delete cascade" (ADR-0042).
-- All of it goes, or nothing. It takes no user id, so it can never be anyone
-- else's. It runs with the rights of its owner, because users have none on
-- auth.users and cannot delete records (ADR-0010).
create function public.delete_my_account() returns void
  language sql security definer set search_path = '' as $$
  delete from auth.users where id = (select auth.uid());
$$;
revoke all on function public.delete_my_account from public, anon, service_role;
grant execute on function public.delete_my_account to authenticated;
