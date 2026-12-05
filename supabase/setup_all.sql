-- LOKI: the complete database setup, every milestone so far, in order.
--
-- Safe to run more than once, and safe to run whether or not you ran any of the
-- earlier files. It never deletes your data: tables are only created if missing,
-- and only views, rules and functions are rebuilt.
--
-- How: Supabase dashboard > SQL Editor > New query > paste all of this > Run.
-- If a "destructive operations" warning appears, choose "Run query" (it refers to
-- rebuilding views and rules, not your data).


-- ================================================================
-- 0001_profiles.sql
-- ================================================================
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

-- ================================================================
-- 0002_posts_votes.sql
-- ================================================================
-- LOKI Alpha 1, milestone 2: posts (arguments and bills) and votes.
-- Run once in the Supabase dashboard: SQL Editor > New query > paste > Run.

-- ---------------------------------------------------------------- posts
create table if not exists public.posts (
  id                 uuid primary key default gen_random_uuid(),
  author_id          uuid not null default auth.uid() references auth.users (id) on delete cascade,
  kind               text not null default 'argument' check (kind in ('argument','bill')),
  title              text not null check (char_length(btrim(title)) between 5 and 140),
  category           text not null check (char_length(category) between 2 and 80),
  jurisdiction_level text not null check (jurisdiction_level in ('Federal','State','Local','Tribal','Multiple')),
  jurisdiction_place text not null default '' check (char_length(jurisdiction_place) <= 160),
  law_type           text not null default '' check (char_length(law_type) <= 60),
  law_name           text not null default '' check (char_length(law_name) <= 300),
  thesis             text not null check (char_length(btrim(thesis)) between 10 and 1000),
  body               text not null check (char_length(btrim(body)) between 20 and 60000),
  citations          text[] not null default '{}' check (cardinality(citations) <= 100),
  ai_assisted        boolean not null,                -- the author's own statement; shown as a label
  author_attests     boolean not null default false,  -- "I checked every citation myself"
  anonymous          boolean not null default false,  -- readers never see who wrote it
  single_subject     boolean not null default false,
  version            integer not null default 1,
  hidden             boolean not null default false,  -- set by moderation (milestone 3)
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  constraint bills_are_single_subject check (kind <> 'bill' or single_subject)
);
create index if not exists posts_created_idx on public.posts (created_at desc);
create index if not exists posts_author_idx on public.posts (author_id);

alter table public.posts enable row level security;

-- Direct table access is for authors working on their own posts.
-- Everyone else reads through the "library" view below, which hides anonymous authors.
drop policy if exists "authors read own posts" on public.posts;
create policy "authors read own posts" on public.posts
  for select to authenticated using ((select auth.uid()) = author_id);
drop policy if exists "authors create posts" on public.posts;
create policy "authors create posts" on public.posts
  for insert to authenticated with check ((select auth.uid()) = author_id);
drop policy if exists "authors edit own posts" on public.posts;
create policy "authors edit own posts" on public.posts
  for update to authenticated using ((select auth.uid()) = author_id) with check ((select auth.uid()) = author_id);
drop policy if exists "authors delete own posts" on public.posts;
create policy "authors delete own posts" on public.posts
  for delete to authenticated using ((select auth.uid()) = author_id);

revoke all on public.posts from anon, authenticated;
grant select, delete on public.posts to authenticated;
grant insert (kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
              thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject)
  on public.posts to authenticated;
grant update (title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
              thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject)
  on public.posts to authenticated;

-- Edits bump the version. An AI-assisted label can't be removed later.
create or replace function public.posts_before_update() returns trigger
language plpgsql set search_path = '' as $$
begin
  if old.ai_assisted and not new.ai_assisted then
    raise exception 'An AI-assisted post keeps its label.' using errcode = 'check_violation';
  end if;
  if (new.title, new.thesis, new.body, new.citations, new.law_name)
     is distinct from (old.title, old.thesis, old.body, old.citations, old.law_name) then
    new.version := old.version + 1;
  end if;
  new.updated_at := now();
  return new;
end; $$;
drop trigger if exists posts_before_update on public.posts;
create trigger posts_before_update before update on public.posts
  for each row execute function public.posts_before_update();

-- ---------------------------------------------------------------- votes
create table if not exists public.votes (
  user_id    uuid not null references auth.users (id) on delete cascade,
  post_id    uuid not null references public.posts (id) on delete cascade,
  sound      boolean not null,
  created_at timestamptz not null default now(),
  primary key (user_id, post_id)
);
create index if not exists votes_post_idx on public.votes (post_id);

alter table public.votes enable row level security;
drop policy if exists "read own votes" on public.votes;
create policy "read own votes" on public.votes
  for select to authenticated using ((select auth.uid()) = user_id);
revoke all on public.votes from anon, authenticated;
grant select on public.votes to authenticated;
-- Writing votes goes through cast_vote / clear_vote, which check the rules.

create or replace function public.cast_vote(p_post uuid, p_sound boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare a uuid;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if p_sound is null then raise exception 'choose sound or not sound'; end if;
  select author_id into a from public.posts where id = p_post and not hidden;
  if a is null then raise exception 'post not found'; end if;
  if a = auth.uid() then raise exception 'You can''t vote on your own post.'; end if;
  insert into public.votes (user_id, post_id, sound) values (auth.uid(), p_post, p_sound)
  on conflict (user_id, post_id) do update set sound = excluded.sound, created_at = now();
end; $$;

create or replace function public.clear_vote(p_post uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.votes where user_id = auth.uid() and post_id = p_post;
end; $$;

revoke all on function public.cast_vote(uuid, boolean) from public, anon;
revoke all on function public.clear_vote(uuid) from public, anon;
grant execute on function public.cast_vote(uuid, boolean) to authenticated;
grant execute on function public.clear_vote(uuid) to authenticated;

-- ---------------------------------------------------------------- library (what readers see)
-- Runs with the owner's rights so it can count votes and join pen names, and it only
-- exposes safe columns: anonymous authors are blanked, individual votes stay private
-- (except your own), and hidden posts are left out (except your own).
drop view if exists public.library;
create view public.library with (security_invoker = false) as
select
  p.id, p.kind, p.title, p.category, p.jurisdiction_level, p.jurisdiction_place,
  p.law_type, p.law_name, p.thesis, p.body, p.citations,
  p.ai_assisted, p.author_attests, p.anonymous, p.single_subject, p.version,
  p.created_at, p.updated_at,
  case when p.anonymous then null else p.author_id end as author_id,
  case when p.anonymous then null else pr.pen_name end as author_name,
  case when p.anonymous then null else pr.role end as author_role,
  coalesce(p.author_id = auth.uid(), false) as is_mine,
  coalesce(t.sound_count, 0)::int   as sound_count,
  coalesce(t.unsound_count, 0)::int as unsound_count,
  mv.sound as my_vote
from public.posts p
left join public.profiles pr on pr.id = p.author_id
left join lateral (
  select count(*) filter (where v.sound) as sound_count,
         count(*) filter (where not v.sound) as unsound_count
  from public.votes v where v.post_id = p.id
) t on true
left join public.votes mv on mv.post_id = p.id and mv.user_id = auth.uid()
where not p.hidden or p.author_id = auth.uid();

revoke all on public.library from anon, authenticated;
grant select on public.library to anon, authenticated;

-- ================================================================
-- 0003_community.sql
-- ================================================================
-- LOKI Alpha 1, milestone 3: proposed edits and talk, discussion, counterarguments,
-- version history, flags, moderation and blocking.
-- Run once in the Supabase dashboard: SQL Editor > New query > paste > Run.

-- ================================================================ moderators
create table if not exists public.moderators (
  user_id  uuid primary key references auth.users (id) on delete cascade,
  added_at timestamptz not null default now()
);
alter table public.moderators enable row level security;
revoke all on public.moderators from anon, authenticated;

create or replace function public.is_moderator() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.moderators where user_id = auth.uid())
$$;
revoke all on function public.is_moderator() from public;
grant execute on function public.is_moderator() to anon, authenticated;

-- The first account ever created (the founder's) becomes the moderator, once.
insert into public.moderators (user_id)
select id from auth.users
where not exists (select 1 from public.moderators)
order by created_at asc
limit 1;

-- ================================================================ posts: moderation + versions
alter table public.posts add column if not exists mod_note text not null default '';
alter table public.posts add column if not exists moderated_at timestamptz;

-- Only real content changes bump the version and "last edited" time.
create or replace function public.posts_before_update() returns trigger
language plpgsql set search_path = '' as $$
begin
  if old.ai_assisted and not new.ai_assisted then
    raise exception 'An AI-assisted post keeps its label.' using errcode = 'check_violation';
  end if;
  if (new.title, new.thesis, new.body, new.citations, new.law_name)
     is distinct from (old.title, old.thesis, old.body, old.citations, old.law_name) then
    new.version := old.version + 1;
    new.updated_at := now();
  end if;
  return new;
end; $$;

create table if not exists public.post_versions (
  post_id     uuid not null references public.posts (id) on delete cascade,
  version     integer not null,
  title       text not null,
  thesis      text not null,
  body        text not null,
  citations   text[] not null default '{}',
  edit_id     uuid,          -- the accepted edit that replaced this version, if any
  replaced_at timestamptz not null default now(),
  primary key (post_id, version)
);
alter table public.post_versions enable row level security;
revoke all on public.post_versions from anon, authenticated;

create or replace function public.posts_after_update() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.version <> old.version then
    insert into public.post_versions (post_id, version, title, thesis, body, citations, edit_id)
    values (old.id, old.version, old.title, old.thesis, old.body, old.citations,
            nullif(current_setting('loki.edit_id', true), '')::uuid)
    on conflict (post_id, version) do nothing;
  end if;
  return null;
end; $$;
drop trigger if exists posts_after_update on public.posts;
create trigger posts_after_update after update on public.posts
  for each row execute function public.posts_after_update();

-- ================================================================ edits (proposed changes)
create table if not exists public.edits (
  id           uuid primary key default gen_random_uuid(),
  post_id      uuid not null references public.posts (id) on delete cascade,
  author_id    uuid not null references auth.users (id) on delete cascade,
  base_version integer not null,
  body         text not null check (char_length(btrim(body)) between 20 and 60000),
  note         text not null default '' check (char_length(note) <= 1000),
  ai_assisted  boolean not null default false,
  status       text not null default 'open' check (status in ('open','accepted','declined','withdrawn')),
  hidden       boolean not null default false,
  mod_note     text not null default '',
  moderated_at timestamptz,
  created_at   timestamptz not null default now(),
  decided_at   timestamptz
);
create index if not exists edits_post_idx on public.edits (post_id);
alter table public.edits enable row level security;
revoke all on public.edits from anon, authenticated;

alter table public.post_versions drop constraint if exists post_versions_edit_fk;
alter table public.post_versions add constraint post_versions_edit_fk
  foreign key (edit_id) references public.edits (id) on delete set null;

-- ================================================================ comments (discussion, counterarguments, edit talk)
create table if not exists public.comments (
  id           uuid primary key default gen_random_uuid(),
  post_id      uuid not null references public.posts (id) on delete cascade,
  edit_id      uuid references public.edits (id) on delete cascade,   -- set for talk about a proposed edit
  author_id    uuid not null references auth.users (id) on delete cascade,
  kind         text not null default 'comment' check (kind in ('comment','counter')),
  body         text not null check (char_length(btrim(body)) between 2 and 4000),
  ai_assisted  boolean not null default false,
  hidden       boolean not null default false,
  mod_note     text not null default '',
  moderated_at timestamptz,
  created_at   timestamptz not null default now(),
  constraint counters_are_top_level check (kind = 'comment' or edit_id is null)
);
create index if not exists comments_post_idx on public.comments (post_id);
create index if not exists comments_edit_idx on public.comments (edit_id);
alter table public.comments enable row level security;
revoke all on public.comments from anon, authenticated;

alter table public.posts add column if not exists pinned_counter_id uuid;
alter table public.posts drop constraint if exists posts_pinned_counter_fk;
alter table public.posts add constraint posts_pinned_counter_fk
  foreign key (pinned_counter_id) references public.comments (id) on delete set null;

-- ================================================================ flags
create table if not exists public.flags (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references auth.users (id) on delete cascade,
  post_id     uuid references public.posts (id) on delete cascade,
  comment_id  uuid references public.comments (id) on delete cascade,
  edit_id     uuid references public.edits (id) on delete cascade,
  reason      text not null check (reason in (
                'Harassment','Threats','Personal information','Confidential client information',
                'Impersonation','Helping someone commit a crime','Spam')),
  note        text not null default '' check (char_length(note) <= 500),
  created_at  timestamptz not null default now(),
  resolved_at timestamptz,
  constraint flags_one_target check (num_nonnulls(post_id, comment_id, edit_id) = 1)
);
create index if not exists flags_open_idx on public.flags (post_id, comment_id, edit_id) where resolved_at is null;
alter table public.flags enable row level security;
revoke all on public.flags from anon, authenticated;

create table if not exists public.mod_actions (
  id           uuid primary key default gen_random_uuid(),
  moderator_id uuid references auth.users (id) on delete set null,
  target_kind  text not null check (target_kind in ('post','comment','edit')),
  target_id    uuid not null,
  action       text not null check (action in ('keep','hide','restore')),
  reason       text not null default '',
  note         text not null default '',
  created_at   timestamptz not null default now()
);
alter table public.mod_actions enable row level security;
revoke all on public.mod_actions from anon, authenticated;

-- ================================================================ blocks
create table if not exists public.blocks (
  id         uuid primary key default gen_random_uuid(),
  blocker_id uuid not null references auth.users (id) on delete cascade,
  blocked_id uuid not null references auth.users (id) on delete cascade,
  label      text not null,   -- what the blocker sees in their list
  created_at timestamptz not null default now(),
  unique (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);
alter table public.blocks enable row level security;
drop policy if exists "read own blocks" on public.blocks;
create policy "read own blocks" on public.blocks
  for select to authenticated using ((select auth.uid()) = blocker_id);
revoke all on public.blocks from anon, authenticated;
grant select (id, label, created_at) on public.blocks to authenticated;

create or replace function public.i_blocked(p_user uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.blocks where blocker_id = auth.uid() and blocked_id = p_user)
$$;
-- Views call this as the reader, so readers need to run it. It only answers "did I block them?".
revoke all on function public.i_blocked(uuid) from public;
grant execute on function public.i_blocked(uuid) to anon, authenticated;

-- ================================================================ helpers
create or replace function public.require_user() returns uuid
language plpgsql stable set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  return auth.uid();
end; $$;

-- A post that readers can act on: exists and isn't hidden.
create or replace function public.open_post(p_post uuid) returns public.posts
language plpgsql stable security definer set search_path = '' as $$
declare p public.posts;
begin
  select * into p from public.posts where id = p_post;
  if not found or p.hidden then raise exception 'post not found'; end if;
  return p;
end; $$;
revoke all on function public.open_post(uuid) from public, anon, authenticated;

-- ================================================================ edit actions
create or replace function public.propose_edit(p_post uuid, p_body text, p_note text, p_ai boolean)
returns uuid language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); p public.posts; new_id uuid;
begin
  p := public.open_post(p_post);
  if p.author_id = me then raise exception 'To change your own post, revise it.'; end if;
  if btrim(p_body) = btrim(p.body) then raise exception 'The edit doesn''t change anything.'; end if;
  if (select count(*) from public.edits where post_id = p_post and author_id = me and status = 'open') >= 3 then
    raise exception 'You already have 3 open edits on this post.';
  end if;
  insert into public.edits (post_id, author_id, base_version, body, note, ai_assisted)
  values (p_post, me, p.version, btrim(p_body), btrim(coalesce(p_note, '')), coalesce(p_ai, false))
  returning id into new_id;
  return new_id;
end; $$;

create or replace function public.accept_edit(p_edit uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); e public.edits; p public.posts;
begin
  select * into e from public.edits where id = p_edit for update;
  if not found or e.status <> 'open' or e.hidden then raise exception 'This edit is no longer open.'; end if;
  select * into p from public.posts where id = e.post_id for update;
  if p.author_id <> me then raise exception 'Only the author can accept edits.'; end if;
  perform set_config('loki.edit_id', e.id::text, true);
  -- Accepting an AI-assisted edit makes the post AI-assisted.
  update public.posts set body = e.body, ai_assisted = (p.ai_assisted or e.ai_assisted) where id = p.id;
  perform set_config('loki.edit_id', '', true);
  update public.edits set status = 'accepted', decided_at = now() where id = e.id;
end; $$;

create or replace function public.decline_edit(p_edit uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user();
begin
  update public.edits e set status = 'declined', decided_at = now()
  from public.posts p
  where e.id = p_edit and p.id = e.post_id and p.author_id = me and e.status = 'open';
  if not found then raise exception 'This edit is no longer open.'; end if;
end; $$;

create or replace function public.withdraw_edit(p_edit uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user();
begin
  update public.edits set status = 'withdrawn', decided_at = now()
  where id = p_edit and author_id = me and status = 'open';
  if not found then raise exception 'This edit is no longer open.'; end if;
end; $$;

-- ================================================================ comment actions
create or replace function public.add_comment(p_post uuid, p_edit uuid, p_kind text, p_body text, p_ai boolean)
returns uuid language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); new_id uuid;
begin
  perform public.open_post(p_post);
  if p_edit is not null and not exists (
    select 1 from public.edits where id = p_edit and post_id = p_post and not hidden) then
    raise exception 'post not found';
  end if;
  if p_kind = 'counter' and p_edit is not null then raise exception 'Counterarguments go on the post itself.'; end if;
  insert into public.comments (post_id, edit_id, author_id, kind, body, ai_assisted)
  values (p_post, p_edit, me, coalesce(p_kind, 'comment'), btrim(p_body), coalesce(p_ai, false))
  returning id into new_id;
  return new_id;
end; $$;

create or replace function public.delete_comment(p_comment uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user();
begin
  delete from public.comments where id = p_comment and (author_id = me or public.is_moderator());
  if not found then raise exception 'not found'; end if;
end; $$;

-- The author marks one counterargument as the strongest case against them (or clears it).
create or replace function public.pin_counter(p_post uuid, p_comment uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user();
begin
  if p_comment is not null and not exists (
    select 1 from public.comments where id = p_comment and post_id = p_post and kind = 'counter' and not hidden) then
    raise exception 'not found';
  end if;
  update public.posts set pinned_counter_id = p_comment where id = p_post and author_id = me;
  if not found then raise exception 'Only the author can choose the pick.'; end if;
end; $$;

-- ================================================================ flags and moderation
create or replace function public.flag_content(p_kind text, p_id uuid, p_reason text, p_note text)
returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); owner uuid; open_flags int;
begin
  if p_kind = 'post' then
    select author_id into owner from public.posts where id = p_id and not hidden;
  elsif p_kind = 'comment' then
    select author_id into owner from public.comments where id = p_id and not hidden;
  elsif p_kind = 'edit' then
    select author_id into owner from public.edits where id = p_id and not hidden;
  else
    raise exception 'not found';
  end if;
  if owner is null then raise exception 'not found'; end if;
  if owner = me then raise exception 'You can''t flag your own writing.'; end if;
  if exists (select 1 from public.flags where user_id = me and resolved_at is null
             and (post_id = p_id or comment_id = p_id or edit_id = p_id)) then
    raise exception 'You already flagged this.';
  end if;

  insert into public.flags (user_id, post_id, comment_id, edit_id, reason, note)
  values (me,
          case when p_kind = 'post' then p_id end,
          case when p_kind = 'comment' then p_id end,
          case when p_kind = 'edit' then p_id end,
          p_reason, btrim(coalesce(p_note, '')));

  select count(*) into open_flags from public.flags
  where resolved_at is null and (post_id = p_id or comment_id = p_id or edit_id = p_id);

  -- At 3 open flags, hide it until a moderator looks.
  if open_flags >= 3 then
    if p_kind = 'post' then update public.posts set hidden = true where id = p_id;
    elsif p_kind = 'comment' then update public.comments set hidden = true where id = p_id;
    else update public.edits set hidden = true where id = p_id;
    end if;
  end if;
end; $$;

create or replace function public.moderate(p_kind text, p_id uuid, p_action text, p_reason text, p_note text)
returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); hide boolean; msg text;
begin
  if not public.is_moderator() then raise exception 'Moderators only.'; end if;
  if p_action not in ('keep','hide','restore') then raise exception 'unknown action'; end if;
  hide := (p_action = 'hide');
  msg := case when hide then concat_ws(': ', nullif(btrim(coalesce(p_reason, '')), ''), nullif(btrim(coalesce(p_note, '')), '')) else '' end;

  if p_kind = 'post' then
    update public.posts set hidden = hide, mod_note = coalesce(msg, ''), moderated_at = now() where id = p_id;
  elsif p_kind = 'comment' then
    update public.comments set hidden = hide, mod_note = coalesce(msg, ''), moderated_at = now() where id = p_id;
  elsif p_kind = 'edit' then
    update public.edits set hidden = hide, mod_note = coalesce(msg, ''), moderated_at = now() where id = p_id;
  else
    raise exception 'not found';
  end if;
  if not found then raise exception 'not found'; end if;

  update public.flags set resolved_at = now()
  where resolved_at is null and (post_id = p_id or comment_id = p_id or edit_id = p_id);

  insert into public.mod_actions (moderator_id, target_kind, target_id, action, reason, note)
  values (me, p_kind, p_id, p_action, coalesce(p_reason, ''), coalesce(p_note, ''));
end; $$;

-- ================================================================ blocking
create or replace function public.block_author(p_kind text, p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); who uuid; lbl text;
begin
  if p_kind = 'post' then
    select p.author_id,
           case when p.anonymous then 'Anonymous author of “' || left(p.title, 60) || '”' else pr.pen_name end
      into who, lbl
      from public.posts p left join public.profiles pr on pr.id = p.author_id where p.id = p_id;
  elsif p_kind = 'comment' then
    select c.author_id,
           case when c.author_id = p.author_id and p.anonymous
                then 'Anonymous author of “' || left(p.title, 60) || '”' else pr.pen_name end
      into who, lbl
      from public.comments c join public.posts p on p.id = c.post_id
      left join public.profiles pr on pr.id = c.author_id where c.id = p_id;
  elsif p_kind = 'edit' then
    select e.author_id, pr.pen_name into who, lbl
      from public.edits e left join public.profiles pr on pr.id = e.author_id where e.id = p_id;
  end if;
  if who is null then raise exception 'not found'; end if;
  if who = me then raise exception 'You can''t block yourself.'; end if;
  insert into public.blocks (blocker_id, blocked_id, label)
  values (me, who, coalesce(lbl, 'A member'))
  on conflict (blocker_id, blocked_id) do nothing;
end; $$;

create or replace function public.unblock(p_block uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.blocks where id = p_block and blocker_id = public.require_user();
end; $$;

-- ================================================================ permissions for the functions
do $$
declare f text;
begin
  foreach f in array array[
    'propose_edit(uuid,text,text,boolean)', 'accept_edit(uuid)', 'decline_edit(uuid)', 'withdraw_edit(uuid)',
    'add_comment(uuid,uuid,text,text,boolean)', 'delete_comment(uuid)', 'pin_counter(uuid,uuid)',
    'flag_content(text,uuid,text,text)', 'moderate(text,uuid,text,text,text)',
    'block_author(text,uuid)', 'unblock(uuid)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
revoke all on function public.require_user() from public, anon, authenticated;
revoke all on function public.posts_after_update() from public, anon, authenticated;

-- ================================================================ what readers see (views)
-- These run with the owner's rights and expose only safe columns. Anonymous authors
-- stay anonymous (including when they reply in their own threads), hidden items are
-- left out except for their author and moderators, and blocked people disappear.

drop view if exists public.library;
create view public.library with (security_invoker = false) as
select
  p.id, p.kind, p.title, p.category, p.jurisdiction_level, p.jurisdiction_place,
  p.law_type, p.law_name, p.thesis, p.body, p.citations,
  p.ai_assisted, p.author_attests, p.anonymous, p.single_subject, p.version,
  p.created_at, p.updated_at, p.hidden, p.pinned_counter_id,
  case when p.anonymous then null else p.author_id end as author_id,
  case when p.anonymous then null else pr.pen_name end as author_name,
  case when p.anonymous then null else pr.role end as author_role,
  coalesce(p.author_id = auth.uid(), false) as is_mine,
  case when p.author_id = auth.uid() or public.is_moderator() then p.mod_note else '' end as mod_note,
  coalesce(t.sound_count, 0)::int   as sound_count,
  coalesce(t.unsound_count, 0)::int as unsound_count,
  mv.sound as my_vote,
  coalesce(c.comment_count, 0)::int  as comment_count,
  coalesce(c.counter_count, 0)::int  as counter_count,
  coalesce(e.open_edits, 0)::int     as open_edit_count,
  coalesce(e.accepted_edits, 0)::int as accepted_edit_count,
  exists (select 1 from public.flags f where f.post_id = p.id and f.user_id = auth.uid() and f.resolved_at is null) as my_flagged
from public.posts p
left join public.profiles pr on pr.id = p.author_id
left join lateral (
  select count(*) filter (where v.sound) as sound_count,
         count(*) filter (where not v.sound) as unsound_count
  from public.votes v where v.post_id = p.id
) t on true
left join public.votes mv on mv.post_id = p.id and mv.user_id = auth.uid()
left join lateral (
  select count(*) filter (where cm.kind = 'comment' and cm.edit_id is null) as comment_count,
         count(*) filter (where cm.kind = 'counter') as counter_count
  from public.comments cm where cm.post_id = p.id and not cm.hidden
) c on true
left join lateral (
  select count(*) filter (where ed.status = 'open' and not ed.hidden) as open_edits,
         count(*) filter (where ed.status = 'accepted') as accepted_edits
  from public.edits ed where ed.post_id = p.id
) e on true
where (not p.hidden or p.author_id = auth.uid() or public.is_moderator())
  and not public.i_blocked(p.author_id);

drop view if exists public.post_comments;
create view public.post_comments with (security_invoker = false) as
select
  cm.id, cm.post_id, cm.edit_id, cm.kind, cm.body, cm.ai_assisted, cm.created_at, cm.hidden,
  case when cm.author_id = auth.uid() or public.is_moderator() then cm.mod_note else '' end as mod_note,
  (cm.author_id = p.author_id) as by_post_author,
  case when cm.author_id = p.author_id and p.anonymous then null else pr.pen_name end as author_name,
  case when cm.author_id = p.author_id and p.anonymous then null else pr.role end as author_role,
  coalesce(cm.author_id = auth.uid(), false) as is_mine,
  exists (select 1 from public.flags f where f.comment_id = cm.id and f.user_id = auth.uid() and f.resolved_at is null) as my_flagged
from public.comments cm
join public.posts p on p.id = cm.post_id
left join public.profiles pr on pr.id = cm.author_id
where (not p.hidden or p.author_id = auth.uid() or public.is_moderator())
  and (not cm.hidden or cm.author_id = auth.uid() or public.is_moderator())
  and not public.i_blocked(cm.author_id);

drop view if exists public.post_edits;
create view public.post_edits with (security_invoker = false) as
select
  ed.id, ed.post_id, ed.base_version, ed.body, ed.note, ed.ai_assisted, ed.status,
  ed.created_at, ed.decided_at, ed.hidden,
  case when ed.author_id = auth.uid() or public.is_moderator() then ed.mod_note else '' end as mod_note,
  pr.pen_name as author_name, pr.role as author_role,
  coalesce(ed.author_id = auth.uid(), false) as is_mine,
  coalesce(p.author_id = auth.uid(), false)  as on_my_post,
  p.title as post_title, p.version as post_version, p.body as post_body,
  coalesce(tc.n, 0)::int as talk_count,
  exists (select 1 from public.flags f where f.edit_id = ed.id and f.user_id = auth.uid() and f.resolved_at is null) as my_flagged
from public.edits ed
join public.posts p on p.id = ed.post_id
left join public.profiles pr on pr.id = ed.author_id
left join lateral (select count(*) as n from public.comments cm where cm.edit_id = ed.id and not cm.hidden) tc on true
where (not p.hidden or p.author_id = auth.uid() or public.is_moderator())
  and (not ed.hidden or ed.author_id = auth.uid() or public.is_moderator())
  and not public.i_blocked(ed.author_id);

drop view if exists public.post_history;
create view public.post_history with (security_invoker = false) as
select
  v.post_id, v.version, v.title, v.thesis, v.body, v.citations, v.replaced_at, v.edit_id,
  epr.pen_name as replaced_by_edit_author
from public.post_versions v
join public.posts p on p.id = v.post_id
left join public.edits ed on ed.id = v.edit_id
left join public.profiles epr on epr.id = ed.author_id
where not p.hidden or p.author_id = auth.uid() or public.is_moderator();

-- Moderators only: everything with open flags, plus hidden items revised since they were hidden.
drop view if exists public.review_queue;
create view public.review_queue with (security_invoker = false) as
select * from (
  select 'post'::text as kind, p.id, p.id as post_id, p.title as title, left(p.body, 400) as excerpt,
         pr.pen_name as author_name, p.anonymous, p.hidden, p.mod_note,
         coalesce(f.n, 0)::int as flag_count, coalesce(f.reasons, '{}') as reasons, coalesce(f.notes, '{}') as notes,
         (p.hidden and p.moderated_at is not null and p.updated_at > p.moderated_at) as revised_since_hidden,
         coalesce(f.latest, p.updated_at) as latest
  from public.posts p
  left join public.profiles pr on pr.id = p.author_id
  left join lateral (select count(*) as n, array_agg(distinct fl.reason) as reasons,
                            array_remove(array_agg(nullif(fl.note, '')), null) as notes, max(fl.created_at) as latest
                     from public.flags fl where fl.post_id = p.id and fl.resolved_at is null) f on true
  where coalesce(f.n, 0) > 0 or (p.hidden and p.moderated_at is not null and p.updated_at > p.moderated_at)
  union all
  select 'comment', c.id, c.post_id, p.title, left(c.body, 400), pr.pen_name, false, c.hidden, c.mod_note,
         f.n::int, f.reasons, f.notes, false, f.latest
  from public.comments c
  join public.posts p on p.id = c.post_id
  left join public.profiles pr on pr.id = c.author_id
  join lateral (select count(*) as n, array_agg(distinct fl.reason) as reasons,
                       array_remove(array_agg(nullif(fl.note, '')), null) as notes, max(fl.created_at) as latest
                from public.flags fl where fl.comment_id = c.id and fl.resolved_at is null) f on f.n > 0
  union all
  select 'edit', e.id, e.post_id, p.title, left(coalesce(nullif(e.note, ''), e.body), 400), pr.pen_name, false, e.hidden, e.mod_note,
         f.n::int, f.reasons, f.notes, false, f.latest
  from public.edits e
  join public.posts p on p.id = e.post_id
  left join public.profiles pr on pr.id = e.author_id
  join lateral (select count(*) as n, array_agg(distinct fl.reason) as reasons,
                       array_remove(array_agg(nullif(fl.note, '')), null) as notes, max(fl.created_at) as latest
                from public.flags fl where fl.edit_id = e.id and fl.resolved_at is null) f on f.n > 0
) q
where public.is_moderator();

revoke all on public.library, public.post_comments, public.post_edits, public.post_history, public.review_queue
  from anon, authenticated;
grant select on public.library, public.post_comments, public.post_edits, public.post_history to anon, authenticated;
grant select on public.review_queue to authenticated;

-- ================================================================
-- 0004_views_progress.sql
-- ================================================================
-- LOKI Alpha 1, milestone 4 (part 1): work in progress, and view counts for authors.
-- Run once in the Supabase dashboard: SQL Editor > New query > paste > Run.

-- Work in progress: posted for feedback while the author is still working on it.
alter table public.posts add column if not exists in_progress boolean not null default false;
grant insert (in_progress), update (in_progress) on public.posts to authenticated;

-- Views: each signed-in reader counts once per post. The author's own visits don't count.
-- Nobody, including the author, can see who viewed; authors see only the number.
create table if not exists public.post_views (
  post_id    uuid not null references public.posts (id) on delete cascade,
  viewer_id  uuid not null references auth.users (id) on delete cascade,
  first_seen timestamptz not null default now(),
  primary key (post_id, viewer_id)
);
alter table public.post_views enable row level security;
revoke all on public.post_views from anon, authenticated;

create or replace function public.record_view(p_post uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then return; end if;
  insert into public.post_views (post_id, viewer_id)
  select p.id, auth.uid() from public.posts p
  where p.id = p_post and p.author_id <> auth.uid() and not p.hidden
  on conflict (post_id, viewer_id) do nothing;
end; $$;
revoke all on function public.record_view(uuid) from public, anon;
grant execute on function public.record_view(uuid) to authenticated;

-- The library view, now with in_progress and view_count.
drop view if exists public.library;
create view public.library with (security_invoker = false) as
select
  p.id, p.kind, p.title, p.category, p.jurisdiction_level, p.jurisdiction_place,
  p.law_type, p.law_name, p.thesis, p.body, p.citations,
  p.ai_assisted, p.author_attests, p.anonymous, p.single_subject, p.version,
  p.created_at, p.updated_at, p.hidden, p.pinned_counter_id, p.in_progress,
  case when p.anonymous then null else p.author_id end as author_id,
  case when p.anonymous then null else pr.pen_name end as author_name,
  case when p.anonymous then null else pr.role end as author_role,
  coalesce(p.author_id = auth.uid(), false) as is_mine,
  case when p.author_id = auth.uid() or public.is_moderator() then p.mod_note else '' end as mod_note,
  coalesce(t.sound_count, 0)::int   as sound_count,
  coalesce(t.unsound_count, 0)::int as unsound_count,
  mv.sound as my_vote,
  coalesce(c.comment_count, 0)::int  as comment_count,
  coalesce(c.counter_count, 0)::int  as counter_count,
  coalesce(e.open_edits, 0)::int     as open_edit_count,
  coalesce(e.accepted_edits, 0)::int as accepted_edit_count,
  exists (select 1 from public.flags f where f.post_id = p.id and f.user_id = auth.uid() and f.resolved_at is null) as my_flagged,
  -- Only the author (and moderators) see how many people opened it.
  case when p.author_id = auth.uid() or public.is_moderator()
       then (select count(*) from public.post_views pv where pv.post_id = p.id)::int end as view_count
from public.posts p
left join public.profiles pr on pr.id = p.author_id
left join lateral (
  select count(*) filter (where v.sound) as sound_count,
         count(*) filter (where not v.sound) as unsound_count
  from public.votes v where v.post_id = p.id
) t on true
left join public.votes mv on mv.post_id = p.id and mv.user_id = auth.uid()
left join lateral (
  select count(*) filter (where cm.kind = 'comment' and cm.edit_id is null) as comment_count,
         count(*) filter (where cm.kind = 'counter') as counter_count
  from public.comments cm where cm.post_id = p.id and not cm.hidden
) c on true
left join lateral (
  select count(*) filter (where ed.status = 'open' and not ed.hidden) as open_edits,
         count(*) filter (where ed.status = 'accepted') as accepted_edits
  from public.edits ed where ed.post_id = p.id
) e on true
where (not p.hidden or p.author_id = auth.uid() or public.is_moderator())
  and not public.i_blocked(p.author_id);


revoke all on public.library from anon, authenticated;
grant select on public.library to anon, authenticated;

-- ================================================================
-- 0005_engagement.sql
-- ================================================================
-- LOKI Alpha 1, milestone 4 part 3: verification tiers (app side), unpublishing,
-- "seen by the author", ideas, feedback, Used in court, private chat, notifications,
-- argument of the day. Safe to re-run.

-- ================================================================ unpublish
alter table public.posts add column if not exists unpublished boolean not null default false;
grant update (unpublished) on public.posts to authenticated;

-- Who can see a post: its author always; everyone else only while it's published,
-- and only if it isn't hidden (moderators can see hidden ones).
create or replace function public.can_see_post(p_author uuid, p_hidden boolean, p_unpublished boolean)
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(p_author = auth.uid(), false)
      or ((not p_hidden or public.is_moderator()) and not p_unpublished)
$$;
revoke all on function public.can_see_post(uuid, boolean, boolean) from public;
grant execute on function public.can_see_post(uuid, boolean, boolean) to anon, authenticated;

-- Readers can act only on published, visible posts.
create or replace function public.open_post(p_post uuid) returns public.posts
language plpgsql stable security definer set search_path = '' as $$
declare p public.posts;
begin
  select * into p from public.posts where id = p_post;
  if not found or p.hidden or p.unpublished then raise exception 'post not found'; end if;
  return p;
end; $$;
revoke all on function public.open_post(uuid) from public, anon, authenticated;

create or replace function public.cast_vote(p_post uuid, p_sound boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare p public.posts;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if p_sound is null then raise exception 'choose sound or not sound'; end if;
  p := public.open_post(p_post);
  if p.author_id = auth.uid() then raise exception 'You can''t vote on your own post.'; end if;
  insert into public.votes (user_id, post_id, sound) values (auth.uid(), p_post, p_sound)
  on conflict (user_id, post_id) do update set sound = excluded.sound, created_at = now();
end; $$;

-- ================================================================ seen by the author
alter table public.comments add column if not exists seen_by_author_at timestamptz;

create or replace function public.mark_comment_seen(p_comment uuid, p_seen boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user();
begin
  update public.comments c set seen_by_author_at = case when p_seen then coalesce(c.seen_by_author_at, now()) end
  from public.posts p
  where c.id = p_comment and p.id = c.post_id and p.author_id = me and c.author_id <> me;
  if not found then raise exception 'not found'; end if;
end; $$;

-- ================================================================ ideas (private notes, e.g. from Apple Watch)
create table if not exists public.ideas (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid() references auth.users (id) on delete cascade,
  body       text not null check (char_length(btrim(body)) between 1 and 2000),
  source     text not null default 'phone' check (source in ('phone','watch')),
  created_at timestamptz not null default now()
);
alter table public.ideas enable row level security;
drop policy if exists "own ideas" on public.ideas;
create policy "own ideas" on public.ideas for all to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);
revoke all on public.ideas from anon, authenticated;
grant select, delete on public.ideas to authenticated;
grant insert (id, body, source, created_at) on public.ideas to authenticated;

-- ================================================================ feedback and contact
create table if not exists public.feedback (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid references auth.users (id) on delete set null,
  kind        text not null check (kind in ('problem','feature','other')),
  body        text not null check (char_length(btrim(body)) between 3 and 4000),
  app_version text not null default '',
  created_at  timestamptz not null default now(),
  handled_at  timestamptz
);
alter table public.feedback enable row level security;
revoke all on public.feedback from anon, authenticated;

create or replace function public.send_feedback(p_kind text, p_body text, p_version text) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user();
begin
  if (select count(*) from public.feedback where user_id = me and created_at > now() - interval '1 day') >= 10 then
    raise exception 'Thanks! That''s plenty for today. Try again tomorrow.';
  end if;
  insert into public.feedback (user_id, kind, body, app_version)
  values (me, p_kind, btrim(p_body), left(coalesce(p_version, ''), 40));
end; $$;

create or replace function public.mark_feedback_handled(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_moderator() then raise exception 'Moderators only.'; end if;
  update public.feedback set handled_at = now() where id = p_id;
end; $$;

drop view if exists public.feedback_inbox;
create view public.feedback_inbox with (security_invoker = false) as
select f.id, f.kind, f.body, f.app_version, f.created_at, coalesce(pr.pen_name, 'A former member') as from_name
from public.feedback f left join public.profiles pr on pr.id = f.user_id
where f.handled_at is null and public.is_moderator();

-- ================================================================ used in court
create table if not exists public.court_uses (
  id            uuid primary key default gen_random_uuid(),
  post_id       uuid not null references public.posts (id) on delete cascade,
  reporter_id   uuid not null references auth.users (id) on delete cascade,
  court         text not null check (char_length(btrim(court)) between 3 and 160),
  decided       text not null check (char_length(btrim(decided)) between 4 and 40),
  result        text not null check (result in ('won','lost','partly_won')),
  docket_url    text not null check (docket_url ~ '^https://[^ ]+\.[^ ]+' and char_length(docket_url) <= 500),
  public_record boolean not null check (public_record),
  hidden        boolean not null default false,
  mod_note      text not null default '',
  moderated_at  timestamptz,
  created_at    timestamptz not null default now()
);
create index if not exists court_uses_post_idx on public.court_uses (post_id);
alter table public.court_uses enable row level security;
revoke all on public.court_uses from anon, authenticated;

create or replace function public.add_court_use(p_post uuid, p_court text, p_decided text, p_result text, p_url text, p_public boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user();
begin
  perform public.open_post(p_post);
  if not coalesce(p_public, false) then raise exception 'Only public court records can be shared.'; end if;
  if (select count(*) from public.court_uses where reporter_id = me and created_at > now() - interval '1 day') >= 5 then
    raise exception 'That''s the limit for today.';
  end if;
  insert into public.court_uses (post_id, reporter_id, court, decided, result, docket_url, public_record)
  values (p_post, me, btrim(p_court), btrim(p_decided), p_result, btrim(p_url), true);
end; $$;

create or replace function public.delete_court_use(p_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.court_uses where id = p_id and (reporter_id = public.require_user() or public.is_moderator());
  if not found then raise exception 'not found'; end if;
end; $$;

-- ================================================================ private chat
create table if not exists public.chat_threads (
  id             uuid primary key default gen_random_uuid(),
  requester_id   uuid not null references auth.users (id) on delete cascade,
  recipient_id   uuid not null references auth.users (id) on delete cascade,
  anon_post_id   uuid references public.posts (id) on delete set null, -- set when started from an anonymous post
  recipient_label text not null,          -- what the requester sees for the other person
  status         text not null default 'requested' check (status in ('requested','accepted','declined','ended')),
  suppressed     boolean not null default false,  -- requester is blocked: the recipient never sees it
  requester_read_at timestamptz,
  recipient_read_at timestamptz,
  created_at     timestamptz not null default now(),
  responded_at   timestamptz,
  ended_by       uuid,
  check (requester_id <> recipient_id)
);
create unique index if not exists chat_threads_pair_idx on public.chat_threads
  (least(requester_id, recipient_id), greatest(requester_id, recipient_id),
   coalesce(anon_post_id, '00000000-0000-0000-0000-000000000000'::uuid));
alter table public.chat_threads enable row level security;
revoke all on public.chat_threads from anon, authenticated;

create table if not exists public.chat_messages (
  id         uuid primary key default gen_random_uuid(),
  thread_id  uuid not null references public.chat_threads (id) on delete cascade,
  sender_id  uuid not null references auth.users (id) on delete cascade,
  body       text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index if not exists chat_messages_thread_idx on public.chat_messages (thread_id, created_at);
alter table public.chat_messages enable row level security;
revoke all on public.chat_messages from anon, authenticated;

create table if not exists public.chat_reports (
  id          uuid primary key default gen_random_uuid(),
  thread_id   uuid not null references public.chat_threads (id) on delete cascade,
  reporter_id uuid references auth.users (id) on delete set null,
  reason      text not null,
  note        text not null default '',
  snapshot    jsonb not null default '[]',   -- the reported messages, as they were
  created_at  timestamptz not null default now(),
  resolved_at timestamptz
);
alter table public.chat_reports enable row level security;
revoke all on public.chat_reports from anon, authenticated;

create or replace function public.pen(p_user uuid) returns text
language sql stable security definer set search_path = '' as $$
  select coalesce((select pen_name from public.profiles where id = p_user), 'A member')
$$;
-- Pen names are public; views call this as the reader.
revoke all on function public.pen(uuid) from public;
grant execute on function public.pen(uuid) to anon, authenticated;

-- Start a chat with the author of a post (anonymous authors stay anonymous) or with a member.
create or replace function public.request_chat(p_post uuid, p_user uuid, p_text text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); p public.posts; target uuid; anon_post uuid; lbl text; t public.chat_threads; new_id uuid;
begin
  if p_post is not null then
    p := public.open_post(p_post);
    target := p.author_id;
    if p.anonymous then
      anon_post := p.id;
      lbl := 'Anonymous author of “' || left(p.title, 60) || '”';
    end if;
  else
    target := p_user;
  end if;
  if target is null or not exists (select 1 from public.profiles where id = target) then raise exception 'not found'; end if;
  if target = me then raise exception 'That''s you.'; end if;
  lbl := coalesce(lbl, public.pen(target));

  select * into t from public.chat_threads
  where least(requester_id, recipient_id) = least(me, target)
    and greatest(requester_id, recipient_id) = greatest(me, target)
    and coalesce(anon_post_id, '00000000-0000-0000-0000-000000000000'::uuid)
        = coalesce(anon_post, '00000000-0000-0000-0000-000000000000'::uuid);
  if found then
    if t.status in ('requested','accepted') then return t.id; end if;
    if t.status = 'declined' and t.responded_at > now() - interval '30 days' then
      raise exception 'They declined a chat recently. You can ask again 30 days after.';
    end if;
    delete from public.chat_threads where id = t.id;
  end if;

  if (select count(*) from public.chat_threads where requester_id = me and created_at > now() - interval '1 day') >= 5 then
    raise exception 'You can send 5 chat requests a day.';
  end if;
  if char_length(btrim(coalesce(p_text, ''))) < 2 then raise exception 'Add a short note to introduce yourself.'; end if;

  insert into public.chat_threads (requester_id, recipient_id, anon_post_id, recipient_label, suppressed)
  values (me, target, anon_post, lbl,
          exists (select 1 from public.blocks where blocker_id = target and blocked_id = me))
  returning id into new_id;
  insert into public.chat_messages (thread_id, sender_id, body) values (new_id, me, btrim(p_text));
  return new_id;
end; $$;

create or replace function public.respond_chat(p_thread uuid, p_accept boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.chat_threads set status = case when p_accept then 'accepted' else 'declined' end, responded_at = now()
  where id = p_thread and recipient_id = public.require_user() and status = 'requested' and not suppressed;
  if not found then raise exception 'not found'; end if;
end; $$;

create or replace function public.send_message(p_thread uuid, p_text text) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); t public.chat_threads;
begin
  select * into t from public.chat_threads where id = p_thread and me in (requester_id, recipient_id);
  if not found then raise exception 'not found'; end if;
  if t.status <> 'accepted' then raise exception 'This chat isn''t open.'; end if;
  if exists (select 1 from public.blocks where (blocker_id = t.requester_id and blocked_id = t.recipient_id)
                                         or (blocker_id = t.recipient_id and blocked_id = t.requester_id)) then
    raise exception 'This chat isn''t open.';
  end if;
  if (select count(*) from public.chat_messages where sender_id = me and created_at > now() - interval '1 minute') >= 20 then
    raise exception 'Slow down a little.';
  end if;
  insert into public.chat_messages (thread_id, sender_id, body) values (p_thread, me, btrim(p_text));
end; $$;

create or replace function public.end_chat(p_thread uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user();
begin
  update public.chat_threads set status = 'ended', ended_by = me, responded_at = coalesce(responded_at, now())
  where id = p_thread and me in (requester_id, recipient_id);
  if not found then raise exception 'not found'; end if;
end; $$;

create or replace function public.mark_chat_read(p_thread uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user();
begin
  update public.chat_threads
     set requester_read_at = case when requester_id = me then now() else requester_read_at end,
         recipient_read_at = case when recipient_id = me then now() else recipient_read_at end
   where id = p_thread and me in (requester_id, recipient_id);
end; $$;

-- Reporting shares the recent messages with moderators, and nothing else.
create or replace function public.report_chat(p_thread uuid, p_reason text, p_note text) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); t public.chat_threads;
begin
  select * into t from public.chat_threads where id = p_thread and me in (requester_id, recipient_id);
  if not found then raise exception 'not found'; end if;
  insert into public.chat_reports (thread_id, reporter_id, reason, note, snapshot)
  select p_thread, me, p_reason, btrim(coalesce(p_note, '')),
         coalesce(jsonb_agg(jsonb_build_object('from', public.pen(m.sender_id), 'at', m.created_at, 'text', m.body)
                            order by m.created_at), '[]'::jsonb)
  from (select * from public.chat_messages where thread_id = p_thread order by created_at desc limit 50) m;
  update public.chat_threads set status = 'ended', ended_by = me where id = p_thread;
end; $$;

drop view if exists public.my_chats;
create view public.my_chats with (security_invoker = false) as
select t.id, t.status, t.created_at,
  (t.requester_id = auth.uid()) as i_started,
  -- Tells an anonymous author which of their anonymous posts a chat is about.
  case when t.recipient_id = auth.uid() and t.anon_post_id is not null
       then (select title from public.posts where id = t.anon_post_id) end as about_anonymous_post,
  case when t.requester_id = auth.uid() then t.recipient_label else public.pen(t.requester_id) end as other_name,
  lm.body as last_message, lm.created_at as last_at, coalesce(lm.sender_id = auth.uid(), false) as last_is_mine,
  coalesce(lm.created_at > coalesce(case when t.requester_id = auth.uid() then t.requester_read_at else t.recipient_read_at end, 'epoch'::timestamptz)
           and lm.sender_id <> auth.uid(), false) as unread
from public.chat_threads t
left join lateral (select body, created_at, sender_id from public.chat_messages m
                   where m.thread_id = t.id order by created_at desc limit 1) lm on true
where auth.uid() in (t.requester_id, t.recipient_id)
  and not (t.suppressed and t.recipient_id = auth.uid());

drop view if exists public.chat_feed;
create view public.chat_feed with (security_invoker = false) as
select m.id, m.thread_id, m.body, m.created_at, (m.sender_id = auth.uid()) as is_mine
from public.chat_messages m
join public.chat_threads t on t.id = m.thread_id
where auth.uid() in (t.requester_id, t.recipient_id)
  and not (t.suppressed and t.recipient_id = auth.uid());

-- ================================================================ notifications
alter table public.profile_settings add column if not exists notify_edits boolean not null default true;
alter table public.profile_settings add column if not exists notify_comments boolean not null default true;
alter table public.profile_settings add column if not exists notify_messages boolean not null default true;
alter table public.profile_settings add column if not exists notify_daily boolean not null default true;
grant update (notify_edits, notify_comments, notify_messages, notify_daily) on public.profile_settings to authenticated;

create table if not exists public.notifications (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references auth.users (id) on delete cascade,
  actor_id   uuid references auth.users (id) on delete set null,
  kind       text not null,     -- edit, edit_decided, comment, seen, court, chat, moderation
  title      text not null,
  body       text not null default '',
  post_id    uuid references public.posts (id) on delete cascade,
  thread_id  uuid references public.chat_threads (id) on delete cascade,
  created_at timestamptz not null default now(),
  read_at    timestamptz,
  pushed_at  timestamptz
);
create index if not exists notifications_user_idx on public.notifications (user_id, created_at desc);
create index if not exists notifications_push_idx on public.notifications (actor_id) where pushed_at is null;
alter table public.notifications enable row level security;
drop policy if exists "own notifications" on public.notifications;
create policy "own notifications" on public.notifications for select to authenticated using ((select auth.uid()) = user_id);
revoke all on public.notifications from anon, authenticated;
grant select (id, kind, title, body, post_id, thread_id, created_at, read_at) on public.notifications to authenticated;

create or replace function public.mark_notifications_read(p_ids uuid[]) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.notifications set read_at = now()
  where user_id = public.require_user() and read_at is null and (p_ids is null or id = any(p_ids));
end; $$;

-- Adds a notification unless it's to yourself, they blocked you, or they turned that kind off.
create or replace function public.notify(p_user uuid, p_actor uuid, p_kind text, p_title text, p_body text, p_post uuid, p_thread uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare pref boolean;
begin
  if p_user is null or p_user = p_actor then return; end if;
  if p_actor is not null and exists (select 1 from public.blocks where blocker_id = p_user and blocked_id = p_actor) then return; end if;
  select case
           when p_kind in ('edit','edit_decided') then notify_edits
           when p_kind in ('comment','seen','court') then notify_comments
           when p_kind = 'chat' then notify_messages
           else true end
    into pref from public.profile_settings where id = p_user;
  if not coalesce(pref, true) then return; end if;
  insert into public.notifications (user_id, actor_id, kind, title, body, post_id, thread_id)
  values (p_user, p_actor, p_kind, left(p_title, 120), left(coalesce(p_body, ''), 240), p_post, p_thread);
end; $$;
revoke all on function public.notify(uuid, uuid, text, text, text, uuid, uuid) from public, anon, authenticated;

-- How an actor is named to others on a post: anonymous authors stay "The author".
create or replace function public.actor_label(p_actor uuid, p_post public.posts) returns text
language sql stable security definer set search_path = '' as $$
  select case when p_actor = p_post.author_id and p_post.anonymous then 'The author' else public.pen(p_actor) end
$$;
revoke all on function public.actor_label(uuid, public.posts) from public, anon, authenticated;

create or replace function public.on_edit_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare p public.posts;
begin
  select * into p from public.posts where id = new.post_id;
  if tg_op = 'INSERT' then
    perform public.notify(p.author_id, new.author_id, 'edit', 'New proposed edit',
      public.pen(new.author_id) || ' proposed an edit to “' || p.title || '”', p.id, null);
  elsif new.status in ('accepted','declined') and old.status = 'open' then
    perform public.notify(new.author_id, p.author_id, 'edit_decided', 'Your edit was ' || new.status,
      public.actor_label(p.author_id, p) || ' ' || new.status || ' your edit to “' || p.title || '”', p.id, null);
  end if;
  return null;
end; $$;
drop trigger if exists edits_notify on public.edits;
create trigger edits_notify after insert or update of status on public.edits
  for each row execute function public.on_edit_change();

create or replace function public.on_comment_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare p public.posts; who text; edit_author uuid;
begin
  select * into p from public.posts where id = new.post_id;
  who := public.actor_label(new.author_id, p);
  if tg_op = 'INSERT' then
    if new.edit_id is null then
      perform public.notify(p.author_id, new.author_id, 'comment',
        case when new.kind = 'counter' then 'New counterargument' else 'New comment' end,
        who || case when new.kind = 'counter' then ' made the case against “' else ' commented on “' end || p.title || '”',
        p.id, null);
    else
      select author_id into edit_author from public.edits where id = new.edit_id;
      perform public.notify(p.author_id, new.author_id, 'comment', 'New reply about an edit',
        who || ' replied about an edit to “' || p.title || '”', p.id, null);
      if edit_author is distinct from p.author_id then
        perform public.notify(edit_author, new.author_id, 'comment', 'New reply about your edit',
          who || ' replied about your edit to “' || p.title || '”', p.id, null);
      end if;
    end if;
  elsif new.seen_by_author_at is not null and old.seen_by_author_at is null then
    perform public.notify(new.author_id, p.author_id, 'seen', 'The author saw your comment',
      'On “' || p.title || '”', p.id, null);
  end if;
  return null;
end; $$;
drop trigger if exists comments_notify on public.comments;
create trigger comments_notify after insert or update of seen_by_author_at on public.comments
  for each row execute function public.on_comment_change();

create or replace function public.on_court_use() returns trigger
language plpgsql security definer set search_path = '' as $$
declare p public.posts;
begin
  select * into p from public.posts where id = new.post_id;
  perform public.notify(p.author_id, new.reporter_id, 'court', 'Used in court',
    public.pen(new.reporter_id) || ' reported “' || p.title || '” was used in ' || new.court, p.id, null);
  return null;
end; $$;
drop trigger if exists court_uses_notify on public.court_uses;
create trigger court_uses_notify after insert on public.court_uses
  for each row execute function public.on_court_use();

create or replace function public.on_chat_change() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_table_name = 'chat_threads' then
    if tg_op = 'INSERT' and not new.suppressed then
      perform public.notify(new.recipient_id, new.requester_id, 'chat', 'Chat request',
        public.pen(new.requester_id) || ' would like to chat with you', null, new.id);
    elsif tg_op = 'UPDATE' and new.status = 'accepted' and old.status = 'requested' then
      perform public.notify(new.requester_id, new.recipient_id, 'chat', 'Chat accepted',
        new.recipient_label || ' accepted your chat request', null, new.id);
    end if;
  else
    -- A new message: tell the other person, without the message text.
    perform public.notify(
      case when t.requester_id = new.sender_id then t.recipient_id else t.requester_id end,
      new.sender_id, 'chat', 'New message',
      case when t.requester_id = new.sender_id then public.pen(new.sender_id) else t.recipient_label end || ' sent you a message',
      null, new.thread_id)
    from public.chat_threads t
    where t.id = new.thread_id and t.status = 'accepted';
  end if;
  return null;
end; $$;
drop trigger if exists chat_threads_notify on public.chat_threads;
create trigger chat_threads_notify after insert or update of status on public.chat_threads
  for each row execute function public.on_chat_change();
drop trigger if exists chat_messages_notify on public.chat_messages;
create trigger chat_messages_notify after insert on public.chat_messages
  for each row execute function public.on_chat_change();

-- ================================================================ push notification devices
create table if not exists public.device_tokens (
  token      text primary key,
  user_id    uuid not null references auth.users (id) on delete cascade,
  env        text not null default 'production' check (env in ('production','sandbox')),
  updated_at timestamptz not null default now()
);
alter table public.device_tokens enable row level security;
revoke all on public.device_tokens from anon, authenticated;

create or replace function public.register_device(p_token text, p_env text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.device_tokens (token, user_id, env) values (p_token, public.require_user(), p_env)
  on conflict (token) do update set user_id = excluded.user_id, env = excluded.env, updated_at = now();
end; $$;

create or replace function public.unregister_device(p_token text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.device_tokens where token = p_token and user_id = auth.uid();
end; $$;

-- ================================================================ argument of the day
-- One well-received, finished, published post per day, the same for everyone.
create or replace function public.argument_of_the_day() returns uuid
language sql stable security definer set search_path = '' as $$
  select id from (
    select p.id, (select count(*) from public.votes v where v.post_id = p.id and v.sound) as sound
    from public.posts p
    where not p.hidden and not p.unpublished and not p.in_progress
    order by sound desc, p.created_at desc
    limit 30
  ) top
  order by md5(top.id::text || (now() at time zone 'America/New_York')::date::text)
  limit 1
$$;
revoke all on function public.argument_of_the_day() from public;
grant execute on function public.argument_of_the_day() to anon, authenticated;

-- ================================================================ flags and moderation, extended
alter table public.flags add column if not exists court_use_id uuid references public.court_uses (id) on delete cascade;
alter table public.flags drop constraint if exists flags_one_target;
alter table public.flags add constraint flags_one_target check (num_nonnulls(post_id, comment_id, edit_id, court_use_id) = 1);

create or replace function public.flag_content(p_kind text, p_id uuid, p_reason text, p_note text)
returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); owner uuid; open_flags int;
begin
  if p_kind = 'post' then
    select author_id into owner from public.posts where id = p_id and not hidden and not unpublished;
  elsif p_kind = 'comment' then
    select author_id into owner from public.comments where id = p_id and not hidden;
  elsif p_kind = 'edit' then
    select author_id into owner from public.edits where id = p_id and not hidden;
  elsif p_kind = 'court_use' then
    select reporter_id into owner from public.court_uses where id = p_id and not hidden;
  else
    raise exception 'not found';
  end if;
  if owner is null then raise exception 'not found'; end if;
  if owner = me then raise exception 'You can''t flag your own writing.'; end if;
  if exists (select 1 from public.flags where user_id = me and resolved_at is null
             and (post_id = p_id or comment_id = p_id or edit_id = p_id or court_use_id = p_id)) then
    raise exception 'You already flagged this.';
  end if;

  insert into public.flags (user_id, post_id, comment_id, edit_id, court_use_id, reason, note)
  values (me,
          case when p_kind = 'post' then p_id end,
          case when p_kind = 'comment' then p_id end,
          case when p_kind = 'edit' then p_id end,
          case when p_kind = 'court_use' then p_id end,
          p_reason, btrim(coalesce(p_note, '')));

  select count(*) into open_flags from public.flags
  where resolved_at is null and (post_id = p_id or comment_id = p_id or edit_id = p_id or court_use_id = p_id);

  if open_flags >= 3 then
    if p_kind = 'post' then update public.posts set hidden = true where id = p_id;
    elsif p_kind = 'comment' then update public.comments set hidden = true where id = p_id;
    elsif p_kind = 'edit' then update public.edits set hidden = true where id = p_id;
    else update public.court_uses set hidden = true where id = p_id;
    end if;
  end if;
end; $$;

create or replace function public.moderate(p_kind text, p_id uuid, p_action text, p_reason text, p_note text)
returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); hide boolean; msg text; owner uuid; post uuid; noun text;
begin
  if not public.is_moderator() then raise exception 'Moderators only.'; end if;
  if p_action not in ('keep','hide','restore') then raise exception 'unknown action'; end if;
  hide := (p_action = 'hide');
  msg := case when hide then coalesce(concat_ws(': ', nullif(btrim(coalesce(p_reason, '')), ''), nullif(btrim(coalesce(p_note, '')), '')), '') else '' end;

  if p_kind = 'post' then
    update public.posts set hidden = hide, mod_note = msg, moderated_at = now() where id = p_id
      returning author_id, id into owner, post;
    noun := 'post';
  elsif p_kind = 'comment' then
    update public.comments set hidden = hide, mod_note = msg, moderated_at = now() where id = p_id
      returning author_id, post_id into owner, post;
    noun := 'comment';
  elsif p_kind = 'edit' then
    update public.edits set hidden = hide, mod_note = msg, moderated_at = now() where id = p_id
      returning author_id, post_id into owner, post;
    noun := 'proposed edit';
  elsif p_kind = 'court_use' then
    update public.court_uses set hidden = hide, mod_note = msg, moderated_at = now() where id = p_id
      returning reporter_id, post_id into owner, post;
    noun := 'court report';
  elsif p_kind = 'chat' then
    if hide then update public.chat_threads set status = 'ended', ended_by = me where id = p_id; end if;
    update public.chat_reports set resolved_at = now() where thread_id = p_id and resolved_at is null;
    insert into public.mod_actions (moderator_id, target_kind, target_id, action, reason, note)
    values (me, 'post', p_id, p_action, 'chat: ' || coalesce(p_reason, ''), coalesce(p_note, ''));
    return;
  else
    raise exception 'not found';
  end if;
  if owner is null then raise exception 'not found'; end if;

  update public.flags set resolved_at = now()
  where resolved_at is null and (post_id = p_id or comment_id = p_id or edit_id = p_id or court_use_id = p_id);

  insert into public.mod_actions (moderator_id, target_kind, target_id, action, reason, note)
  values (me, case when p_kind = 'court_use' then 'post' else p_kind end, p_id, p_action, coalesce(p_reason, ''), coalesce(p_note, ''));

  if hide then
    perform public.notify(owner, me, 'moderation', 'A moderator hid your ' || noun,
      coalesce(nullif(msg, ''), 'See the community guidelines.'), post, null);
  elsif p_action = 'restore' then
    perform public.notify(owner, me, 'moderation', 'Your ' || noun || ' is back', 'A moderator restored it.', post, null);
  end if;
end; $$;

-- ================================================================ function permissions
do $$
declare f text;
begin
  foreach f in array array[
    'mark_comment_seen(uuid,boolean)', 'send_feedback(text,text,text)', 'mark_feedback_handled(uuid)',
    'add_court_use(uuid,text,text,text,text,boolean)', 'delete_court_use(uuid)',
    'request_chat(uuid,uuid,text)', 'respond_chat(uuid,boolean)', 'send_message(uuid,text)', 'end_chat(uuid)',
    'mark_chat_read(uuid)', 'report_chat(uuid,text,text)', 'mark_notifications_read(uuid[])',
    'register_device(text,text)', 'unregister_device(text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
revoke all on function public.on_edit_change() from public, anon, authenticated;
revoke all on function public.on_comment_change() from public, anon, authenticated;
revoke all on function public.on_court_use() from public, anon, authenticated;
revoke all on function public.on_chat_change() from public, anon, authenticated;

-- ================================================================ views (rebuilt with the new columns and rules)
drop view if exists public.library;
create view public.library with (security_invoker = false) as
select
  p.id, p.kind, p.title, p.category, p.jurisdiction_level, p.jurisdiction_place,
  p.law_type, p.law_name, p.thesis, p.body, p.citations,
  p.ai_assisted, p.author_attests, p.anonymous, p.single_subject, p.version,
  p.created_at, p.updated_at, p.hidden, p.pinned_counter_id, p.in_progress, p.unpublished,
  case when p.anonymous then null else p.author_id end as author_id,
  case when p.anonymous then null else pr.pen_name end as author_name,
  case when p.anonymous then null else pr.role end as author_role,
  coalesce(p.author_id = auth.uid(), false) as is_mine,
  case when p.author_id = auth.uid() or public.is_moderator() then p.mod_note else '' end as mod_note,
  coalesce(t.sound_count, 0)::int   as sound_count,
  coalesce(t.unsound_count, 0)::int as unsound_count,
  mv.sound as my_vote,
  coalesce(c.comment_count, 0)::int  as comment_count,
  coalesce(c.counter_count, 0)::int  as counter_count,
  coalesce(e.open_edits, 0)::int     as open_edit_count,
  coalesce(e.accepted_edits, 0)::int as accepted_edit_count,
  exists (select 1 from public.flags f where f.post_id = p.id and f.user_id = auth.uid() and f.resolved_at is null) as my_flagged,
  -- Only the author (and moderators) see how many people opened it.
  case when p.author_id = auth.uid() or public.is_moderator()
       then (select count(*) from public.post_views pv where pv.post_id = p.id)::int end as view_count,
  (select count(*) from public.court_uses cu where cu.post_id = p.id and not cu.hidden)::int as court_use_count
from public.posts p
left join public.profiles pr on pr.id = p.author_id
left join lateral (
  select count(*) filter (where v.sound) as sound_count,
         count(*) filter (where not v.sound) as unsound_count
  from public.votes v where v.post_id = p.id
) t on true
left join public.votes mv on mv.post_id = p.id and mv.user_id = auth.uid()
left join lateral (
  select count(*) filter (where cm.kind = 'comment' and cm.edit_id is null) as comment_count,
         count(*) filter (where cm.kind = 'counter') as counter_count
  from public.comments cm where cm.post_id = p.id and not cm.hidden
) c on true
left join lateral (
  select count(*) filter (where ed.status = 'open' and not ed.hidden) as open_edits,
         count(*) filter (where ed.status = 'accepted') as accepted_edits
  from public.edits ed where ed.post_id = p.id
) e on true
where public.can_see_post(p.author_id, p.hidden, p.unpublished)
  and not public.i_blocked(p.author_id);

drop view if exists public.post_comments;
create view public.post_comments with (security_invoker = false) as
select
  cm.id, cm.post_id, cm.edit_id, cm.kind, cm.body, cm.ai_assisted, cm.created_at, cm.hidden,
  (cm.seen_by_author_at is not null) as seen_by_author,
  case when cm.author_id = auth.uid() or public.is_moderator() then cm.mod_note else '' end as mod_note,
  (cm.author_id = p.author_id) as by_post_author,
  case when cm.author_id = p.author_id and p.anonymous then null else pr.pen_name end as author_name,
  case when cm.author_id = p.author_id and p.anonymous then null else pr.role end as author_role,
  coalesce(cm.author_id = auth.uid(), false) as is_mine,
  exists (select 1 from public.flags f where f.comment_id = cm.id and f.user_id = auth.uid() and f.resolved_at is null) as my_flagged
from public.comments cm
join public.posts p on p.id = cm.post_id
left join public.profiles pr on pr.id = cm.author_id
where public.can_see_post(p.author_id, p.hidden, p.unpublished)
  and (not cm.hidden or cm.author_id = auth.uid() or public.is_moderator())
  and not public.i_blocked(cm.author_id);

drop view if exists public.post_edits;
create view public.post_edits with (security_invoker = false) as
select
  ed.id, ed.post_id, ed.base_version, ed.body, ed.note, ed.ai_assisted, ed.status,
  ed.created_at, ed.decided_at, ed.hidden,
  case when ed.author_id = auth.uid() or public.is_moderator() then ed.mod_note else '' end as mod_note,
  pr.pen_name as author_name, pr.role as author_role,
  coalesce(ed.author_id = auth.uid(), false) as is_mine,
  coalesce(p.author_id = auth.uid(), false)  as on_my_post,
  p.title as post_title, p.version as post_version, p.body as post_body,
  coalesce(tc.n, 0)::int as talk_count,
  exists (select 1 from public.flags f where f.edit_id = ed.id and f.user_id = auth.uid() and f.resolved_at is null) as my_flagged
from public.edits ed
join public.posts p on p.id = ed.post_id
left join public.profiles pr on pr.id = ed.author_id
left join lateral (select count(*) as n from public.comments cm where cm.edit_id = ed.id and not cm.hidden) tc on true
where public.can_see_post(p.author_id, p.hidden, p.unpublished)
  and (not ed.hidden or ed.author_id = auth.uid() or public.is_moderator())
  and not public.i_blocked(ed.author_id);

drop view if exists public.post_history;
create view public.post_history with (security_invoker = false) as
select
  v.post_id, v.version, v.title, v.thesis, v.body, v.citations, v.replaced_at, v.edit_id,
  epr.pen_name as replaced_by_edit_author
from public.post_versions v
join public.posts p on p.id = v.post_id
left join public.edits ed on ed.id = v.edit_id
left join public.profiles epr on epr.id = ed.author_id
where public.can_see_post(p.author_id, p.hidden, p.unpublished);

drop view if exists public.post_court_uses;
create view public.post_court_uses with (security_invoker = false) as
select cu.id, cu.post_id, cu.court, cu.decided, cu.result, cu.docket_url, cu.created_at, cu.hidden,
  public.pen(cu.reporter_id) as reporter_name,
  coalesce(cu.reporter_id = auth.uid(), false) as is_mine,
  exists (select 1 from public.flags f where f.court_use_id = cu.id and f.user_id = auth.uid() and f.resolved_at is null) as my_flagged
from public.court_uses cu
join public.posts p on p.id = cu.post_id
where public.can_see_post(p.author_id, p.hidden, p.unpublished)
  and (not cu.hidden or cu.reporter_id = auth.uid() or public.is_moderator())
  and not public.i_blocked(cu.reporter_id);

drop view if exists public.review_queue;
create view public.review_queue with (security_invoker = false) as
select * from (
  select 'post'::text as kind, p.id, p.id as post_id, p.title as title, left(p.body, 400) as excerpt,
         pr.pen_name as author_name, p.anonymous, p.hidden, p.mod_note,
         coalesce(f.n, 0)::int as flag_count, coalesce(f.reasons, '{}') as reasons, coalesce(f.notes, '{}') as notes,
         (p.hidden and p.moderated_at is not null and p.updated_at > p.moderated_at) as revised_since_hidden,
         coalesce(f.latest, p.updated_at) as latest
  from public.posts p
  left join public.profiles pr on pr.id = p.author_id
  left join lateral (select count(*) as n, array_agg(distinct fl.reason) as reasons,
                            array_remove(array_agg(nullif(fl.note, '')), null) as notes, max(fl.created_at) as latest
                     from public.flags fl where fl.post_id = p.id and fl.resolved_at is null) f on true
  where coalesce(f.n, 0) > 0 or (p.hidden and p.moderated_at is not null and p.updated_at > p.moderated_at)
  union all
  select 'comment', c.id, c.post_id, p.title, left(c.body, 400), pr.pen_name, false, c.hidden, c.mod_note,
         f.n::int, f.reasons, f.notes, false, f.latest
  from public.comments c
  join public.posts p on p.id = c.post_id
  left join public.profiles pr on pr.id = c.author_id
  join lateral (select count(*) as n, array_agg(distinct fl.reason) as reasons,
                       array_remove(array_agg(nullif(fl.note, '')), null) as notes, max(fl.created_at) as latest
                from public.flags fl where fl.comment_id = c.id and fl.resolved_at is null) f on f.n > 0
  union all
  select 'edit', e.id, e.post_id, p.title, left(coalesce(nullif(e.note, ''), e.body), 400), pr.pen_name, false, e.hidden, e.mod_note,
         f.n::int, f.reasons, f.notes, false, f.latest
  from public.edits e
  join public.posts p on p.id = e.post_id
  left join public.profiles pr on pr.id = e.author_id
  join lateral (select count(*) as n, array_agg(distinct fl.reason) as reasons,
                       array_remove(array_agg(nullif(fl.note, '')), null) as notes, max(fl.created_at) as latest
                from public.flags fl where fl.edit_id = e.id and fl.resolved_at is null) f on f.n > 0
  union all
  select 'court_use', c.id, c.post_id, p.title, c.court || ' (' || c.result || '): ' || c.docket_url, pr.pen_name, false, c.hidden, c.mod_note,
         f.n::int, f.reasons, f.notes, false, f.latest
  from public.court_uses c
  join public.posts p on p.id = c.post_id
  left join public.profiles pr on pr.id = c.reporter_id
  join lateral (select count(*) as n, array_agg(distinct fl.reason) as reasons,
                       array_remove(array_agg(nullif(fl.note, '')), null) as notes, max(fl.created_at) as latest
                from public.flags fl where fl.court_use_id = c.id and fl.resolved_at is null) f on f.n > 0
  union all
  -- Reported private chats: only the reported messages are shown.
  select 'chat', t.id, coalesce(t.anon_post_id, t.id), 'Reported private chat',
         left((select string_agg((s->>'from') || ': ' || (s->>'text'), E'\n' order by (s->>'at'))
               from jsonb_array_elements(r.snapshot) s), 1500),
         public.pen(t.requester_id) || ' and ' || public.pen(t.recipient_id), false, t.status = 'ended', '',
         r.n::int, r.reasons, r.notes, false, r.latest
  from public.chat_threads t
  join lateral (select count(*) as n, array_agg(distinct cr.reason) as reasons,
                       array_remove(array_agg(nullif(cr.note, '')), null) as notes, max(cr.created_at) as latest,
                       (array_agg(cr.snapshot order by cr.created_at desc))[1] as snapshot
                from public.chat_reports cr where cr.thread_id = t.id and cr.resolved_at is null) r on r.n > 0
) q
where public.is_moderator();

revoke all on public.library, public.post_comments, public.post_edits, public.post_history, public.post_court_uses,
  public.review_queue, public.my_chats, public.chat_feed, public.feedback_inbox from anon, authenticated;
grant select on public.library, public.post_comments, public.post_edits, public.post_history, public.post_court_uses
  to anon, authenticated;
grant select on public.review_queue, public.my_chats, public.chat_feed, public.feedback_inbox to authenticated;

-- ================================================================
-- 0006_connectors.sql
-- ================================================================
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

-- ================================================================
-- 0007_markups.sql
-- ================================================================
-- LOKI Alpha 1: private markups replace public discussion; anonymous handles; new roles.
-- Public discussion, counterarguments, proposed edits and private chat are switched off in
-- the app for now. Their tables and data are kept. Safe to re-run.

-- ================================================================ roles
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check check (role in (
  'Attorney','Law student','Law professor','Paralegal','Researcher','Interested citizen',
  'Jailhouse lawyer','Self-represented (pro se)','Lay advocate'));

-- ================================================================ handles
-- A fresh, unused "Amicus 1234" (amicus: friend of the court).
create or replace function public.suggest_handle() returns text
language plpgsql volatile security definer set search_path = '' as $$
declare h text; tries int := 0;
begin
  loop
    h := 'Amicus ' || lpad((floor(random() * 10000))::int::text, 4, '0');
    exit when not exists (select 1 from public.profiles where pen_name = h) or tries > 50;
    tries := tries + 1;
  end loop;
  if tries > 50 then h := 'Amicus ' || (floor(random() * 900000) + 100000)::int::text; end if;
  return h;
end; $$;
revoke all on function public.suggest_handle() from public, anon;
grant execute on function public.suggest_handle() to authenticated;

-- ================================================================ markups
create table if not exists public.markups (
  id           uuid primary key default gen_random_uuid(),
  post_id      uuid not null references public.posts (id) on delete cascade,
  reviewer_id  uuid not null references auth.users (id) on delete cascade,
  post_version integer not null,
  anchor_text  text check (anchor_text is null or char_length(anchor_text) <= 2000),  -- the sentence; null = overall note
  anchor_index integer,
  note         text not null default '' check (char_length(note) <= 4000),
  suggestion   text check (suggestion is null or char_length(suggestion) <= 2000),    -- replacement for the sentence
  status       text not null default 'open' check (status in ('open','accepted','dismissed')),
  created_at   timestamptz not null default now(),
  decided_at   timestamptz,
  check (char_length(btrim(note)) > 0 or suggestion is not null)
);
create index if not exists markups_post_idx on public.markups (post_id);
create index if not exists markups_reviewer_idx on public.markups (reviewer_id);
alter table public.markups enable row level security;
revoke all on public.markups from anon, authenticated;

-- What an author calls a reviewer: stable for that author, meaningless to anyone else.
create or replace function public.reviewer_code(p_author uuid, p_reviewer uuid) returns text
language sql immutable set search_path = '' as $$
  select 'Reviewer ' || upper(substr(md5(p_author::text || ':' || p_reviewer::text), 1, 4))
$$;
revoke all on function public.reviewer_code(uuid, uuid) from public;
grant execute on function public.reviewer_code(uuid, uuid) to anon, authenticated;

create or replace function public.add_markup(p_post uuid, p_anchor text, p_index integer, p_note text, p_suggestion text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); p public.posts; new_id uuid;
begin
  p := public.open_post(p_post);
  if p.author_id = me then raise exception 'To change your own post, revise it.'; end if;
  if (select count(*) from public.markups where reviewer_id = me and created_at > now() - interval '1 day') >= 100 then
    raise exception 'That''s the limit for today.';
  end if;
  if exists (select 1 from public.blocks where blocker_id = p.author_id and blocked_id = me) then
    return null;   -- the author blocked this reviewer; quietly drop it
  end if;
  insert into public.markups (post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion)
  values (p_post, me, p.version, nullif(btrim(coalesce(p_anchor, '')), ''), p_index,
          btrim(coalesce(p_note, '')), nullif(btrim(coalesce(p_suggestion, '')), ''))
  returning id into new_id;
  return new_id;
end; $$;

create or replace function public.delete_markup(p_markup uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.markups where id = p_markup and reviewer_id = public.require_user() and status = 'open';
end; $$;

-- The author accepts a suggested sentence: it replaces that sentence in the text.
create or replace function public.accept_markup(p_markup uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); m public.markups; p public.posts; pos int;
begin
  select * into m from public.markups where id = p_markup for update;
  if not found or m.status <> 'open' then raise exception 'This markup is no longer open.'; end if;
  select * into p from public.posts where id = m.post_id for update;
  if p.author_id <> me then raise exception 'Only the author can accept markups.'; end if;
  if m.suggestion is not null then
    if m.anchor_text is null then raise exception 'There''s no sentence to replace.'; end if;
    pos := strpos(p.body, m.anchor_text);
    if pos = 0 then raise exception 'That sentence has changed since this markup was made.'; end if;
    update public.posts
       set body = overlay(p.body placing m.suggestion from pos for char_length(m.anchor_text))
     where id = p.id;
  end if;
  update public.markups set status = 'accepted', decided_at = now() where id = m.id;
end; $$;

create or replace function public.dismiss_markup(p_markup uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.markups mk set status = 'dismissed', decided_at = now()
  from public.posts p
  where mk.id = p_markup and p.id = mk.post_id and p.author_id = public.require_user() and mk.status = 'open';
end; $$;

-- Block a reviewer by their markup, without learning who they are.
create or replace function public.block_reviewer(p_markup uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); who uuid;
begin
  select mk.reviewer_id into who from public.markups mk join public.posts p on p.id = mk.post_id
  where mk.id = p_markup and p.author_id = me;
  if who is null then raise exception 'not found'; end if;
  insert into public.blocks (blocker_id, blocked_id, label)
  values (me, who, public.reviewer_code(me, who))
  on conflict (blocker_id, blocked_id) do nothing;
end; $$;

do $$
declare f text;
begin
  foreach f in array array['add_markup(uuid,text,integer,text,text)', 'delete_markup(uuid)', 'accept_markup(uuid)',
                           'dismiss_markup(uuid)', 'block_reviewer(uuid)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;

-- Markups on my posts (reviewers stay anonymous), and markups I wrote.
drop view if exists public.markups_on_mine;
create view public.markups_on_mine with (security_invoker = false) as
select mk.id, mk.post_id, p.title as post_title, p.version as post_version_now, mk.post_version,
       public.reviewer_code(p.author_id, mk.reviewer_id) as reviewer,
       mk.anchor_text, mk.anchor_index, mk.note, mk.suggestion, mk.status, mk.created_at
from public.markups mk
join public.posts p on p.id = mk.post_id
where p.author_id = auth.uid() and not public.i_blocked(mk.reviewer_id);

drop view if exists public.my_markups;
create view public.my_markups with (security_invoker = false) as
select mk.id, mk.post_id, p.title as post_title, mk.post_version, mk.anchor_text, mk.anchor_index,
       mk.note, mk.suggestion, mk.status, mk.created_at
from public.markups mk
join public.posts p on p.id = mk.post_id
where mk.reviewer_id = auth.uid();

revoke all on public.markups_on_mine, public.my_markups from anon, authenticated;
grant select on public.markups_on_mine, public.my_markups to authenticated;

-- ================================================================ notifications for markups
create or replace function public.on_markup_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare p public.posts;
begin
  select * into p from public.posts where id = new.post_id;
  if tg_op = 'INSERT' then
    perform public.notify(p.author_id, new.reviewer_id, 'markup', 'New markup',
      public.reviewer_code(p.author_id, new.reviewer_id) || ' marked up “' || p.title || '”', p.id, null);
  elsif new.status = 'accepted' and old.status = 'open' and new.suggestion is not null then
    perform public.notify(new.reviewer_id, p.author_id, 'markup', 'Your suggestion was accepted',
      'The author used it in “' || p.title || '”', p.id, null);
  end if;
  return null;
end; $$;
revoke all on function public.on_markup_change() from public, anon, authenticated;
drop trigger if exists markups_notify on public.markups;
create trigger markups_notify after insert or update of status on public.markups
  for each row execute function public.on_markup_change();

-- Markup notifications follow the "Comments and markups" setting.
create or replace function public.notify(p_user uuid, p_actor uuid, p_kind text, p_title text, p_body text, p_post uuid, p_thread uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare pref boolean;
begin
  if p_user is null or p_user = p_actor then return; end if;
  if p_actor is not null and exists (select 1 from public.blocks where blocker_id = p_user and blocked_id = p_actor) then return; end if;
  select case
           when p_kind in ('edit','edit_decided') then notify_edits
           when p_kind in ('comment','seen','court','markup') then notify_comments
           when p_kind = 'chat' then notify_messages
           else true end
    into pref from public.profile_settings where id = p_user;
  if not coalesce(pref, true) then return; end if;
  insert into public.notifications (user_id, actor_id, kind, title, body, post_id, thread_id)
  values (p_user, p_actor, p_kind, left(p_title, 120), left(coalesce(p_body, ''), 240), p_post, p_thread);
end; $$;
revoke all on function public.notify(uuid, uuid, text, text, text, uuid, uuid) from public, anon, authenticated;

-- Markups count toward "Most refined": add to the library view's counts.
drop view if exists public.library;
create view public.library with (security_invoker = false) as
select
  p.id, p.kind, p.title, p.category, p.jurisdiction_level, p.jurisdiction_place,
  p.law_type, p.law_name, p.thesis, p.body, p.citations,
  p.ai_assisted, p.author_attests, p.anonymous, p.single_subject, p.version,
  p.created_at, p.updated_at, p.hidden, p.pinned_counter_id, p.in_progress, p.unpublished,
  case when p.anonymous then null else p.author_id end as author_id,
  case when p.anonymous then null else pr.pen_name end as author_name,
  case when p.anonymous then null else pr.role end as author_role,
  coalesce(p.author_id = auth.uid(), false) as is_mine,
  case when p.author_id = auth.uid() or public.is_moderator() then p.mod_note else '' end as mod_note,
  coalesce(t.sound_count, 0)::int   as sound_count,
  coalesce(t.unsound_count, 0)::int as unsound_count,
  mv.sound as my_vote,
  coalesce(c.comment_count, 0)::int  as comment_count,
  coalesce(c.counter_count, 0)::int  as counter_count,
  coalesce(e.open_edits, 0)::int     as open_edit_count,
  coalesce(e.accepted_edits, 0)::int as accepted_edit_count,
  exists (select 1 from public.flags f where f.post_id = p.id and f.user_id = auth.uid() and f.resolved_at is null) as my_flagged,
  -- Only the author (and moderators) see how many people opened it.
  case when p.author_id = auth.uid() or public.is_moderator()
       then (select count(*) from public.post_views pv where pv.post_id = p.id)::int end as view_count,
  (select count(*) from public.court_uses cu where cu.post_id = p.id and not cu.hidden)::int as court_use_count,
  (select count(*) from public.markups mk where mk.post_id = p.id and mk.status = 'accepted')::int as accepted_markup_count,
  case when p.author_id = auth.uid()
       then (select count(*) from public.markups mk where mk.post_id = p.id and mk.status = 'open'
             and not public.i_blocked(mk.reviewer_id))::int end as open_markup_count
from public.posts p
left join public.profiles pr on pr.id = p.author_id
left join lateral (
  select count(*) filter (where v.sound) as sound_count,
         count(*) filter (where not v.sound) as unsound_count
  from public.votes v where v.post_id = p.id
) t on true
left join public.votes mv on mv.post_id = p.id and mv.user_id = auth.uid()
left join lateral (
  select count(*) filter (where cm.kind = 'comment' and cm.edit_id is null) as comment_count,
         count(*) filter (where cm.kind = 'counter') as counter_count
  from public.comments cm where cm.post_id = p.id and not cm.hidden
) c on true
left join lateral (
  select count(*) filter (where ed.status = 'open' and not ed.hidden) as open_edits,
         count(*) filter (where ed.status = 'accepted') as accepted_edits
  from public.edits ed where ed.post_id = p.id
) e on true
where public.can_see_post(p.author_id, p.hidden, p.unpublished)
  and not public.i_blocked(p.author_id);

revoke all on public.library from anon, authenticated;
grant select on public.library to anon, authenticated;

-- ================================================================
-- 0008_not_sure.sql
-- ================================================================
-- LOKI Alpha 1: allow "Not sure" as a jurisdiction level. Safe to re-run.
alter table public.posts drop constraint if exists posts_jurisdiction_level_check;
alter table public.posts add constraint posts_jurisdiction_level_check
  check (jurisdiction_level in ('Federal','State','Local','Tribal','Multiple','Not sure'));

-- ================================================================
-- 0009_vote_integrity.sql
-- ================================================================
-- LOKI Alpha 1: protecting the ratings from fake accounts. Safe to re-run.
--   1. Votes count toward tiers only from accounts at least 7 days old whose iPhone passed
--      Apple's DeviceCheck (one voting account per device). Other votes are kept, not counted.
--   2. At most 50 votes a day per person.
--   3. A sudden wave of votes, mostly from newer accounts, pauses a post's tier and sends it
--      to the moderator.

create table if not exists public.voter_status (
  user_id            uuid primary key references auth.users (id) on delete cascade,
  device_verified_at timestamptz,
  device_refused_at  timestamptz          -- another account on this device already votes
);
alter table public.voter_status enable row level security;
revoke all on public.voter_status from anon, authenticated;   -- written only by the "device" function

alter table public.posts add column if not exists tier_paused_at timestamptz;
alter table public.posts add column if not exists burst_reviewed_at timestamptz;

-- Does this person's vote count toward tiers?
create or replace function public.counted_voter(p_user uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from auth.users u join public.voter_status s on s.user_id = u.id
    where u.id = p_user and u.created_at <= now() - interval '7 days' and s.device_verified_at is not null)
$$;
revoke all on function public.counted_voter(uuid) from public;
grant execute on function public.counted_voter(uuid) to anon, authenticated;

-- For the app: is my vote counting yet, and if not, why?
create or replace function public.my_voter_status() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'counted', public.counted_voter(auth.uid()),
    'days_left', greatest(0, ceil(extract(epoch from (u.created_at + interval '7 days' - now())) / 86400))::int,
    'device_verified', coalesce(s.device_verified_at is not null, false),
    'device_refused', coalesce(s.device_refused_at is not null and s.device_verified_at is null, false))
  from auth.users u left join public.voter_status s on s.user_id = u.id
  where u.id = auth.uid()
$$;
revoke all on function public.my_voter_status() from public, anon;
grant execute on function public.my_voter_status() to authenticated;

-- Voting, now with a daily limit.
create or replace function public.cast_vote(p_post uuid, p_sound boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare p public.posts;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  if p_sound is null then raise exception 'choose sound or not sound'; end if;
  p := public.open_post(p_post);
  if p.author_id = auth.uid() then raise exception 'You can''t vote on your own post.'; end if;
  if (select count(*) from public.votes where user_id = auth.uid() and created_at > now() - interval '1 day') >= 50 then
    raise exception 'That''s 50 votes today. You can vote again tomorrow.';
  end if;
  insert into public.votes (user_id, post_id, sound) values (auth.uid(), p_post, p_sound)
  on conflict (user_id, post_id) do update set sound = excluded.sound, created_at = now();
end; $$;

-- Burst alert: 10+ votes on one post within an hour, with 70%+ from accounts under 30 days old.
create or replace function public.on_vote_burst() returns trigger
language plpgsql security definer set search_path = '' as $$
declare total int; fresh int; p public.posts;
begin
  select * into p from public.posts where id = new.post_id;
  if p.tier_paused_at is not null or (p.burst_reviewed_at is not null and p.burst_reviewed_at > now() - interval '1 day') then
    return null;
  end if;
  select count(*), count(*) filter (where u.created_at > now() - interval '30 days')
    into total, fresh
  from public.votes v join auth.users u on u.id = v.user_id
  where v.post_id = new.post_id and v.created_at > now() - interval '1 hour';
  if total >= 10 and fresh >= 0.7 * total then
    update public.posts set tier_paused_at = now() where id = new.post_id;
  end if;
  return null;
end; $$;
revoke all on function public.on_vote_burst() from public, anon, authenticated;
drop trigger if exists votes_burst on public.votes;
create trigger votes_burst after insert or update on public.votes
  for each row execute function public.on_vote_burst();

-- Moderator decisions on a paused tier: "keep" resumes it; "hide" removes the past day's
-- votes from accounts under 30 days old, then resumes it.
create or replace function public.review_votes(p_post uuid, p_remove boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_moderator() then raise exception 'Moderators only.'; end if;
  if p_remove then
    delete from public.votes v using auth.users u
    where v.post_id = p_post and u.id = v.user_id
      and v.created_at > now() - interval '1 day' and u.created_at > now() - interval '30 days';
  end if;
  update public.posts set tier_paused_at = null, burst_reviewed_at = now() where id = p_post;
  insert into public.mod_actions (moderator_id, target_kind, target_id, action, reason)
  values (auth.uid(), 'post', p_post, case when p_remove then 'hide' else 'keep' end, 'vote review');
end; $$;
revoke all on function public.review_votes(uuid, boolean) from public, anon;
grant execute on function public.review_votes(uuid, boolean) to authenticated;

drop view if exists public.library;
create view public.library with (security_invoker = false) as
select
  p.id, p.kind, p.title, p.category, p.jurisdiction_level, p.jurisdiction_place,
  p.law_type, p.law_name, p.thesis, p.body, p.citations,
  p.ai_assisted, p.author_attests, p.anonymous, p.single_subject, p.version,
  p.created_at, p.updated_at, p.hidden, p.pinned_counter_id, p.in_progress, p.unpublished,
  case when p.anonymous then null else p.author_id end as author_id,
  case when p.anonymous then null else pr.pen_name end as author_name,
  case when p.anonymous then null else pr.role end as author_role,
  coalesce(p.author_id = auth.uid(), false) as is_mine,
  case when p.author_id = auth.uid() or public.is_moderator() then p.mod_note else '' end as mod_note,
  coalesce(t.sound_count, 0)::int   as sound_count,
  coalesce(t.unsound_count, 0)::int as unsound_count,
  coalesce(t.waiting_count, 0)::int as waiting_vote_count,
  (p.tier_paused_at is not null) as tier_paused,
  mv.sound as my_vote,
  coalesce(c.comment_count, 0)::int  as comment_count,
  coalesce(c.counter_count, 0)::int  as counter_count,
  coalesce(e.open_edits, 0)::int     as open_edit_count,
  coalesce(e.accepted_edits, 0)::int as accepted_edit_count,
  exists (select 1 from public.flags f where f.post_id = p.id and f.user_id = auth.uid() and f.resolved_at is null) as my_flagged,
  -- Only the author (and moderators) see how many people opened it.
  case when p.author_id = auth.uid() or public.is_moderator()
       then (select count(*) from public.post_views pv where pv.post_id = p.id)::int end as view_count,
  (select count(*) from public.court_uses cu where cu.post_id = p.id and not cu.hidden)::int as court_use_count,
  (select count(*) from public.markups mk where mk.post_id = p.id and mk.status = 'accepted')::int as accepted_markup_count,
  case when p.author_id = auth.uid()
       then (select count(*) from public.markups mk where mk.post_id = p.id and mk.status = 'open'
             and not public.i_blocked(mk.reviewer_id))::int end as open_markup_count
from public.posts p
left join public.profiles pr on pr.id = p.author_id
left join lateral (
  -- Only votes that count toward tiers (see counted_voter); the rest wait.
  select count(*) filter (where v.sound and public.counted_voter(v.user_id)) as sound_count,
         count(*) filter (where not v.sound and public.counted_voter(v.user_id)) as unsound_count,
         count(*) filter (where not public.counted_voter(v.user_id)) as waiting_count
  from public.votes v where v.post_id = p.id
) t on true
left join public.votes mv on mv.post_id = p.id and mv.user_id = auth.uid()
left join lateral (
  select count(*) filter (where cm.kind = 'comment' and cm.edit_id is null) as comment_count,
         count(*) filter (where cm.kind = 'counter') as counter_count
  from public.comments cm where cm.post_id = p.id and not cm.hidden
) c on true
left join lateral (
  select count(*) filter (where ed.status = 'open' and not ed.hidden) as open_edits,
         count(*) filter (where ed.status = 'accepted') as accepted_edits
  from public.edits ed where ed.post_id = p.id
) e on true
where public.can_see_post(p.author_id, p.hidden, p.unpublished)
  and not public.i_blocked(p.author_id);

drop view if exists public.review_queue;
create view public.review_queue with (security_invoker = false) as
select * from (
  select 'post'::text as kind, p.id, p.id as post_id, p.title as title, left(p.body, 400) as excerpt,
         pr.pen_name as author_name, p.anonymous, p.hidden, p.mod_note,
         coalesce(f.n, 0)::int as flag_count, coalesce(f.reasons, '{}') as reasons, coalesce(f.notes, '{}') as notes,
         (p.hidden and p.moderated_at is not null and p.updated_at > p.moderated_at) as revised_since_hidden,
         coalesce(f.latest, p.updated_at) as latest
  from public.posts p
  left join public.profiles pr on pr.id = p.author_id
  left join lateral (select count(*) as n, array_agg(distinct fl.reason) as reasons,
                            array_remove(array_agg(nullif(fl.note, '')), null) as notes, max(fl.created_at) as latest
                     from public.flags fl where fl.post_id = p.id and fl.resolved_at is null) f on true
  where coalesce(f.n, 0) > 0 or (p.hidden and p.moderated_at is not null and p.updated_at > p.moderated_at)
  union all
  select 'comment', c.id, c.post_id, p.title, left(c.body, 400), pr.pen_name, false, c.hidden, c.mod_note,
         f.n::int, f.reasons, f.notes, false, f.latest
  from public.comments c
  join public.posts p on p.id = c.post_id
  left join public.profiles pr on pr.id = c.author_id
  join lateral (select count(*) as n, array_agg(distinct fl.reason) as reasons,
                       array_remove(array_agg(nullif(fl.note, '')), null) as notes, max(fl.created_at) as latest
                from public.flags fl where fl.comment_id = c.id and fl.resolved_at is null) f on f.n > 0
  union all
  select 'edit', e.id, e.post_id, p.title, left(coalesce(nullif(e.note, ''), e.body), 400), pr.pen_name, false, e.hidden, e.mod_note,
         f.n::int, f.reasons, f.notes, false, f.latest
  from public.edits e
  join public.posts p on p.id = e.post_id
  left join public.profiles pr on pr.id = e.author_id
  join lateral (select count(*) as n, array_agg(distinct fl.reason) as reasons,
                       array_remove(array_agg(nullif(fl.note, '')), null) as notes, max(fl.created_at) as latest
                from public.flags fl where fl.edit_id = e.id and fl.resolved_at is null) f on f.n > 0
  union all
  select 'court_use', c.id, c.post_id, p.title, c.court || ' (' || c.result || '): ' || c.docket_url, pr.pen_name, false, c.hidden, c.mod_note,
         f.n::int, f.reasons, f.notes, false, f.latest
  from public.court_uses c
  join public.posts p on p.id = c.post_id
  left join public.profiles pr on pr.id = c.reporter_id
  join lateral (select count(*) as n, array_agg(distinct fl.reason) as reasons,
                       array_remove(array_agg(nullif(fl.note, '')), null) as notes, max(fl.created_at) as latest
                from public.flags fl where fl.court_use_id = c.id and fl.resolved_at is null) f on f.n > 0
  union all
  -- Reported private chats: only the reported messages are shown.
  select 'chat', t.id, coalesce(t.anon_post_id, t.id), 'Reported private chat',
         left((select string_agg((s->>'from') || ': ' || (s->>'text'), E'\n' order by (s->>'at'))
               from jsonb_array_elements(r.snapshot) s), 1500),
         public.pen(t.requester_id) || ' and ' || public.pen(t.recipient_id), false, t.status = 'ended', '',
         r.n::int, r.reasons, r.notes, false, r.latest
  from public.chat_threads t
  join lateral (select count(*) as n, array_agg(distinct cr.reason) as reasons,
                       array_remove(array_agg(nullif(cr.note, '')), null) as notes, max(cr.created_at) as latest,
                       (array_agg(cr.snapshot order by cr.created_at desc))[1] as snapshot
                from public.chat_reports cr where cr.thread_id = t.id and cr.resolved_at is null) r on r.n > 0
  union all
  -- Unusual voting: a post's tier paused by a burst of votes from newer accounts.
  select 'votes', p.id, p.id, p.title,
         'A sudden wave of votes, mostly from accounts under 30 days old. The tier is paused until you decide.',
         pr.pen_name, p.anonymous, false, '',
         (select count(*) from public.votes v where v.post_id = p.id and v.created_at > p.tier_paused_at - interval '1 hour')::int,
         array['Unusual voting'], '{}'::text[], false, p.tier_paused_at
  from public.posts p left join public.profiles pr on pr.id = p.author_id
  where p.tier_paused_at is not null
) q
where public.is_moderator();

revoke all on public.library, public.review_queue from anon, authenticated;
grant select on public.library to anon, authenticated;
grant select on public.review_queue to authenticated;

-- ================================================================
-- 0010_polish.sql
-- ================================================================
-- LOKI Alpha 1: Argument of the day waits until there are at least 5 posts to choose from.
-- Safe to re-run.
create or replace function public.argument_of_the_day() returns uuid
language sql stable security definer set search_path = '' as $$
  with eligible as (
    select p.id, (select count(*) from public.votes v where v.post_id = p.id and v.sound) as sound
    from public.posts p
    where not p.hidden and not p.unpublished and not p.in_progress
  )
  select id from (select * from eligible order by sound desc limit 30) top
  where (select count(*) from eligible) >= 5
  order by md5(top.id::text || (now() at time zone 'America/New_York')::date::text)
  limit 1
$$;
revoke all on function public.argument_of_the_day() from public;
grant execute on function public.argument_of_the_day() to anon, authenticated;

-- ================================================================
-- 0011_notifications.sql
-- ================================================================
-- LOKI Alpha 1: notification choices for each channel (in LOKI, on the iPhone, email),
-- thumbs-up and milestone notifications, the email outbox, and Argument of the day for
-- the widget. Safe to re-run.

create extension if not exists pg_net;

-- ================================================================ choices
-- notify_prefs looks like {"app": {"all": true, "votes": false}, "email": {"all": true, "daily": true}}.
-- Anything missing uses the default: on in LOKI and on the iPhone, off for email.
alter table public.profile_settings add column if not exists notify_prefs jsonb not null default '{}'::jsonb;
alter table public.profile_settings add column if not exists email_token uuid not null default gen_random_uuid();

-- Carry over the old switches once.
update public.profile_settings set notify_prefs = jsonb_build_object(
  'app',  jsonb_build_object('markups', notify_comments, 'suggestions', notify_comments, 'milestones', notify_comments),
  'push', jsonb_build_object('markups', notify_comments, 'suggestions', notify_comments, 'milestones', notify_comments, 'daily', notify_daily))
where notify_prefs = '{}'::jsonb and (not notify_comments or not notify_daily);

-- Which setting a notification falls under.
create or replace function public.notify_type(p_kind text) returns text
language sql immutable set search_path = '' as $$
  select case
    when p_kind in ('markup', 'edit', 'comment', 'seen') then 'markups'
    when p_kind in ('markup_used', 'edit_decided') then 'suggestions'
    when p_kind = 'vote' then 'votes'
    when p_kind in ('tier', 'court') then 'milestones'
    when p_kind = 'daily' then 'daily'
    when p_kind = 'chat' then 'messages'
    else 'account' end
$$;

create or replace function public.notify_default(p_channel text) returns boolean
language sql immutable set search_path = '' as $$ select p_channel <> 'email' $$;

-- Does this person want this kind of notification on this channel?
-- Account notices (like a moderator decision) always show in LOKI and on the iPhone.
create or replace function public.wants(p_user uuid, p_channel text, p_type text) returns boolean
language sql stable security definer set search_path = '' as $$
  select case
    when p_type = 'account' then p_channel <> 'email'
    else coalesce((
      select coalesce((s.notify_prefs -> p_channel ->> 'all')::boolean, public.notify_default(p_channel))
         and coalesce((s.notify_prefs -> p_channel ->> p_type)::boolean, public.notify_default(p_channel))
      from public.profile_settings s where s.id = p_user), public.notify_default(p_channel))
  end
$$;
revoke all on function public.wants(uuid, text, text) from public, anon, authenticated;

-- Every choice, filled in with defaults, for the settings screen.
create or replace function public.my_notify_prefs() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_object_agg(c, (
    select jsonb_object_agg(t, coalesce((s.notify_prefs -> c ->> t)::boolean, public.notify_default(c)))
    from unnest(array['all', 'markups', 'suggestions', 'votes', 'milestones', 'daily']) t))
  from unnest(array['app', 'push', 'email']) c
  left join public.profile_settings s on s.id = auth.uid()
$$;
revoke all on function public.my_notify_prefs() from public, anon;
grant execute on function public.my_notify_prefs() to authenticated;

create or replace function public.set_notify_pref(p_channel text, p_type text, p_on boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user();
begin
  if p_channel not in ('app', 'push', 'email') then raise exception 'unknown channel'; end if;
  if p_type not in ('all', 'markups', 'suggestions', 'votes', 'milestones', 'daily') then raise exception 'unknown notification'; end if;
  if p_on is null then raise exception 'choose on or off'; end if;
  insert into public.profile_settings (id) values (me) on conflict (id) do nothing;
  update public.profile_settings
     set notify_prefs = notify_prefs || jsonb_build_object(p_channel,
           coalesce(notify_prefs -> p_channel, '{}'::jsonb) || jsonb_build_object(p_type, p_on))
   where id = me;
  return public.my_notify_prefs();
end; $$;
revoke all on function public.set_notify_pref(text, text, boolean) from public, anon;
grant execute on function public.set_notify_pref(text, text, boolean) to authenticated;

-- ================================================================ delivery
alter table public.notifications add column if not exists in_app boolean not null default true;
alter table public.notifications add column if not exists push_wanted boolean not null default true;

-- Only what you chose to see in LOKI shows in LOKI.
drop policy if exists "own notifications" on public.notifications;
create policy "own notifications" on public.notifications for select to authenticated
  using ((select auth.uid()) = user_id and in_app);

create table if not exists public.email_outbox (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references auth.users (id) on delete cascade,
  kind       text not null,      -- the setting it falls under: markups, votes, daily...
  subject    text not null,
  body       text not null default '',
  post_id    uuid references public.posts (id) on delete cascade,
  created_at timestamptz not null default now(),
  claimed_at timestamptz,
  attempts   int not null default 0,
  sent_at    timestamptz
);
create index if not exists email_outbox_due_idx on public.email_outbox (created_at) where sent_at is null;
alter table public.email_outbox enable row level security;
revoke all on public.email_outbox from anon, authenticated;

create or replace function public.notify(p_user uuid, p_actor uuid, p_kind text, p_title text, p_body text, p_post uuid, p_thread uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare t text := public.notify_type(p_kind); a boolean; pu boolean; em boolean;
begin
  if p_user is null or p_user = p_actor then return; end if;
  if p_actor is not null and exists (select 1 from public.blocks where blocker_id = p_user and blocked_id = p_actor) then return; end if;
  if t = 'messages' then
    if not coalesce((select notify_messages from public.profile_settings where id = p_user), true) then return; end if;
    a := true; pu := true; em := false;
  else
    a := public.wants(p_user, 'app', t);
    pu := public.wants(p_user, 'push', t);
    em := public.wants(p_user, 'email', t);
  end if;
  if not (a or pu or em) then return; end if;
  insert into public.notifications (user_id, actor_id, kind, title, body, post_id, thread_id, in_app, push_wanted, pushed_at)
  values (p_user, p_actor, p_kind, left(p_title, 120), left(coalesce(p_body, ''), 240), p_post, p_thread,
          a, pu, case when pu then null else now() end);
  if em then
    insert into public.email_outbox (user_id, kind, subject, body, post_id)
    values (p_user, t, left(p_title, 120), left(coalesce(p_body, ''), 240), p_post);
  end if;
end; $$;
revoke all on function public.notify(uuid, uuid, text, text, text, uuid, uuid) from public, anon, authenticated;

-- An accepted suggestion is its own kind now, so it follows its own switch.
create or replace function public.on_markup_change() returns trigger
language plpgsql security definer set search_path = '' as $$
declare p public.posts;
begin
  select * into p from public.posts where id = new.post_id;
  if tg_op = 'INSERT' then
    perform public.notify(p.author_id, new.reviewer_id, 'markup', 'New markup',
      public.reviewer_code(p.author_id, new.reviewer_id) || ' marked up “' || p.title || '”', p.id, null);
  elsif new.status = 'accepted' and old.status = 'open' and new.suggestion is not null then
    perform public.notify(new.reviewer_id, p.author_id, 'markup_used', 'Your suggestion was used',
      'The author used it in “' || p.title || '”', p.id, null);
  end if;
  return null;
end; $$;
revoke all on function public.on_markup_change() from public, anon, authenticated;

-- ================================================================ thumbs up
-- A sound vote tells the author. Votes on the same post within a day gather into one
-- notification ("3 people found it sound") instead of one each. Voters stay anonymous.
create or replace function public.on_vote_notify() returns trigger
language plpgsql security definer set search_path = '' as $$
declare p public.posts; note public.notifications; n int;
begin
  if not new.sound or (tg_op = 'UPDATE' and old.sound) then return null; end if;
  select * into p from public.posts where id = new.post_id;
  if p.author_id is null or p.author_id = new.user_id then return null; end if;
  if exists (select 1 from public.blocks where blocker_id = p.author_id and blocked_id = new.user_id) then return null; end if;
  select * into note from public.notifications
   where user_id = p.author_id and kind = 'vote' and post_id = p.id and read_at is null
     and created_at > now() - interval '1 day'
   order by created_at desc limit 1;
  if note.id is not null then
    select count(*) into n from public.votes v
     where v.post_id = p.id and v.sound and v.created_at >= note.created_at
       and not exists (select 1 from public.blocks b where b.blocker_id = p.author_id and b.blocked_id = v.user_id);
    update public.notifications
       set body = greatest(n, 2) || ' people found “' || left(p.title, 150) || '” sound'
     where id = note.id;
  else
    perform public.notify(p.author_id, new.user_id, 'vote', 'Thumbs up',
      'Someone found “' || p.title || '” sound', p.id, null);
  end if;
  return null;
end; $$;
revoke all on function public.on_vote_notify() from public, anon, authenticated;
drop trigger if exists votes_notify on public.votes;
create trigger votes_notify after insert or update on public.votes
  for each row execute function public.on_vote_notify();

-- ================================================================ milestones
alter table public.posts add column if not exists notified_tier int not null default 0;

create or replace function public.tier_for(p_total int, p_sound int) returns int
language sql immutable set search_path = '' as $$
  select case
    when p_total = 0 or p_sound < 0.7 * p_total then 0
    when p_total >= 250 then 250 when p_total >= 100 then 100 when p_total >= 50 then 50
    when p_total >= 25 then 25 when p_total >= 10 then 10 else 0 end
$$;

create or replace function public.tier_name(p_tier int) returns text
language sql immutable set search_path = '' as $$
  select case p_tier when 10 then 'Community verified' when 25 then 'Bronze verified' when 50 then 'Silver verified'
                     when 100 then 'Gold verified' when 250 then 'Platinum verified' end
$$;

-- When counted votes lift a post to a new tier, tell the author once per tier.
create or replace function public.on_vote_milestone() returns trigger
language plpgsql security definer set search_path = '' as $$
declare p public.posts; total int; sound int; t int;
begin
  select * into p from public.posts where id = new.post_id;
  if p.tier_paused_at is not null then return null; end if;
  select count(*), count(*) filter (where v.sound) into total, sound
  from public.votes v where v.post_id = p.id and public.counted_voter(v.user_id);
  t := public.tier_for(total, sound);
  if t > p.notified_tier then
    update public.posts set notified_tier = t where id = p.id;
    perform public.notify(p.author_id, null, 'tier', 'You reached ' || public.tier_name(t),
      '“' || p.title || '” now has ' || total || ' counted votes, at least 70% sound.', p.id, null);
  end if;
  return null;
end; $$;
revoke all on function public.on_vote_milestone() from public, anon, authenticated;
drop trigger if exists votes_milestone on public.votes;
create trigger votes_milestone after insert or update on public.votes
  for each row execute function public.on_vote_milestone();

-- ================================================================ Argument of the day
-- Each morning: a note in LOKI's notification list and an email, for those who chose them.
-- (The lock-screen reminder is scheduled on the iPhone itself.)
create or replace function public.daily_notes() returns void
language plpgsql security definer set search_path = '' as $$
declare a uuid := public.argument_of_the_day(); p public.posts;
begin
  if a is null then return; end if;
  select * into p from public.posts where id = a;
  insert into public.notifications (user_id, kind, title, body, post_id, in_app, push_wanted, pushed_at)
  select s.id, 'daily', 'Argument of the day', left(p.title, 240), p.id, true, false, now()
  from public.profile_settings s
  where public.wants(s.id, 'app', 'daily')
    and not exists (select 1 from public.notifications n where n.user_id = s.id and n.kind = 'daily' and n.created_at > now() - interval '20 hours');
  insert into public.email_outbox (user_id, kind, subject, body, post_id)
  select s.id, 'daily', 'Argument of the day: ' || left(p.title, 100), left(p.thesis, 240), p.id
  from public.profile_settings s
  where public.wants(s.id, 'email', 'daily')
    and not exists (select 1 from public.email_outbox e where e.user_id = s.id and e.kind = 'daily' and e.created_at > now() - interval '20 hours');
end; $$;
revoke all on function public.daily_notes() from public, anon, authenticated;

select cron.unschedule('loki-daily') where exists (select 1 from cron.job where jobname = 'loki-daily');
select cron.schedule('loki-daily', '3 14 * * *', 'select public.daily_notes()');   -- 9:03 am Eastern (winter)

-- For the home-screen widget: today's argument, readable without signing in.
create or replace function public.argument_of_the_day_card() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'id', p.id, 'kind', p.kind, 'title', p.title, 'thesis', p.thesis, 'category', p.category,
    'author', case when p.anonymous then null else pr.pen_name end,
    'sound', (select count(*) from public.votes v where v.post_id = p.id and v.sound and public.counted_voter(v.user_id)),
    'total', (select count(*) from public.votes v where v.post_id = p.id and public.counted_voter(v.user_id)))
  from public.posts p left join public.profiles pr on pr.id = p.author_id
  where p.id = public.argument_of_the_day()
$$;
revoke all on function public.argument_of_the_day_card() from public;
grant execute on function public.argument_of_the_day_card() to anon, authenticated;

-- ================================================================ email sending
-- Called only by the "email" Edge Function (with the service role): claims a batch of
-- due emails, with each person's address and unsubscribe code. Emails for a kind the person
-- has since turned off are dropped.
create or replace function public.email_batch(p_limit int default 40) returns table (
  id uuid, email text, token uuid, kind text, subject text, body text, post_id uuid)
language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
begin
  update public.email_outbox o set sent_at = now()
   where o.sent_at is null and not public.wants(o.user_id, 'email', o.kind);
  return query
  with due as (
    select o.id from public.email_outbox o
    where o.sent_at is null and o.attempts < 3
      and (o.claimed_at is null or o.claimed_at < now() - interval '10 minutes')
    order by o.created_at limit p_limit
    for update skip locked)
  update public.email_outbox o set claimed_at = now(), attempts = o.attempts + 1
  from due, auth.users u, public.profile_settings s
  where o.id = due.id and u.id = o.user_id and s.id = o.user_id and u.email is not null
  returning o.id, u.email::text, s.email_token, o.kind, o.subject, o.body, o.post_id;
end; $$;
revoke all on function public.email_batch(int) from public, anon, authenticated;

create or replace function public.email_sent(p_ids uuid[]) returns void
language sql security definer set search_path = '' as $$
  update public.email_outbox set sent_at = now() where id = any(p_ids)
$$;
revoke all on function public.email_sent(uuid[]) from public, anon, authenticated;

-- The unsubscribe link in each email: turns off that kind of email, or all of them.
create or replace function public.email_unsubscribe(p_token uuid, p_type text) returns boolean
language plpgsql security definer set search_path = '' as $$
declare t text := case when p_type in ('markups', 'suggestions', 'votes', 'milestones', 'daily') then p_type else 'all' end;
begin
  update public.profile_settings
     set notify_prefs = notify_prefs || jsonb_build_object('email',
           coalesce(notify_prefs -> 'email', '{}'::jsonb) || jsonb_build_object(t, false))
   where email_token = p_token;
  return found;
end; $$;
revoke all on function public.email_unsubscribe(uuid, text) from public, anon, authenticated;

do $$ begin
  if exists (select 1 from pg_roles where rolname = 'service_role') then
    grant execute on function public.email_batch(int) to service_role;
    grant execute on function public.email_sent(uuid[]) to service_role;
    grant execute on function public.email_unsubscribe(uuid, text) to service_role;
  end if;
end $$;

-- Every 10 minutes, if any email is waiting, wake the "email" function.
create or replace function public.run_email_job() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.email_outbox where sent_at is null and attempts < 3) then
    perform net.http_post(
      url := 'https://rcjcasnlvjqqecdkbdtg.supabase.co/functions/v1/email',
      body := '{}'::jsonb,
      headers := '{"Content-Type": "application/json"}'::jsonb);
  end if;
end; $$;
revoke all on function public.run_email_job() from public, anon, authenticated;
select cron.unschedule('loki-email') where exists (select 1 from cron.job where jobname = 'loki-email');
select cron.schedule('loki-email', '*/10 * * * *', 'select public.run_email_job()');


-- ================================================================
-- 0012_no_email.sql
-- ================================================================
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


-- ================================================================
-- 0013_challenges_polls.sql
-- ================================================================
-- LOKI build 18: Challenge me, votes-only posts, public change history, the weekly most
-- contested pick, moderator messages and feature polls, and a word-for-word copy check.
-- Safe to run more than once. It never deletes your data.

-- ================================================================ posts: new choices
alter table public.posts add column if not exists challenges uuid references public.posts (id) on delete set null;
alter table public.posts add column if not exists votes_only boolean not null default false;
alter table public.posts add column if not exists show_changes boolean not null default true;
create index if not exists posts_challenges_idx on public.posts (challenges) where challenges is not null;
grant insert (challenges, votes_only, show_changes) on public.posts to authenticated;
grant update (votes_only, show_changes) on public.posts to authenticated;

drop view if exists public.library;
create view public.library with (security_invoker = false) as
select
  p.id, p.kind, p.title, p.category, p.jurisdiction_level, p.jurisdiction_place,
  p.law_type, p.law_name, p.thesis, p.body, p.citations,
  p.ai_assisted, p.author_attests, p.anonymous, p.single_subject, p.version,
  p.created_at, p.updated_at, p.hidden, p.pinned_counter_id, p.in_progress, p.unpublished,
  case when p.anonymous then null else p.author_id end as author_id,
  case when p.anonymous then null else pr.pen_name end as author_name,
  case when p.anonymous then null else pr.role end as author_role,
  coalesce(p.author_id = auth.uid(), false) as is_mine,
  case when p.author_id = auth.uid() or public.is_moderator() then p.mod_note else '' end as mod_note,
  coalesce(t.sound_count, 0)::int   as sound_count,
  coalesce(t.unsound_count, 0)::int as unsound_count,
  coalesce(t.waiting_count, 0)::int as waiting_vote_count,
  (p.tier_paused_at is not null) as tier_paused,
  mv.sound as my_vote,
  coalesce(c.comment_count, 0)::int  as comment_count,
  coalesce(c.counter_count, 0)::int  as counter_count,
  coalesce(e.open_edits, 0)::int     as open_edit_count,
  coalesce(e.accepted_edits, 0)::int as accepted_edit_count,
  exists (select 1 from public.flags f where f.post_id = p.id and f.user_id = auth.uid() and f.resolved_at is null) as my_flagged,
  -- Only the author (and moderators) see how many people opened it.
  case when p.author_id = auth.uid() or public.is_moderator()
       then (select count(*) from public.post_views pv where pv.post_id = p.id)::int end as view_count,
  (select count(*) from public.court_uses cu where cu.post_id = p.id and not cu.hidden)::int as court_use_count,
  (select count(*) from public.markups mk where mk.post_id = p.id and mk.status = 'accepted')::int as accepted_markup_count,
  case when p.author_id = auth.uid()
       then (select count(*) from public.markups mk where mk.post_id = p.id and mk.status = 'open'
             and not public.i_blocked(mk.reviewer_id))::int end as open_markup_count,
  p.challenges as challenges_id,
  (select c2.title from public.posts c2 where c2.id = p.challenges) as challenges_title,
  (select count(*) from public.posts ch where ch.challenges = p.id and not ch.hidden and not ch.unpublished)::int as challenge_count,
  p.votes_only,
  p.show_changes
from public.posts p
left join public.profiles pr on pr.id = p.author_id
left join lateral (
  -- Only votes that count toward tiers (see counted_voter); the rest wait.
  select count(*) filter (where v.sound and public.counted_voter(v.user_id)) as sound_count,
         count(*) filter (where not v.sound and public.counted_voter(v.user_id)) as unsound_count,
         count(*) filter (where not public.counted_voter(v.user_id)) as waiting_count
  from public.votes v where v.post_id = p.id
) t on true
left join public.votes mv on mv.post_id = p.id and mv.user_id = auth.uid()
left join lateral (
  select count(*) filter (where cm.kind = 'comment' and cm.edit_id is null) as comment_count,
         count(*) filter (where cm.kind = 'counter') as counter_count
  from public.comments cm where cm.post_id = p.id and not cm.hidden
) c on true
left join lateral (
  select count(*) filter (where ed.status = 'open' and not ed.hidden) as open_edits,
         count(*) filter (where ed.status = 'accepted') as accepted_edits
  from public.edits ed where ed.post_id = p.id
) e on true
where public.can_see_post(p.author_id, p.hidden, p.unpublished)
  and not public.i_blocked(p.author_id);;
revoke all on public.library from anon, authenticated;
grant select on public.library to anon, authenticated;

-- ================================================================ votes only
-- An author can post for votes alone: no markups.
create or replace function public.add_markup(p_post uuid, p_anchor text, p_index integer, p_note text, p_suggestion text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare me uuid := public.require_user(); p public.posts; new_id uuid;
begin
  p := public.open_post(p_post);
  if p.author_id = me then raise exception 'To change your own post, revise it.'; end if;
  if p.votes_only then raise exception 'The author asked for votes only on this one, so markups are off.'; end if;
  if (select count(*) from public.markups where reviewer_id = me and created_at > now() - interval '1 day') >= 100 then
    raise exception 'That''s the limit for today.';
  end if;
  if exists (select 1 from public.blocks where blocker_id = p.author_id and blocked_id = me) then
    return null;   -- the author blocked this reviewer; quietly drop it
  end if;
  insert into public.markups (post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion)
  values (p_post, me, p.version, nullif(btrim(coalesce(p_anchor, '')), ''), p_index,
          btrim(coalesce(p_note, '')), nullif(btrim(coalesce(p_suggestion, '')), ''))
  returning id into new_id;
  return new_id;
end; $$;
revoke all on function public.add_markup(uuid, text, integer, text, text) from public, anon;
grant execute on function public.add_markup(uuid, text, integer, text, text) to authenticated;

-- ================================================================ shaped by the community
-- Suggestions the author kept, shown on the post unless the author turned it off.
-- Reviewers stay anonymous; private notes stay private.
create or replace function public.post_changes(p_post uuid)
returns table (original text, suggestion text, decided_at timestamptz)
language sql stable security definer set search_path = '' as $$
  select m.anchor_text, m.suggestion, m.decided_at
  from public.markups m join public.posts p on p.id = m.post_id
  where m.post_id = p_post and m.status = 'accepted' and m.suggestion is not null
    and public.can_see_post(p.author_id, p.hidden, p.unpublished)
    and (p.show_changes or p.author_id = auth.uid())
  order by m.decided_at nulls last
$$;
revoke all on function public.post_changes(uuid) from public;
grant execute on function public.post_changes(uuid) to anon, authenticated;

-- ================================================================ copy check
-- Word-for-word copies of another member's post are stopped. Rewording is always allowed.
create or replace function public.plain_words(t text) returns text
language sql immutable set search_path = '' as $$
  select btrim(regexp_replace(lower(coalesce(t, '')), '[^a-z0-9]+', ' ', 'g'))
$$;

create or replace function public.block_copies() returns trigger
language plpgsql security definer set search_path = '' as $$
declare w text := public.plain_words(new.body);
begin
  if char_length(w) >= 200 and exists (
       select 1 from public.posts o
       where o.id <> new.id and o.author_id is distinct from new.author_id
         and public.plain_words(o.body) = w) then
    raise exception 'This matches another member''s post word for word. Put it in your own words, or vote on and mark up theirs instead.';
  end if;
  return new;
end; $$;
drop trigger if exists posts_block_copies on public.posts;
create trigger posts_block_copies before insert or update of body on public.posts
  for each row execute function public.block_copies();

-- ================================================================ most contested this week
create table if not exists public.weekly_picks (
  week    date primary key,
  post_id uuid references public.posts (id) on delete set null
);
alter table public.weekly_picks enable row level security;
revoke all on public.weekly_picks from anon, authenticated;

-- The post readers are most evenly split on (at least 4 counted votes), chosen once a week.
create or replace function public.contested_of_the_week() returns uuid
language plpgsql security definer set search_path = '' as $$
declare wk date := date_trunc('week', now())::date; pick uuid;
begin
  select w.post_id into pick from public.weekly_picks w
  join public.posts p on p.id = w.post_id
  where w.week = wk and not p.hidden and not p.unpublished;
  if pick is not null then return pick; end if;
  select p.id into pick
  from public.posts p
  join lateral (
    select count(*) filter (where v.sound and public.counted_voter(v.user_id)) as s,
           count(*) filter (where not v.sound and public.counted_voter(v.user_id)) as u
    from public.votes v where v.post_id = p.id) t on true
  where not p.hidden and not p.unpublished and t.s + t.u >= 4
    and abs(t.s - t.u)::float / (t.s + t.u) <= 0.25
  order by abs(t.s - t.u)::float / (t.s + t.u), t.s + t.u desc, p.created_at desc
  limit 1;
  if pick is not null then
    insert into public.weekly_picks (week, post_id) values (wk, pick)
    on conflict (week) do update set post_id = excluded.post_id;
  end if;
  return pick;
end; $$;
revoke all on function public.contested_of_the_week() from public;
grant execute on function public.contested_of_the_week() to anon, authenticated;

-- ================================================================ moderator messages
-- An announcement to everyone, or a message to one member. Both arrive in Notifications
-- (and on the lock screen), always, like other account notices.
create or replace function public.mod_announce(p_title text, p_body text) returns int
language plpgsql security definer set search_path = '' as $$
declare n int := 0; u record;
begin
  if not public.is_moderator() then raise exception 'Moderators only.'; end if;
  if char_length(btrim(coalesce(p_title, ''))) = 0 then raise exception 'Add a title.'; end if;
  for u in select id from public.profiles where id <> auth.uid() loop
    perform public.notify(u.id, auth.uid(), 'announcement', btrim(p_title), btrim(coalesce(p_body, '')), null, null);
    n := n + 1;
  end loop;
  return n;
end; $$;
revoke all on function public.mod_announce(text, text) from public, anon;
grant execute on function public.mod_announce(text, text) to authenticated;

create or replace function public.mod_message(p_pen text, p_title text, p_body text) returns void
language plpgsql security definer set search_path = '' as $$
declare target uuid;
begin
  if not public.is_moderator() then raise exception 'Moderators only.'; end if;
  select id into target from public.profiles where lower(pen_name) = lower(btrim(p_pen)) limit 1;
  if target is null then raise exception 'No member goes by that name. Check the spelling.'; end if;
  perform public.notify(target, auth.uid(), 'mod_message', btrim(p_title), btrim(coalesce(p_body, '')), null, null);
end; $$;
revoke all on function public.mod_message(text, text, text) from public, anon;
grant execute on function public.mod_message(text, text, text) to authenticated;

-- ================================================================ feature polls
create table if not exists public.polls (
  id         uuid primary key default gen_random_uuid(),
  question   text not null check (char_length(question) between 3 and 300),
  options    text[] not null check (array_length(options, 1) between 2 and 6),
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  closes_at  timestamptz not null default now() + interval '14 days'
);
create table if not exists public.poll_votes (
  poll_id    uuid not null references public.polls (id) on delete cascade,
  user_id    uuid not null references auth.users (id) on delete cascade,
  choice     int not null,
  created_at timestamptz not null default now(),
  primary key (poll_id, user_id)
);
alter table public.polls enable row level security;
alter table public.poll_votes enable row level security;
revoke all on public.polls, public.poll_votes from anon, authenticated;

create or replace function public.create_poll(p_question text, p_options text[], p_days int default 14) returns uuid
language plpgsql security definer set search_path = '' as $$
declare new_id uuid; opts text[]; u record;
begin
  if not public.is_moderator() then raise exception 'Moderators only.'; end if;
  select array_agg(btrim(o)) into opts from unnest(p_options) o where char_length(btrim(o)) > 0;
  if coalesce(array_length(opts, 1), 0) < 2 then raise exception 'Give at least two choices.'; end if;
  insert into public.polls (question, options, created_by, closes_at)
  values (btrim(p_question), opts, auth.uid(), now() + make_interval(days => greatest(1, least(coalesce(p_days, 14), 60))))
  returning id into new_id;
  for u in select id from public.profiles where id <> auth.uid() loop
    perform public.notify(u.id, auth.uid(), 'poll', 'Help decide what LOKI builds next', btrim(p_question), null, null);
  end loop;
  return new_id;
end; $$;
revoke all on function public.create_poll(text, text[], int) from public, anon;
grant execute on function public.create_poll(text, text[], int) to authenticated;

-- Polls from the last 60 days. Totals show once you've voted or the poll has closed.
create or replace function public.recent_polls()
returns table (id uuid, question text, options text[], closes_at timestamptz, created_at timestamptz,
               counts int[], total int, my_choice int)
language sql stable security definer set search_path = '' as $$
  select p.id, p.question, p.options, p.closes_at, p.created_at,
         case when mine.choice is not null or p.closes_at < now() or public.is_moderator() then
           array(select (select count(*) from public.poll_votes v where v.poll_id = p.id and v.choice = i)::int
                 from generate_subscripts(p.options, 1) i order by i) end,
         (select count(*) from public.poll_votes v where v.poll_id = p.id)::int,
         mine.choice
  from public.polls p
  left join public.poll_votes mine on mine.poll_id = p.id and mine.user_id = auth.uid()
  where p.created_at > now() - interval '60 days'
  order by p.created_at desc
$$;
revoke all on function public.recent_polls() from public, anon;
grant execute on function public.recent_polls() to authenticated;

create or replace function public.vote_poll(p_poll uuid, p_choice int) returns void
language plpgsql security definer set search_path = '' as $$
declare p public.polls;
begin
  select * into p from public.polls where id = p_poll;
  if p.id is null then raise exception 'That poll is gone.'; end if;
  if p.closes_at < now() then raise exception 'That poll has closed.'; end if;
  if p_choice < 1 or p_choice > array_length(p.options, 1) then raise exception 'Pick one of the choices.'; end if;
  insert into public.poll_votes (poll_id, user_id, choice) values (p_poll, public.require_user(), p_choice)
  on conflict (poll_id, user_id) do update set choice = excluded.choice, created_at = now();
end; $$;
revoke all on function public.vote_poll(uuid, int) from public, anon;
grant execute on function public.vote_poll(uuid, int) to authenticated;

-- 0014_hardening.sql
-- 0014: security tidy-up.
-- Supabase lets the signed-out "anon" role run any new function by default.
-- Only the home-screen widget needs that (argument_of_the_day_card), so take it away from the rest.
-- Safe to run more than once.

do $$
declare f record;
begin
  for f in
    select p.oid::regprocedure as sig
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname not in ('argument_of_the_day_card', 'verify_receipt')
      and has_function_privilege('anon', p.oid, 'execute')
  loop
    execute format('revoke execute on function %s from public, anon', f.sig);
  end loop;
end $$;

-- New functions made later also start without anon access.
alter default privileges in schema public revoke execute on functions from public, anon;

-- 0015_proofread.sql
-- LOKI build 23: the "AI proofread" label.
-- A post written without AI can still accept spelling and grammar fixes from Theodore.
-- If the author accepts any, the post says "AI proofread", and that label can't be removed.
-- Safe to run more than once. It never deletes your data.

alter table public.posts add column if not exists ai_proofread boolean not null default false;
grant insert (ai_proofread), update (ai_proofread) on public.posts to authenticated;

create or replace function public.posts_keep_proofread() returns trigger
language plpgsql set search_path = '' as $$
begin
  if old.ai_proofread and not new.ai_proofread then
    raise exception 'An AI proofread post keeps its label.' using errcode = 'check_violation';
  end if;
  return new;
end; $$;
revoke execute on function public.posts_keep_proofread() from public, anon;

drop trigger if exists posts_keep_proofread on public.posts;
create trigger posts_keep_proofread before update on public.posts
  for each row execute function public.posts_keep_proofread();

drop view if exists public.library;
create view public.library with (security_invoker = false) as
select
  p.id, p.kind, p.title, p.category, p.jurisdiction_level, p.jurisdiction_place,
  p.law_type, p.law_name, p.thesis, p.body, p.citations,
  p.ai_assisted, p.author_attests, p.anonymous, p.single_subject, p.version,
  p.created_at, p.updated_at, p.hidden, p.pinned_counter_id, p.in_progress, p.unpublished,
  case when p.anonymous then null else p.author_id end as author_id,
  case when p.anonymous then null else pr.pen_name end as author_name,
  case when p.anonymous then null else pr.role end as author_role,
  coalesce(p.author_id = auth.uid(), false) as is_mine,
  case when p.author_id = auth.uid() or public.is_moderator() then p.mod_note else '' end as mod_note,
  coalesce(t.sound_count, 0)::int   as sound_count,
  coalesce(t.unsound_count, 0)::int as unsound_count,
  coalesce(t.waiting_count, 0)::int as waiting_vote_count,
  (p.tier_paused_at is not null) as tier_paused,
  mv.sound as my_vote,
  coalesce(c.comment_count, 0)::int  as comment_count,
  coalesce(c.counter_count, 0)::int  as counter_count,
  coalesce(e.open_edits, 0)::int     as open_edit_count,
  coalesce(e.accepted_edits, 0)::int as accepted_edit_count,
  exists (select 1 from public.flags f where f.post_id = p.id and f.user_id = auth.uid() and f.resolved_at is null) as my_flagged,
  -- Only the author (and moderators) see how many people opened it.
  case when p.author_id = auth.uid() or public.is_moderator()
       then (select count(*) from public.post_views pv where pv.post_id = p.id)::int end as view_count,
  (select count(*) from public.court_uses cu where cu.post_id = p.id and not cu.hidden)::int as court_use_count,
  (select count(*) from public.markups mk where mk.post_id = p.id and mk.status = 'accepted')::int as accepted_markup_count,
  case when p.author_id = auth.uid()
       then (select count(*) from public.markups mk where mk.post_id = p.id and mk.status = 'open'
             and not public.i_blocked(mk.reviewer_id))::int end as open_markup_count,
  p.challenges as challenges_id,
  (select c2.title from public.posts c2 where c2.id = p.challenges) as challenges_title,
  (select count(*) from public.posts ch where ch.challenges = p.id and not ch.hidden and not ch.unpublished)::int as challenge_count,
  p.votes_only,
  p.show_changes,
  p.ai_proofread
from public.posts p
left join public.profiles pr on pr.id = p.author_id
left join lateral (
  -- Only votes that count toward tiers (see counted_voter); the rest wait.
  select count(*) filter (where v.sound and public.counted_voter(v.user_id)) as sound_count,
         count(*) filter (where not v.sound and public.counted_voter(v.user_id)) as unsound_count,
         count(*) filter (where not public.counted_voter(v.user_id)) as waiting_count
  from public.votes v where v.post_id = p.id
) t on true
left join public.votes mv on mv.post_id = p.id and mv.user_id = auth.uid()
left join lateral (
  select count(*) filter (where cm.kind = 'comment' and cm.edit_id is null) as comment_count,
         count(*) filter (where cm.kind = 'counter') as counter_count
  from public.comments cm where cm.post_id = p.id and not cm.hidden
) c on true
left join lateral (
  select count(*) filter (where ed.status = 'open' and not ed.hidden) as open_edits,
         count(*) filter (where ed.status = 'accepted') as accepted_edits
  from public.edits ed where ed.post_id = p.id
) e on true
where public.can_see_post(p.author_id, p.hidden, p.unpublished)
  and not public.i_blocked(p.author_id);
revoke all on public.library from anon, authenticated;
grant select on public.library to anon, authenticated;

-- 0016_loki_names_receipts_trends.sql
-- LOKI build 28: everyone is a Loki, authorship certificates, and Trends.
-- Safe to run more than once. It never deletes posts, votes or accounts.

-- ================================================================ everyone is "Loki 1234"
-- No chosen names: every member gets "Loki" and a number. Arguments win on their merits.
create or replace function public.suggest_handle() returns text
language plpgsql volatile security definer set search_path = '' as $$
declare h text; tries int := 0;
begin
  loop
    h := 'Loki ' || lpad((floor(random() * 10000))::int::text, 4, '0');
    exit when not exists (select 1 from public.profiles where pen_name = h) or tries > 50;
    tries := tries + 1;
  end loop;
  if tries > 50 then h := 'Loki ' || (floor(random() * 900000) + 100000)::int::text; end if;
  return h;
end; $$;
revoke all on function public.suggest_handle() from public, anon;
grant execute on function public.suggest_handle() to authenticated;

-- Names can't be chosen or changed: a new member gets a fresh Loki number, and it stays.
create or replace function public.profiles_loki_name() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and old.pen_name ~ '^Loki [0-9]{4,6}$' then
    new.pen_name := old.pen_name;
    return new;
  end if;
  if tg_op = 'INSERT' and new.pen_name ~ '^Loki [0-9]{4,6}$'
     and not exists (select 1 from public.profiles where pen_name = new.pen_name) then
    return new;
  end if;
  new.pen_name := public.suggest_handle();
  return new;
end; $$;
revoke all on function public.profiles_loki_name() from public, anon;

drop trigger if exists profiles_loki_name on public.profiles;
create trigger profiles_loki_name before insert or update of pen_name on public.profiles
  for each row execute function public.profiles_loki_name();

-- Everyone who had another name becomes a Loki (one at a time, so numbers never repeat).
do $$
declare r record;
begin
  for r in select id from public.profiles where pen_name !~ '^Loki [0-9]{4,6}$' loop
    update public.profiles set pen_name = 'x' where id = r.id;
  end loop;
end $$;
create unique index if not exists profiles_pen_name_unique on public.profiles (pen_name);

-- ================================================================ authorship receipts
-- Each time a post's text is published or changed, LOKI records a fingerprint (SHA-256) of the
-- exact text and seals it with a key only the server holds. The author can export this as a
-- Certificate of Authorship; anyone can check one on LOKI's verify page.
create extension if not exists pgcrypto with schema extensions;
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
create table if not exists private.receipt_key (
  id  int primary key default 1 check (id = 1),
  key bytea not null
);
insert into private.receipt_key (key) values (extensions.gen_random_bytes(32)) on conflict (id) do nothing;
revoke all on private.receipt_key from public, anon, authenticated;
alter table private.receipt_key enable row level security;

create table if not exists public.post_receipts (
  id         uuid primary key default gen_random_uuid(),
  post_id    uuid not null references public.posts (id) on delete cascade,
  author_id  uuid not null references auth.users (id) on delete cascade,
  version    integer not null,
  title      text not null,
  sha256     text not null,
  posted_at  timestamptz not null,
  issued_at  timestamptz not null default now(),
  signature  text not null,
  tsa_token  text check (tsa_token is null or char_length(tsa_token) <= 20000),
  unique (post_id, version)
);
alter table public.post_receipts enable row level security;
drop policy if exists "authors read own receipts" on public.post_receipts;
create policy "authors read own receipts" on public.post_receipts for select using (author_id = auth.uid());
revoke all on public.post_receipts from anon, authenticated;
grant select on public.post_receipts to authenticated;

-- The exact text a fingerprint covers: title, a blank line, thesis, a blank line, body.
create or replace function public.receipt_text(p_title text, p_thesis text, p_body text) returns text
language sql immutable set search_path = '' as $$
  select coalesce(p_title, '') || E'\n\n' || coalesce(p_thesis, '') || E'\n\n' || coalesce(p_body, '')
$$;
grant execute on function public.receipt_text(text, text, text) to authenticated;

create or replace function public.receipt_signature(p_post uuid, p_version integer, p_sha text, p_posted timestamptz)
returns text language sql stable security definer set search_path = '' as $$
  select encode(extensions.hmac(
    convert_to(p_post::text || '|' || p_version::text || '|' || p_sha || '|' ||
      to_char(p_posted at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), 'UTF8'),
    (select key from private.receipt_key where id = 1), 'sha256'), 'hex')
$$;
revoke all on function public.receipt_signature(uuid, integer, text, timestamptz) from public, anon, authenticated;

create or replace function public.posts_issue_receipt() returns trigger
language plpgsql security definer set search_path = '' as $$
declare sha text; at timestamptz;
begin
  if tg_op = 'UPDATE' and (new.title, new.thesis, new.body) is not distinct from (old.title, old.thesis, old.body) then
    return new;
  end if;
  sha := encode(extensions.digest(convert_to(public.receipt_text(new.title, new.thesis, new.body), 'UTF8'), 'sha256'), 'hex');
  at := case when tg_op = 'INSERT' then new.created_at else new.updated_at end;
  insert into public.post_receipts (post_id, author_id, version, title, sha256, posted_at, signature)
  values (new.id, new.author_id, new.version, new.title, sha, at, public.receipt_signature(new.id, new.version, sha, at))
  on conflict (post_id, version) do nothing;
  return new;
end; $$;
revoke all on function public.posts_issue_receipt() from public, anon, authenticated;

drop trigger if exists posts_issue_receipt on public.posts;
create trigger posts_issue_receipt after insert or update on public.posts
  for each row execute function public.posts_issue_receipt();

-- Posts written before receipts existed get one for their current text, dated when they last changed.
insert into public.post_receipts (post_id, author_id, version, title, sha256, posted_at, signature)
select p.id, p.author_id, p.version, p.title, x.sha, p.updated_at,
       public.receipt_signature(p.id, p.version, x.sha, p.updated_at)
from public.posts p
cross join lateral (select encode(extensions.digest(convert_to(public.receipt_text(p.title, p.thesis, p.body), 'UTF8'), 'sha256'), 'hex') as sha) x
on conflict (post_id, version) do nothing;

-- The author attaches an independent timestamp (from a public timestamp service) to their receipt.
create or replace function public.attach_timestamp(p_receipt uuid, p_token text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if char_length(coalesce(p_token, '')) not between 100 and 20000 then raise exception 'That timestamp looks wrong.'; end if;
  update public.post_receipts set tsa_token = p_token
   where id = p_receipt and author_id = auth.uid() and tsa_token is null;
end; $$;
revoke all on function public.attach_timestamp(uuid, text) from public, anon;
grant execute on function public.attach_timestamp(uuid, text) to authenticated;

-- Anyone, signed in or not, can check a certificate: the receipt number and its seal must match.
-- It never reveals who wrote an anonymous post.
create or replace function public.verify_receipt(p_id uuid, p_signature text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare r public.post_receipts; p public.posts; pen text;
begin
  select * into r from public.post_receipts where id = p_id;
  if r.id is null or lower(btrim(coalesce(p_signature, ''))) <> r.signature
     or r.signature <> public.receipt_signature(r.post_id, r.version, r.sha256, r.posted_at) then
    return jsonb_build_object('valid', false);
  end if;
  select * into p from public.posts where id = r.post_id;
  select pen_name into pen from public.profiles where id = r.author_id;
  return jsonb_build_object(
    'valid', true,
    'title', r.title,
    'version', r.version,
    'sha256', r.sha256,
    'posted_at', r.posted_at,
    'issued_at', r.issued_at,
    'independent_timestamp', r.tsa_token is not null,
    'author', case when p.id is null or p.anonymous then null else pen end,
    'still_public', p.id is not null and not p.hidden and not p.unpublished,
    'current_version', p.version,
    'post_id', case when p.id is not null and not p.hidden and not p.unpublished then p.id end);
end; $$;
revoke all on function public.verify_receipt(uuid, text) from public;
grant execute on function public.verify_receipt(uuid, text) to anon, authenticated;

-- ================================================================ trends
-- Totals from public posts and counted votes only. No one's individual votes are shown.
create or replace function public.trends() returns jsonb
language sql stable security definer set search_path = '' as $$
  with vis as (
    select p.id, p.title, p.category, p.kind, p.created_at, p.author_id
    from public.posts p where not p.hidden and not p.unpublished
  ), tally as (
    select v.post_id,
           count(*) filter (where v.sound)::int as s,
           count(*) filter (where not v.sound)::int as u
    from public.votes v
    where public.counted_voter(v.user_id)
    group by v.post_id
  ), pv as (
    select vis.*, coalesce(t.s, 0) as s, coalesce(t.u, 0) as u
    from vis left join tally t on t.post_id = vis.id
  )
  select jsonb_build_object(
    'generated_at', now(),
    'posts', (select count(*) from pv),
    'bills', (select count(*) from pv where kind = 'bill'),
    'votes', (select coalesce(sum(s + u), 0) from pv),
    'new_this_week', (select count(*) from pv where created_at > now() - interval '7 days'),
    'topics', (select coalesce(jsonb_agg(jsonb_build_object(
        'category', category, 'posts', n, 'new_this_week', w, 'sound', ss, 'unsound', uu) order by n desc, category), '[]'::jsonb)
      from (select category, count(*)::int n,
                   count(*) filter (where created_at > now() - interval '7 days')::int w,
                   sum(s)::int ss, sum(u)::int uu
            from pv group by category) c),
    'common_ground', (select coalesce(jsonb_agg(jsonb_build_object(
        'id', id, 'title', title, 'category', category, 'sound', s, 'unsound', u) order by s + u desc), '[]'::jsonb)
      from (select * from pv where s + u >= 5 and s >= 0.8 * (s + u) and not public.i_blocked(author_id)
            order by s + u desc limit 8) g),
    'divided', (select coalesce(jsonb_agg(jsonb_build_object(
        'id', id, 'title', title, 'category', category, 'sound', s, 'unsound', u) order by abs(s - u)::float / (s + u), s + u desc), '[]'::jsonb)
      from (select * from pv where s + u >= 5 and not public.i_blocked(author_id)
            order by abs(s - u)::float / (s + u), s + u desc limit 8) d)
  )
$$;
revoke all on function public.trends() from public, anon;
grant execute on function public.trends() to authenticated;

-- LOKI build 29: reserved Loki numbers, Most contested of the day, Most sound this week,
-- more room for interests, and a "people taking part" count in Trends.
-- Safe to run more than once. It never deletes posts, votes or accounts.

-- ================================================================ reserved Loki numbers
-- Loki 1 through Loki 100 are reserved. LOKI never hands them out on its own. Only the founder
-- can give one, by running private.assign_reserved_loki in the Supabase SQL Editor.
-- New members get a number from 1000 to 9999 (six digits if those ever run out).
create or replace function public.suggest_handle() returns text
language plpgsql volatile security definer set search_path = '' as $$
declare h text; tries int := 0;
begin
  loop
    h := 'Loki ' || (1000 + floor(random() * 9000))::int::text;
    exit when not exists (select 1 from public.profiles where pen_name = h) or tries > 50;
    tries := tries + 1;
  end loop;
  if tries > 50 then h := 'Loki ' || (floor(random() * 900000) + 100000)::int::text; end if;
  return h;
end; $$;
revoke all on function public.suggest_handle() from public, anon;
grant execute on function public.suggest_handle() to authenticated;

-- True for "Loki 1" to "Loki 100" (and padded forms like "Loki 0042").
create or replace function public.loki_reserved(p_name text) returns boolean
language sql immutable set search_path = '' as $$
  select coalesce(p_name ~ '^Loki [0-9]{1,6}$' and substring(p_name from 6)::int between 1 and 100, false)
$$;
revoke all on function public.loki_reserved(text) from public, anon;

-- True only in the Supabase SQL Editor or other direct database sessions, never through the app.
create or replace function private.founder_session() returns boolean
language sql stable set search_path = '' as $$
  select session_user not in ('authenticator', 'anon', 'authenticated', 'service_role')
     and coalesce(current_setting('loki.founder_assign', true), '') = 'on'
$$;
revoke all on function private.founder_session() from public, anon, authenticated;

create or replace function public.profiles_loki_name() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  -- The founder giving out a reserved number (see private.assign_reserved_loki below).
  if private.founder_session() and public.loki_reserved(new.pen_name) then
    return new;
  end if;
  -- Once someone has a Loki number, it stays.
  if tg_op = 'UPDATE' and old.pen_name ~ '^Loki [0-9]{1,6}$'
     and not (private.founder_session() and new.pen_name = 'reassign') then
    new.pen_name := old.pen_name;
    return new;
  end if;
  if tg_op = 'INSERT' and new.pen_name ~ '^Loki [0-9]{4,6}$' and not public.loki_reserved(new.pen_name)
     and not exists (select 1 from public.profiles where pen_name = new.pen_name) then
    return new;
  end if;
  new.pen_name := public.suggest_handle();
  return new;
end; $$;
revoke all on function public.profiles_loki_name() from public, anon, authenticated;

-- Founder only, in the SQL Editor:  select private.assign_reserved_loki('Loki 4821', 7);
-- gives the member now called Loki 4821 the name Loki 7.
create or replace function private.assign_reserved_loki(p_current text, p_number int) returns text
language plpgsql security definer set search_path = '' as $$
declare target uuid; want text := 'Loki ' || p_number;
begin
  if session_user in ('authenticator', 'anon', 'authenticated', 'service_role') then
    raise exception 'Only the founder can do this, from the SQL Editor.';
  end if;
  if p_number not between 1 and 100 then raise exception 'Reserved numbers are 1 to 100.'; end if;
  if exists (select 1 from public.profiles where pen_name = want) then raise exception '% is already taken.', want; end if;
  select id into target from public.profiles where pen_name = p_current;
  if target is null then raise exception 'No member is called %.', p_current; end if;
  perform set_config('loki.founder_assign', 'on', true);
  update public.profiles set pen_name = want where id = target;
  perform set_config('loki.founder_assign', '', true);
  return want;
end; $$;
revoke all on function private.assign_reserved_loki(text, int) from public, anon, authenticated;

-- Anyone who was given a number from 1 to 100 automatically gets a new one.
do $$
declare r record;
begin
  perform set_config('loki.founder_assign', 'on', true);
  for r in select id from public.profiles where public.loki_reserved(pen_name) and pen_name !~ '^Loki ([1-9][0-9]?|100)$' loop
    update public.profiles set pen_name = 'reassign' where id = r.id;
  end loop;
  perform set_config('loki.founder_assign', '', true);
end $$;

-- ================================================================ more interests
alter table public.profiles drop constraint if exists profiles_interests_check;
alter table public.profiles add constraint profiles_interests_check check (cardinality(interests) <= 40);

-- ================================================================ Most contested of the day
-- A close split (at least 4 counted votes), picked fresh each day from the closest ten.
create or replace function public.contested_of_the_day() returns uuid
language sql stable security definer set search_path = '' as $$
  with t as (
    select p.id,
           count(*) filter (where v.sound) as s,
           count(*) filter (where not v.sound) as u
    from public.posts p
    join public.votes v on v.post_id = p.id and public.counted_voter(v.user_id)
    where not p.hidden and not p.unpublished
    group by p.id
  ), close as (
    select id from t where s + u >= 4
    order by abs(s - u)::float / (s + u), s + u desc
    limit 10
  )
  select id from close order by md5(id::text || current_date::text) limit 1
$$;
revoke all on function public.contested_of_the_day() from public, anon;
grant execute on function public.contested_of_the_day() to authenticated;

-- ================================================================ Most sound this week
-- Posts with the most "sound" votes cast in the last 7 days (counted votes only).
create or replace function public.most_sound_week() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('id', id, 'sound', s) order by s desc), '[]'::jsonb)
  from (
    select p.id, count(*)::int as s
    from public.posts p
    join public.votes v on v.post_id = p.id
    where not p.hidden and not p.unpublished and v.sound
      and v.created_at > now() - interval '7 days' and public.counted_voter(v.user_id)
    group by p.id
    order by count(*) desc, p.created_at desc
    limit 60
  ) x
$$;
revoke all on function public.most_sound_week() from public, anon;
grant execute on function public.most_sound_week() to authenticated;

-- ================================================================ Trends: people taking part
create or replace function public.trends() returns jsonb
language sql stable security definer set search_path = '' as $$
  with vis as (
    select p.id, p.title, p.category, p.kind, p.created_at, p.author_id
    from public.posts p where not p.hidden and not p.unpublished
  ), cv as (
    select v.post_id, v.user_id, v.sound
    from public.votes v join vis on vis.id = v.post_id
    where public.counted_voter(v.user_id)
  ), tally as (
    select post_id, count(*) filter (where sound)::int as s, count(*) filter (where not sound)::int as u
    from cv group by post_id
  ), pv as (
    select vis.*, coalesce(t.s, 0) as s, coalesce(t.u, 0) as u
    from vis left join tally t on t.post_id = vis.id
  )
  select jsonb_build_object(
    'generated_at', now(),
    'posts', (select count(*) from pv),
    'bills', (select count(*) from pv where kind = 'bill'),
    'votes', (select coalesce(sum(s + u), 0) from pv),
    'new_this_week', (select count(*) from pv where created_at > now() - interval '7 days'),
    'people', (select count(*) from (select author_id from vis union select user_id from cv) x),
    'topics', (select coalesce(jsonb_agg(jsonb_build_object(
        'category', category, 'posts', n, 'new_this_week', w, 'sound', ss, 'unsound', uu) order by n desc, category), '[]'::jsonb)
      from (select category, count(*)::int n,
                   count(*) filter (where created_at > now() - interval '7 days')::int w,
                   sum(s)::int ss, sum(u)::int uu
            from pv group by category) c),
    'common_ground', (select coalesce(jsonb_agg(jsonb_build_object(
        'id', id, 'title', title, 'category', category, 'sound', s, 'unsound', u) order by s + u desc), '[]'::jsonb)
      from (select * from pv where s + u >= 5 and s >= 0.8 * (s + u) and not public.i_blocked(author_id)
            order by s + u desc limit 8) g),
    'divided', (select coalesce(jsonb_agg(jsonb_build_object(
        'id', id, 'title', title, 'category', category, 'sound', s, 'unsound', u) order by abs(s - u)::float / (s + u), s + u desc), '[]'::jsonb)
      from (select * from pv where s + u >= 5 and not public.i_blocked(author_id)
            order by abs(s - u)::float / (s + u), s + u desc limit 8) d)
  )
$$;
revoke all on function public.trends() from public, anon;
grant execute on function public.trends() to authenticated;
