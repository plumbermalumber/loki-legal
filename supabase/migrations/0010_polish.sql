-- LOKI Alpha 1: Argument of the day waits until there are at least 5 posts to choose from.
-- Safe to re-run.
create or replace function public.argument_of_the_day() returns uuid
language sql stable security definer set search_path = '' as $$
  with eligible as (
    select p.id, (select count(*) from public.votes v where v.post_id = p.id and v.sound) as sound
    from public.posts p
    where not p.hidden and not p.unpublished and not p.in_progress
  )
  select id from (select * from eligible order by sound desc limit 30) top
  where (select count(*) from eligible) >= 5
  order by md5(top.id::text || (now() at time zone 'America/New_York')::date::text)
  limit 1
$$;
revoke all on function public.argument_of_the_day() from public;
grant execute on function public.argument_of_the_day() to anon, authenticated;
