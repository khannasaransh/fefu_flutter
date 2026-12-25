-- Starts the alerts function every hour (ADR-0045). It decides itself where it
-- is morning.
create extension if not exists pg_cron;
create extension if not exists pg_net;

-- A key that only this database and the function know. Nobody has to see it.
select vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'alerts_key');

create function public.is_alerts_key(given text) returns boolean
  language sql security definer set search_path = '' as $$
  select exists (
    select 1 from vault.decrypted_secrets
      where name = 'alerts_key' and decrypted_secret = given
  );
$$;
revoke all on function public.is_alerts_key from public, anon, authenticated;
grant execute on function public.is_alerts_key to service_role;

-- The address is the one in server.json. Another project needs another one here.
select cron.schedule('bad-air alerts', '7 * * * *', $$
  select net.http_post(
    url := 'https://hznrrntqvcprcdaxnafj.supabase.co/functions/v1/alerts',
    headers := jsonb_build_object(
      'content-type', 'application/json',
      'x-alerts-key',
      (select decrypted_secret from vault.decrypted_secrets where name = 'alerts_key')
    ),
    timeout_milliseconds := 150000
  );
$$);
