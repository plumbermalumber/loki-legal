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
