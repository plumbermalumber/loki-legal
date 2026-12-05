-- 0014: security tidy-up.
-- Supabase lets the signed-out "anon" role run any new function by default.
-- Only the home-screen widget needs that (argument_of_the_day_card), so take it away from the rest.
-- Safe to run more than once.

do $$
declare f record;
begin
  for f in
    select p.oid::regprocedure as sig
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname not in ('argument_of_the_day_card', 'verify_receipt')
      and has_function_privilege('anon', p.oid, 'execute')
  loop
    execute format('revoke execute on function %s from public, anon', f.sig);
  end loop;
end $$;

-- New functions made later also start without anon access.
alter default privileges in schema public revoke execute on functions from public, anon;
