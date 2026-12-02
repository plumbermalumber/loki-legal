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
