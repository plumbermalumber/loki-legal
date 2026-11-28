-- LOKI Alpha 1, milestone 1: profiles, private settings, account deletion.
-- Run once in the Supabase dashboard: SQL Editor > New query > paste > Run.

-- Public profile: anyone can read pen name, role, bio, interests.
create table if not exists public.profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  pen_name    text not null check (char_length(btrim(pen_name)) between 2 and 40),
  role        text not null default 'Interested citizen'
              check (role in ('Attorney','Law student','Law professor','Paralegal','Researcher','Interested citizen')),
  bio         text not null default '' check (char_length(bio) <= 280),
  bio_ai      boolean not null default false,  -- true when AI helped write the bio (shown as a label)
  interests   text[] not null default '{}' check (cardinality(interests) <= 12),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- Private settings: only the owner can read or change these.
create table if not exists public.profile_settings (
  id            uuid primary key references auth.users (id) on delete cascade,
  ai_screening  boolean not null default true,  -- on-device conduct check before posting; user can turn it off
  delete_at     timestamptz                     -- set by schedule_my_deletion(); null means not scheduled
);

alter table public.profiles enable row level security;
alter table public.profile_settings enable row level security;

drop policy if exists "profiles are public" on public.profiles;
create policy "profiles are public" on public.profiles
  for select using (true);
drop policy if exists "insert own profile" on public.profiles;
create policy "insert own profile" on public.profiles
  for insert to authenticated with check ((select auth.uid()) = id);
drop policy if exists "update own profile" on public.profiles;
create policy "update own profile" on public.profiles
  for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

drop policy if exists "read own settings" on public.profile_settings;
create policy "read own settings" on public.profile_settings
  for select to authenticated using ((select auth.uid()) = id);
drop policy if exists "update own settings" on public.profile_settings;
create policy "update own settings" on public.profile_settings
  for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

-- Explicit API access (works whether or not "Grant API access to new tables automatically" is on).
revoke all on public.profiles, public.profile_settings from anon, authenticated;
grant select on public.profiles to anon, authenticated;
grant insert, update on public.profiles to authenticated;
grant select on public.profile_settings to authenticated;
-- Users may change only the screening switch directly. delete_at goes through the functions below.
grant update (ai_screening) on public.profile_settings to authenticated;

-- Keep updated_at honest.
create or replace function public.touch_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin new.updated_at := now(); return new; end; $$;
drop trigger if exists profiles_touch on public.profiles;
create trigger profiles_touch before update on public.profiles
  for each row execute function public.touch_updated_at();

-- Every new account gets a settings row.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profile_settings (id) values (new.id) on conflict (id) do nothing;
  return new;
end; $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Delete now: removes the sign-in and, through cascades, every row the user owns.
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  delete from auth.users where id = auth.uid();
end; $$;

-- Delete in 30 days, and change of heart.
create or replace function public.schedule_my_deletion() returns timestamptz
language plpgsql security definer set search_path = '' as $$
declare d timestamptz := now() + interval '30 days';
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  insert into public.profile_settings (id, delete_at) values (auth.uid(), d)
    on conflict (id) do update set delete_at = excluded.delete_at;
  return d;
end; $$;

create or replace function public.cancel_my_deletion() returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.profile_settings set delete_at = null where id = auth.uid();
end; $$;

-- Runs daily on the server, so scheduled deletions happen even if the user never opens the app.
create or replace function public.purge_due_accounts() returns integer
language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  delete from auth.users u using public.profile_settings s
   where s.id = u.id and s.delete_at is not null and s.delete_at <= now();
  get diagnostics n = row_count;
  return n;
end; $$;

revoke all on function public.delete_my_account()    from public, anon;
revoke all on function public.schedule_my_deletion() from public, anon;
revoke all on function public.cancel_my_deletion()   from public, anon;
revoke all on function public.purge_due_accounts()   from public, anon, authenticated;
grant execute on function public.delete_my_account()    to authenticated;
grant execute on function public.schedule_my_deletion() to authenticated;
grant execute on function public.cancel_my_deletion()   to authenticated;

create extension if not exists pg_cron;
select cron.unschedule('loki-purge-due-accounts')
  where exists (select 1 from cron.job where jobname = 'loki-purge-due-accounts');
select cron.schedule('loki-purge-due-accounts', '17 4 * * *', 'select public.purge_due_accounts()');
