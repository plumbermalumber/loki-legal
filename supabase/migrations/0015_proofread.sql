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
