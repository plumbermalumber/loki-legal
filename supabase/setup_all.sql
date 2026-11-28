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
