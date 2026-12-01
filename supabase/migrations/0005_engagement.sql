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
