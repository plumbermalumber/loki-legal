-- Removes all LOKI test data: the test accounts and, through cascades, their posts, votes,
-- markups, comments and reports. Your own posts stay; test votes and notes on them go too.
delete from auth.users where email like '%@test.loki.invalid';
delete from public.polls where question like 'Test poll:%';
