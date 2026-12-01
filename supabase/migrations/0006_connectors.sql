-- LOKI Alpha 1: connectors for Claude, ChatGPT and Gemini, and richer Ideas.
-- Safe to re-run.

-- ================================================================ ideas can hold a full draft
alter table public.ideas add column if not exists title text not null default '' check (char_length(title) <= 140);
alter table public.ideas add column if not exists thesis text not null default '' check (char_length(thesis) <= 1000);
alter table public.ideas add column if not exists kind text not null default 'note' check (kind in ('note','argument','bill'));
alter table public.ideas add column if not exists ai_assisted boolean not null default false;
alter table public.ideas drop constraint if exists ideas_source_check;
alter table public.ideas add constraint ideas_source_check
  check (source in ('phone','watch','claude','chatgpt','gemini','connector'));
alter table public.ideas drop constraint if exists ideas_body_check;
alter table public.ideas add constraint ideas_body_check check (char_length(btrim(body)) between 1 and 60000);
grant insert (id, body, source, created_at, title, thesis, kind, ai_assisted) on public.ideas to authenticated;

-- ================================================================ connector links
-- Each link is a long random secret. Only a fingerprint (SHA-256) is stored, never the link itself.
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.connector_keys (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references auth.users (id) on delete cascade,
  label        text not null default 'Connector' check (char_length(label) between 1 and 40),
  token_hash   text not null unique,
  created_at   timestamptz not null default now(),
  last_used_at timestamptz,
  use_count    integer not null default 0,
  revoked_at   timestamptz
);
alter table public.connector_keys enable row level security;
drop policy if exists "read own connector keys" on public.connector_keys;
create policy "read own connector keys" on public.connector_keys
  for select to authenticated using ((select auth.uid()) = user_id);
revoke all on public.connector_keys from anon, authenticated;
grant select (id, label, created_at, last_used_at, use_count, revoked_at) on public.connector_keys to authenticated;

-- Makes a new link secret and returns it once. The app shows it, then it's gone.
create or replace function public.create_connector_key(p_label text) returns text
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); secret text;
begin
  if (select count(*) from public.connector_keys where user_id = me and revoked_at is null) >= 5 then
    raise exception 'You can have 5 connector links at once. Revoke one first.';
  end if;
  secret := 'loki_' || encode(extensions.gen_random_bytes(24), 'hex');
  insert into public.connector_keys (user_id, label, token_hash)
  values (me, left(coalesce(nullif(btrim(p_label), ''), 'Connector'), 40),
          encode(extensions.digest(secret, 'sha256'), 'hex'));
  return secret;
end; $$;

create or replace function public.revoke_connector_key(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.connector_keys set revoked_at = now()
  where id = p_id and user_id = public.require_user() and revoked_at is null;
end; $$;

revoke all on function public.create_connector_key(text) from public, anon;
revoke all on function public.revoke_connector_key(uuid) from public, anon;
grant execute on function public.create_connector_key(text) to authenticated;
grant execute on function public.revoke_connector_key(uuid) to authenticated;

-- Used only by the connector server (with the service key): who does this link belong to?
create or replace function public.connector_user(p_secret text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare uid uuid;
begin
  update public.connector_keys
     set last_used_at = now(), use_count = use_count + 1
   where token_hash = encode(extensions.digest(p_secret, 'sha256'), 'hex') and revoked_at is null
  returning user_id into uid;
  return uid;
end; $$;
revoke all on function public.connector_user(text) from public, anon, authenticated;
