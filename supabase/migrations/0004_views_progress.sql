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
