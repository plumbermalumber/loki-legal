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
