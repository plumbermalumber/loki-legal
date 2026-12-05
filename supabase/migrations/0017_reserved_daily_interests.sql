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
