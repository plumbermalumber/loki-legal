-- LOKI build 28: everyone is a Loki, authorship certificates, and Trends.
-- Safe to run more than once. It never deletes posts, votes or accounts.

-- ================================================================ everyone is "Loki 1234"
-- No chosen names: every member gets "Loki" and a number. Arguments win on their merits.
create or replace function public.suggest_handle() returns text
language plpgsql volatile security definer set search_path = '' as $$
declare h text; tries int := 0;
begin
  loop
    h := 'Loki ' || lpad((floor(random() * 10000))::int::text, 4, '0');
    exit when not exists (select 1 from public.profiles where pen_name = h) or tries > 50;
    tries := tries + 1;
  end loop;
  if tries > 50 then h := 'Loki ' || (floor(random() * 900000) + 100000)::int::text; end if;
  return h;
end; $$;
revoke all on function public.suggest_handle() from public, anon;
grant execute on function public.suggest_handle() to authenticated;

-- Names can't be chosen or changed: a new member gets a fresh Loki number, and it stays.
create or replace function public.profiles_loki_name() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and old.pen_name ~ '^Loki [0-9]{4,6}$' then
    new.pen_name := old.pen_name;
    return new;
  end if;
  if tg_op = 'INSERT' and new.pen_name ~ '^Loki [0-9]{4,6}$'
     and not exists (select 1 from public.profiles where pen_name = new.pen_name) then
    return new;
  end if;
  new.pen_name := public.suggest_handle();
  return new;
end; $$;
revoke all on function public.profiles_loki_name() from public, anon;

drop trigger if exists profiles_loki_name on public.profiles;
create trigger profiles_loki_name before insert or update of pen_name on public.profiles
  for each row execute function public.profiles_loki_name();

-- Everyone who had another name becomes a Loki (one at a time, so numbers never repeat).
do $$
declare r record;
begin
  for r in select id from public.profiles where pen_name !~ '^Loki [0-9]{4,6}$' loop
    update public.profiles set pen_name = 'x' where id = r.id;
  end loop;
end $$;
create unique index if not exists profiles_pen_name_unique on public.profiles (pen_name);

-- ================================================================ authorship receipts
-- Each time a post's text is published or changed, LOKI records a fingerprint (SHA-256) of the
-- exact text and seals it with a key only the server holds. The author can export this as a
-- Certificate of Authorship; anyone can check one on LOKI's verify page.
create extension if not exists pgcrypto with schema extensions;
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
create table if not exists private.receipt_key (
  id  int primary key default 1 check (id = 1),
  key bytea not null
);
insert into private.receipt_key (key) values (extensions.gen_random_bytes(32)) on conflict (id) do nothing;
revoke all on private.receipt_key from public, anon, authenticated;
alter table private.receipt_key enable row level security;

create table if not exists public.post_receipts (
  id         uuid primary key default gen_random_uuid(),
  post_id    uuid not null references public.posts (id) on delete cascade,
  author_id  uuid not null references auth.users (id) on delete cascade,
  version    integer not null,
  title      text not null,
  sha256     text not null,
  posted_at  timestamptz not null,
  issued_at  timestamptz not null default now(),
  signature  text not null,
  tsa_token  text check (tsa_token is null or char_length(tsa_token) <= 20000),
  unique (post_id, version)
);
alter table public.post_receipts enable row level security;
drop policy if exists "authors read own receipts" on public.post_receipts;
create policy "authors read own receipts" on public.post_receipts for select using (author_id = auth.uid());
revoke all on public.post_receipts from anon, authenticated;
grant select on public.post_receipts to authenticated;

-- The exact text a fingerprint covers: title, a blank line, thesis, a blank line, body.
create or replace function public.receipt_text(p_title text, p_thesis text, p_body text) returns text
language sql immutable set search_path = '' as $$
  select coalesce(p_title, '') || E'\n\n' || coalesce(p_thesis, '') || E'\n\n' || coalesce(p_body, '')
$$;
grant execute on function public.receipt_text(text, text, text) to authenticated;

create or replace function public.receipt_signature(p_post uuid, p_version integer, p_sha text, p_posted timestamptz)
returns text language sql stable security definer set search_path = '' as $$
  select encode(extensions.hmac(
    convert_to(p_post::text || '|' || p_version::text || '|' || p_sha || '|' ||
      to_char(p_posted at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"'), 'UTF8'),
    (select key from private.receipt_key where id = 1), 'sha256'), 'hex')
$$;
revoke all on function public.receipt_signature(uuid, integer, text, timestamptz) from public, anon, authenticated;

create or replace function public.posts_issue_receipt() returns trigger
language plpgsql security definer set search_path = '' as $$
declare sha text; at timestamptz;
begin
  if tg_op = 'UPDATE' and (new.title, new.thesis, new.body) is not distinct from (old.title, old.thesis, old.body) then
    return new;
  end if;
  sha := encode(extensions.digest(convert_to(public.receipt_text(new.title, new.thesis, new.body), 'UTF8'), 'sha256'), 'hex');
  at := case when tg_op = 'INSERT' then new.created_at else new.updated_at end;
  insert into public.post_receipts (post_id, author_id, version, title, sha256, posted_at, signature)
  values (new.id, new.author_id, new.version, new.title, sha, at, public.receipt_signature(new.id, new.version, sha, at))
  on conflict (post_id, version) do nothing;
  return new;
end; $$;
revoke all on function public.posts_issue_receipt() from public, anon, authenticated;

drop trigger if exists posts_issue_receipt on public.posts;
create trigger posts_issue_receipt after insert or update on public.posts
  for each row execute function public.posts_issue_receipt();

-- Posts written before receipts existed get one for their current text, dated when they last changed.
insert into public.post_receipts (post_id, author_id, version, title, sha256, posted_at, signature)
select p.id, p.author_id, p.version, p.title, x.sha, p.updated_at,
       public.receipt_signature(p.id, p.version, x.sha, p.updated_at)
from public.posts p
cross join lateral (select encode(extensions.digest(convert_to(public.receipt_text(p.title, p.thesis, p.body), 'UTF8'), 'sha256'), 'hex') as sha) x
on conflict (post_id, version) do nothing;

-- The author attaches an independent timestamp (from a public timestamp service) to their receipt.
create or replace function public.attach_timestamp(p_receipt uuid, p_token text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if char_length(coalesce(p_token, '')) not between 100 and 20000 then raise exception 'That timestamp looks wrong.'; end if;
  update public.post_receipts set tsa_token = p_token
   where id = p_receipt and author_id = auth.uid() and tsa_token is null;
end; $$;
revoke all on function public.attach_timestamp(uuid, text) from public, anon;
grant execute on function public.attach_timestamp(uuid, text) to authenticated;

-- Anyone, signed in or not, can check a certificate: the receipt number and its seal must match.
-- It never reveals who wrote an anonymous post.
create or replace function public.verify_receipt(p_id uuid, p_signature text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare r public.post_receipts; p public.posts; pen text;
begin
  select * into r from public.post_receipts where id = p_id;
  if r.id is null or lower(btrim(coalesce(p_signature, ''))) <> r.signature
     or r.signature <> public.receipt_signature(r.post_id, r.version, r.sha256, r.posted_at) then
    return jsonb_build_object('valid', false);
  end if;
  select * into p from public.posts where id = r.post_id;
  select pen_name into pen from public.profiles where id = r.author_id;
  return jsonb_build_object(
    'valid', true,
    'title', r.title,
    'version', r.version,
    'sha256', r.sha256,
    'posted_at', r.posted_at,
    'issued_at', r.issued_at,
    'independent_timestamp', r.tsa_token is not null,
    'author', case when p.id is null or p.anonymous then null else pen end,
    'still_public', p.id is not null and not p.hidden and not p.unpublished,
    'current_version', p.version,
    'post_id', case when p.id is not null and not p.hidden and not p.unpublished then p.id end);
end; $$;
revoke all on function public.verify_receipt(uuid, text) from public;
grant execute on function public.verify_receipt(uuid, text) to anon, authenticated;

-- ================================================================ trends
-- Totals from public posts and counted votes only. No one's individual votes are shown.
create or replace function public.trends() returns jsonb
language sql stable security definer set search_path = '' as $$
  with vis as (
    select p.id, p.title, p.category, p.kind, p.created_at, p.author_id
    from public.posts p where not p.hidden and not p.unpublished
  ), tally as (
    select v.post_id,
           count(*) filter (where v.sound)::int as s,
           count(*) filter (where not v.sound)::int as u
    from public.votes v
    where public.counted_voter(v.user_id)
    group by v.post_id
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
