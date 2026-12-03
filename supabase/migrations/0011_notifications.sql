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
