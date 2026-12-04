-- LOKI build 18: no more notification emails. Notifications stay in LOKI and on the iPhone.
-- The only email LOKI sends now is the sign-in link, which Supabase sends itself.
--
-- Safe to run more than once. It keeps every table; it only stops emails from being queued
-- or sent, and clears anything that was waiting.

-- Nobody wants email anymore, whatever an older setting says.
create or replace function public.wants(p_user uuid, p_channel text, p_type text) returns boolean
language sql stable security definer set search_path = '' as $$
  select case
    when p_channel = 'email' then false
    when p_type = 'account' then true
    else coalesce((
      select coalesce((s.notify_prefs -> p_channel ->> 'all')::boolean, public.notify_default(p_channel))
         and coalesce((s.notify_prefs -> p_channel ->> p_type)::boolean, public.notify_default(p_channel))
      from public.profile_settings s where s.id = p_user), public.notify_default(p_channel))
  end
$$;
revoke all on function public.wants(uuid, text, text) from public, anon, authenticated;

-- Stop the every-10-minutes email job, and clear the outbox.
select cron.unschedule('loki-email') where exists (select 1 from cron.job where jobname = 'loki-email');
delete from public.email_outbox;

-- Forget old email choices.
update public.profile_settings set notify_prefs = notify_prefs - 'email' where notify_prefs ? 'email';
