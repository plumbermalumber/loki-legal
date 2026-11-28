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
