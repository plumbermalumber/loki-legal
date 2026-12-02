-- LOKI Alpha 1: allow "Not sure" as a jurisdiction level. Safe to re-run.
alter table public.posts drop constraint if exists posts_jurisdiction_level_check;
alter table public.posts add constraint posts_jurisdiction_level_check
  check (jurisdiction_level in ('Federal','State','Local','Tribal','Multiple','Not sure'));
