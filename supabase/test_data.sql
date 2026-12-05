-- LOKI test data: 8 test reviewers, 20 arguments and bills, thumbs up, markups, comments and one test flag.
-- Also adds thumbs up and review notes to YOUR OWN recent posts, so you get real notifications to test.
-- Every test account's email ends in @test.loki.invalid and its bio says (Test account).
-- Safe to run more than once. To remove everything, run test_data_remove.sql.
begin;

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '0ebfc5f4-0a42-57a5-84d0-9d73396e988b', 'authenticated', 'authenticated', 'tester1@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', $t$Marisol Vega$t$, $t$Attorney$t$, $t$Criminal defense lawyer. Interested in surveillance and the Fourth Amendment. (Test account)$t$, array[$t$4th Amendment$t$,$t$Criminal Procedure$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '7d827593-2df8-5162-aefd-72a30586a808', 'authenticated', 'authenticated', 'tester2@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('7d827593-2df8-5162-aefd-72a30586a808', $t$Dev Okafor$t$, $t$Law student$t$, $t$2L writing about fines, fees and sentencing. (Test account)$t$, array[$t$Sentencing$t$,$t$8th Amendment$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('7d827593-2df8-5162-aefd-72a30586a808', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '07995813-2bde-5f2c-b299-9881a331e090', 'authenticated', 'authenticated', 'tester3@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('07995813-2bde-5f2c-b299-9881a331e090', $t$Hannah Lind$t$, $t$Law professor$t$, $t$Teaches administrative law and federal courts. (Test account)$t$, array[$t$Administrative Law$t$,$t$Qualified Immunity & § 1983$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('07995813-2bde-5f2c-b299-9881a331e090', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '233d7db7-64a3-562f-b4db-b689b90f03a3', 'authenticated', 'authenticated', 'tester4@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', $t$Tom Brightwater$t$, $t$Interested citizen$t$, $t$Small business owner who goes to too many city council meetings. (Test account)$t$, array[$t$Local Ordinances$t$,$t$1st Amendment: Speech & Press$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'authenticated', 'authenticated', 'tester5@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', $t$Rosa Delgado$t$, $t$Paralegal$t$, $t$Housing and employment paralegal at a legal aid office. (Test account)$t$, array[$t$Housing & Landlord-Tenant$t$,$t$Contracts & Arbitration$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '29f44478-f565-59ea-88fc-d981b457c5ce', 'authenticated', 'authenticated', 'tester6@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('29f44478-f565-59ea-88fc-d981b457c5ce', $t$Sam Kowalski$t$, $t$Researcher$t$, $t$Policy researcher on property and privacy. (Test account)$t$, array[$t$Takings$t$,$t$Privacy & Technology$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '573aba1b-085d-5c10-853d-6359e0afd0d6', 'authenticated', 'authenticated', 'tester7@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', $t$Jada Monroe$t$, $t$Law student$t$, $t$3L, public defender clinic. (Test account)$t$, array[$t$6th Amendment$t$,$t$Voting Rights$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;

insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '4b7de0d6-2256-545f-9150-fc5216dfd7d7', 'authenticated', 'authenticated', 'tester8@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', $t$Eli Turner$t$, $t$Interested citizen$t$, $t$Retired teacher. Reads everything twice. (Test account)$t$, array[$t$Privacy & Technology$t$,$t$Takings$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('79010982-d110-5386-9522-84ebbd67de37', '0ebfc5f4-0a42-57a5-84d0-9d73396e988b', 'argument', $t$Police should need a warrant for each person in a geofence search$t$, $t$4th Amendment$t$, 'Federal', $t$$t$, $t$Court precedent or doctrine$t$, $t$Geofence warrants$t$,
  $t$A geofence warrant that sweeps up every phone near a crime scene works like a general warrant, and the Fourth Amendment forbids general warrants.$t$, $t$Geofence warrants ask a company to hand over location records for every device inside a drawn area during a window of time. That makes the suspect list everyone who happened to be nearby, not someone the police have cause to suspect.

The Fourth Amendment was written against general warrants that let officers search without naming who or what they were looking for. In Carpenter v. United States, 585 U.S. 296 (2018), the Supreme Court held that historical cell-site location records are protected and generally require a warrant. A geofence request can reach far more people than the request in Carpenter did.

The strongest objection is that a judge signs the warrant, so it is not general at all. But particularity is about what the warrant lets police search, and a geofence warrant lets them search people they cannot name or describe. Courts should require probable cause tied to each person whose records are revealed.$t$, array[$t$Carpenter v. United States, 585 U.S. 296 (2018)$t$,$t$U.S. Const. amend. IV$t$]::text[], false, true, false,
  now() - interval '19 days', now() - interval '19 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('ae0394e8-a59a-5f1f-82a5-451e131f88b4', '7d827593-2df8-5162-aefd-72a30586a808', 'argument', $t$Suspending driver's licenses for unpaid court debt punishes poverty$t$, $t$8th Amendment$t$, 'State', $t$$t$, $t$Statute$t$, $t$License suspension for unpaid fines and fees$t$,
  $t$States should not suspend a driver's license for unpaid fines or fees unless a court first finds the person is able to pay and chose not to.$t$, $t$Many people lose their driver's licenses for unpaid fines and fees rather than for unsafe driving. Without a license, many cannot get to work, which makes the debt even harder to pay. [citation needed: national count of debt-related suspensions]

In Bearden v. Georgia, 461 U.S. 660 (1983), the Supreme Court held that a court cannot revoke probation for failure to pay a fine without first asking whether the person was able to pay. The same logic fits license suspensions: punishing inability to pay, rather than refusal, raises serious due process and equal protection problems. Timbs v. Indiana, 586 U.S. 146 (2019), also confirmed that the Excessive Fines Clause applies to the states.

States can still collect what people owe through payment plans and community service. The rule should be simple: no suspension for debt without an ability-to-pay hearing first.$t$, array[$t$Bearden v. Georgia, 461 U.S. 660 (1983)$t$,$t$Timbs v. Indiana, 586 U.S. 146 (2019)$t$]::text[], true, true, false,
  now() - interval '17 days', now() - interval '17 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('25a8f831-19e8-5ee0-be61-8fa62e8239a8', '07995813-2bde-5f2c-b299-9881a331e090', 'argument', $t$Courts should stop skipping the constitutional question in qualified immunity cases$t$, $t$Qualified Immunity & § 1983$t$, 'Federal', $t$Nationwide$t$, $t$Court precedent or doctrine$t$, $t$Qualified immunity under Harlow v. Fitzgerald, 457 U.S. 800 (1982)$t$,
  $t$When courts grant qualified immunity without deciding whether a right was violated, the law never becomes clearly established, so courts should decide the constitutional question first.$t$, $t$Qualified immunity protects officials unless they violated clearly established law. The trouble is that law only becomes clearly established when courts actually decide what the Constitution requires.

Harlow v. Fitzgerald, 457 U.S. 800 (1982), created the modern clearly-established test. Pearson v. Callahan, 555 U.S. 223 (2009), then let courts skip straight to whether the law was clearly established without ever deciding whether the conduct was unconstitutional. The result is a loop: the same conduct can be excused again and again because no court ever says it was wrong.

Some argue that deciding hard constitutional questions unnecessarily is bad judicial practice. That concern is real, but it is outweighed when skipping the question leaves people with rights that can never be enforced. Courts should decide the constitutional question first whenever the facts are developed enough to do so.$t$, array[$t$Harlow v. Fitzgerald, 457 U.S. 800 (1982)$t$,$t$Pearson v. Callahan, 555 U.S. 223 (2009)$t$,$t$42 U.S.C. § 1983$t$]::text[], false, true, false,
  now() - interval '16 days', now() - interval '16 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('64e228de-3014-5cfa-90b4-55dd0f5d4772', '573aba1b-085d-5c10-853d-6359e0afd0d6', 'argument', $t$Crushing public defender caseloads violate the right to counsel$t$, $t$6th Amendment$t$, 'State', $t$$t$, $t$Constitutional provision$t$, $t$U.S. Const. amend. VI$t$,
  $t$A lawyer with too many cases to investigate any of them is not the counsel the Sixth Amendment promises, so states must cap public defender caseloads.$t$, $t$The right to a lawyer means little if the lawyer has minutes for each case. Many public defenders carry caseloads far above what national standards recommend. [citation needed: recent caseload study]

Gideon v. Wainwright, 372 U.S. 335 (1963), held that states must provide counsel to people who cannot afford it. That promise is about real representation: investigating, filing motions and preparing for trial. When a defender cannot do those things, the appointment is a formality.

States should adopt enforceable caseload limits and fund offices to meet them. Courts should also let defenders decline new appointments when they are over the limit, instead of forcing them to choose which clients to neglect.$t$, array[$t$Gideon v. Wainwright, 372 U.S. 335 (1963)$t$,$t$U.S. Const. amend. VI$t$]::text[], true, true, false,
  now() - interval '15 days', now() - interval '15 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('46451904-89e2-5ff2-bbe1-921cc8b26a0f', '29f44478-f565-59ea-88fc-d981b457c5ce', 'argument', $t$Tax-foreclosure surplus should be refunded automatically$t$, $t$Takings$t$, 'State', $t$$t$, $t$Statute$t$, $t$State tax-foreclosure surplus procedures$t$,
  $t$After Tyler v. Hennepin County, states must return surplus equity, and they should send it automatically instead of making former owners file claims they never hear about.$t$, $t$When a county sells a home for unpaid taxes, the sale often brings in far more than the debt. In Tyler v. Hennepin County, 598 U.S. 631 (2023), the Supreme Court held that keeping that surplus is a taking.

Some states responded by creating claim processes with short deadlines and paperwork. Former owners who lost their homes are often the least likely to see a notice or meet a deadline. A right that depends on a form most people never receive is a right in name only.

The fix is straightforward. The county already knows who owned the home and how much the sale produced. It should pay the surplus automatically to the last known owner, and hold it in trust if that owner cannot be found.$t$, array[$t$Tyler v. Hennepin County, 598 U.S. 631 (2023)$t$,$t$U.S. Const. amend. V$t$]::text[], false, false, false,
  now() - interval '14 days', now() - interval '14 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('50a6d507-775d-5a70-a8d8-751fc56583a7', '07995813-2bde-5f2c-b299-9881a331e090', 'argument', $t$After Loper Bright, agencies should explain their reading of a statute up front$t$, $t$Administrative Law$t$, 'Federal', $t$Nationwide$t$, $t$Court precedent or doctrine$t$, $t$Loper Bright Enterprises v. Raimondo, 603 U.S. 369 (2024)$t$,
  $t$Now that courts no longer defer to agency readings of ambiguous statutes, agencies should publish their full statutory reasoning when they propose a rule, not after they are sued.$t$, $t$Loper Bright Enterprises v. Raimondo, 603 U.S. 369 (2024), overruled Chevron deference. Courts now decide for themselves what a statute means.

That change raises the stakes of an agency's legal reasoning. If an agency's reading will be tested from scratch in court, the public should see that reasoning while the rule is still open for comment, when it can still be improved.

Agencies should include a plain statement of their statutory interpretation in every proposed rule, respond to the strongest competing reading, and update it in the final rule. That gives commenters a real target and gives courts a record worth reading.$t$, array[$t$Loper Bright Enterprises v. Raimondo, 603 U.S. 369 (2024)$t$]::text[], true, true, false,
  now() - interval '12 days', now() - interval '12 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('3086b235-9f27-5710-8b9f-94da25809076', '0ebfc5f4-0a42-57a5-84d0-9d73396e988b', 'argument', $t$Prosecutors should share favorable evidence before a plea deal$t$, $t$Criminal Procedure$t$, 'Federal', $t$Nationwide$t$, $t$Court precedent or doctrine$t$, $t$Brady v. Maryland, 373 U.S. 83 (1963)$t$,
  $t$Because almost every case ends in a plea, the duty to disclose favorable evidence must apply before a plea is accepted, not only before trial.$t$, $t$Most criminal cases end in a plea bargain, not a trial. A disclosure rule that only matters at trial misses most of the cases it was meant to protect.

Brady v. Maryland, 373 U.S. 83 (1963), requires prosecutors to disclose evidence favorable to the defense. In United States v. Ruiz, 536 U.S. 622 (2002), the Court held that the Constitution does not require disclosure of impeachment information before a guilty plea. That leaves people deciding whether to give up a trial without knowing what the government knows.

States and federal courts can fix this by rule. Prosecutors should be required to disclose known favorable evidence, including impeachment material, before a plea is entered.$t$, array[$t$Brady v. Maryland, 373 U.S. 83 (1963)$t$,$t$United States v. Ruiz, 536 U.S. 622 (2002)$t$]::text[], false, true, false,
  now() - interval '11 days', now() - interval '11 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('2fdc505f-4cb9-54e6-83bc-3f421129f77a', '4b7de0d6-2256-545f-9150-fc5216dfd7d7', 'argument', $t$Police face recognition needs a warrant and a public log$t$, $t$Privacy & Technology$t$, 'Local', $t$$t$, $t$Agency policy or practice$t$, $t$Police use of face recognition$t$,
  $t$Police should need a warrant to run a face recognition search, and every search should be logged and counted in a public report.$t$, $t$Face recognition lets police identify a person from any photo or video, often without that person ever knowing. Errors fall hardest on the people the systems were least tested on. [citation needed: accuracy studies by demographic group]

A warrant requirement would make an officer explain to a judge why a search is needed before it happens. A public log would let communities see how often the tool is used and for what kinds of cases.

The objection is that warrants slow down urgent investigations. Emergency exceptions can cover true emergencies, as they do for other searches. Routine use should go through a judge.$t$, '{}'::text[], true, false, false,
  now() - interval '10 days', now() - interval '10 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('f32cca79-31fe-5fe5-b5a9-87e68f701fb8', '233d7db7-64a3-562f-b4db-b689b90f03a3', 'argument', $t$City councils can't bar residents from public comment for criticizing officials$t$, $t$1st Amendment: Speech & Press$t$, 'Local', $t$$t$, $t$Agency policy or practice$t$, $t$Public comment rules$t$,
  $t$A city that opens a public comment period cannot shut out speakers because they criticize council members, because that is viewpoint discrimination.$t$, $t$A city does not have to hold open public comment. Once it does, it cannot pick speakers based on whether they agree with the council.

The Supreme Court has long held that viewpoint discrimination is forbidden even in limited forums the government creates. Rosenberger v. Rector and Visitors of the University of Virginia, 515 U.S. 819 (1995), is a leading example. Rules against personal attacks are often enforced only against people criticizing officials, which turns a neutral-sounding rule into a viewpoint rule.

Councils can keep order with time limits and rules against true disruption. They should not be able to cut off a resident for saying a council member did a bad job.$t$, array[$t$Rosenberger v. Rector and Visitors of Univ. of Va., 515 U.S. 819 (1995)$t$,$t$U.S. Const. amend. I$t$]::text[], false, false, false,
  now() - interval '9 days', now() - interval '9 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('258d3cf0-a4c0-5d23-8a14-d84f881c361a', '0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'argument', $t$Forced arbitration shouldn't cover civil rights claims$t$, $t$Contracts & Arbitration$t$, 'Federal', $t$Nationwide$t$, $t$Statute$t$, $t$Federal Arbitration Act, 9 U.S.C. § 1 et seq.$t$,
  $t$Congress should exclude civil rights claims from forced arbitration, as it already has for sexual harassment and sexual assault claims.$t$, $t$Many workers and consumers sign arbitration clauses without reading them, often as a condition of getting a job. When a civil rights claim goes to private arbitration, the result is usually confidential and sets no public precedent.

Congress has already recognized the problem once. The Ending Forced Arbitration of Sexual Assault and Sexual Harassment Act of 2021 lets people bring those claims in court even if they signed an arbitration agreement.

The same reasoning applies to race, disability and religious discrimination claims. Public rights deserve public courts. People could still choose arbitration after a dispute arises, when they know what they are giving up.$t$, array[$t$9 U.S.C. § 1 et seq.$t$,$t$Ending Forced Arbitration of Sexual Assault and Sexual Harassment Act of 2021, Pub. L. No. 117-90$t$]::text[], true, true, false,
  now() - interval '8 days', now() - interval '8 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('800479cc-d4c7-509f-8d29-49fbf4e3cdeb', '573aba1b-085d-5c10-853d-6359e0afd0d6', 'argument', $t$Restore voting rights automatically when a prison sentence ends$t$, $t$Voting Rights$t$, 'State', $t$$t$, $t$Statute$t$, $t$State felony disenfranchisement laws$t$,
  $t$States should restore the right to vote automatically when a person leaves prison, without extra applications or waiting periods.$t$, $t$In many states, people who finish a prison sentence still cannot vote until they complete probation, pay fees or apply for restoration. The rules vary so much that many eligible people do not know they can vote. [citation needed: survey of state restoration rules]

Richardson v. Ramirez, 418 U.S. 24 (1974), allows states to disenfranchise people convicted of felonies. Allowing it is not the same as requiring it. States are free to choose a simpler rule.

Automatic restoration at release is easy to administer and easy to understand. It also ties voting to rejoining the community, which is the point of release.$t$, array[$t$Richardson v. Ramirez, 418 U.S. 24 (1974)$t$]::text[], false, false, false,
  now() - interval '7 days', now() - interval '7 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('5660f87c-2dad-5bbd-a2df-99eee00e496f', '7d827593-2df8-5162-aefd-72a30586a808', 'argument', $t$Acquitted conduct should never raise a sentence in state courts$t$, $t$Sentencing$t$, 'State', $t$$t$, $t$Court precedent or doctrine$t$, $t$Use of acquitted conduct at sentencing$t$,
  $t$If a jury acquits someone of a charge, a judge should not be able to increase their sentence based on that same conduct, and states should adopt that rule as federal guidelines now do.$t$, $t$Imagine being acquitted of a charge and then sentenced as if you had been convicted of it. Under long-standing practice, judges could do exactly that by finding the conduct by a lower standard of proof.

In 2024 the United States Sentencing Commission amended the federal guidelines to bar using acquitted conduct to calculate the guideline range. [citation needed: amendment number and effective date] Many states have no similar rule.

A jury's acquittal should mean something. States should adopt the same limit by statute or court rule so that a not guilty verdict cannot be undone at sentencing.$t$, '{}'::text[], true, false, false,
  now() - interval '6 days', now() - interval '6 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('6b3cb8f9-267d-59fa-8516-1846ddda9c31', '233d7db7-64a3-562f-b4db-b689b90f03a3', 'argument', $t$Hair braiders shouldn't need a full cosmetology license$t$, $t$Licensing & Occupational Rules$t$, 'State', $t$$t$, $t$Statute$t$, $t$State cosmetology licensing laws$t$,
  $t$Requiring hundreds of hours of cosmetology school to braid hair, when the schools rarely teach braiding, is a barrier to work with no safety benefit.$t$, $t$Natural hair braiding uses no chemicals, dyes or heat. Yet some states have required braiders to complete full cosmetology programs that spend little or no time on braiding. [citation needed: hours required by state]

Licensing is supposed to protect the public from real risks. When a license requires training that has nothing to do with the work, it mainly protects existing businesses from competition.

Many states have already exempted braiding or created a short, specific registration. The rest should follow, with simple health and sanitation rules that actually fit the work.$t$, '{}'::text[], false, true, false,
  now() - interval '5 days', now() - interval '5 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('2102cdef-15c9-54a8-abd9-b26046fc68a0', '0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'bill', $t$Tenant Right to Counsel Ordinance$t$, $t$Housing & Landlord-Tenant$t$, 'Local', $t$Columbus, Ohio$t$, $t$Ordinance$t$, $t$$t$,
  $t$Gives tenants facing eviction a free lawyer if their household income is at or below 200 percent of the federal poverty guidelines.$t$, $t$Section 1. Short title. This ordinance may be cited as the Tenant Right to Counsel Ordinance.

Section 2. Findings. Most tenants in eviction court appear without a lawyer, while most landlords are represented. [citation needed: local representation rates] Representation reduces wrongful evictions and the costs of homelessness that follow.

Section 3. Right to counsel. Any tenant who is a party to an eviction action in the municipal court, and whose household income is at or below 200 percent of the federal poverty guidelines, has the right to free legal representation.

Section 4. Administration. The city shall contract with one or more nonprofit legal aid providers to deliver representation under this ordinance, and shall report each year on the number of tenants served and case outcomes.

Section 5. Effective date. This ordinance takes effect one year after passage.$t$, '{}'::text[], true, false, true,
  now() - interval '13 days', now() - interval '13 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('aa4063e5-fb62-5da6-8e9e-915419c245f9', '29f44478-f565-59ea-88fc-d981b457c5ce', 'bill', $t$Geofence and Keyword Warrant Limits Act$t$, $t$Privacy & Technology$t$, 'Federal', $t$Nationwide$t$, $t$Statute$t$, $t$18 U.S.C. § 2703$t$,
  $t$Prohibits courts from issuing warrants that demand data on every user in an area or every person who searched a term, unless each person is named or described.$t$, $t$Section 1. Short title. This Act may be cited as the Geofence and Keyword Warrant Limits Act.

Section 2. Prohibition. No court may issue a warrant or order under section 2703 of title 18, United States Code, that requires a provider to disclose information about every user or device within a geographic area, or every user who searched for a word or phrase, unless the warrant names or particularly describes each person whose information is sought.

Section 3. Suppression. Information obtained in violation of section 2 may not be received in evidence in any trial, hearing or other proceeding.

Section 4. Reporting. The Administrative Office of the United States Courts shall publish an annual count of applications denied under this Act.

Section 5. Effective date. This Act takes effect 90 days after enactment.$t$, array[$t$18 U.S.C. § 2703$t$]::text[], true, true, true,
  now() - interval '12 days', now() - interval '12 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('58f94cda-dd42-5adb-b09d-4b059a1472a7', '7d827593-2df8-5162-aefd-72a30586a808', 'bill', $t$Driver's License Fairness Act$t$, $t$Licensing & Occupational Rules$t$, 'State', $t$Ohio$t$, $t$Statute$t$, $t$$t$,
  $t$Ends driver's license suspensions for unpaid fines and fees unless a court finds the person able to pay and willfully refusing.$t$, $t$Section 1. Short title. This Act may be cited as the Driver's License Fairness Act.

Section 2. Limit on suspension. No driver's license may be suspended, revoked or refused renewal for failure to pay a fine, fee or court cost unless a court, after notice and a hearing, finds that the person is able to pay and has willfully refused.

Section 3. Payment plans. Every court shall offer a payment plan of no more than two percent of the person's monthly income, or community service in place of payment.

Section 4. Reinstatement. Licenses currently suspended only for nonpayment shall be reinstated within 90 days of the effective date, without a reinstatement fee.

Section 5. Effective date. This Act takes effect six months after enactment.$t$, '{}'::text[], false, false, true,
  now() - interval '10 days', now() - interval '10 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('e0de1960-9679-5433-99be-f607e1bcb8b0', '4b7de0d6-2256-545f-9150-fc5216dfd7d7', 'bill', $t$Surplus Equity Refund Act$t$, $t$Takings$t$, 'State', $t$Michigan$t$, $t$Statute$t$, $t$$t$,
  $t$Requires counties to pay surplus proceeds from tax-foreclosure sales automatically to the former owner within 60 days.$t$, $t$Section 1. Short title. This Act may be cited as the Surplus Equity Refund Act.

Section 2. Automatic refund. When property is sold to satisfy unpaid property taxes, the county treasurer shall pay any proceeds above the taxes, interest and reasonable costs to the former owner of record within 60 days of the sale, without requiring a claim.

Section 3. Unclaimed funds. If the former owner cannot be located, the treasurer shall hold the surplus in trust for at least ten years and publish the owner's name on a public list.

Section 4. Effective date. This Act applies to sales held on or after its effective date.$t$, array[$t$Tyler v. Hennepin County, 598 U.S. 631 (2023)$t$]::text[], false, true, true,
  now() - interval '8 days', now() - interval '8 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('4cec679f-fb95-5270-acba-c2599fd778de', '233d7db7-64a3-562f-b4db-b689b90f03a3', 'bill', $t$Public Comment Protection Ordinance$t$, $t$Local Ordinances$t$, 'Local', $t$$t$, $t$Ordinance$t$, $t$$t$,
  $t$Protects residents' right to speak at public comment, including to criticize officials, with only neutral time and order rules.$t$, $t$Section 1. Short title. This ordinance may be cited as the Public Comment Protection Ordinance.

Section 2. Right to speak. Any person may speak during a public comment period on any matter within the council's jurisdiction, including criticism of the council, its members or city staff.

Section 3. Neutral rules. The presiding officer may set equal time limits and may stop a speaker only for conduct that actually disrupts the meeting, applied without regard to the speaker's viewpoint.

Section 4. Record. Any decision to stop a speaker shall be noted in the minutes with the reason.

Section 5. Effective date. This ordinance takes effect 30 days after passage.$t$, '{}'::text[], true, false, true,
  now() - interval '6 days', now() - interval '6 days')
on conflict (id) do nothing;

insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, single_subject, created_at, updated_at)
values ('f8dbae6e-57ec-5f17-b963-6d1370cf5077', '0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'bill', $t$Natural Hair Braiding Freedom Act$t$, $t$Licensing & Occupational Rules$t$, 'State', $t$Georgia$t$, $t$Statute$t$, $t$$t$,
  $t$Exempts natural hair braiding from cosmetology licensing and replaces it with a basic sanitation registration.$t$, $t$Section 1. Short title. This Act may be cited as the Natural Hair Braiding Freedom Act.

Section 2. Exemption. A person who braids, twists or locks natural hair, without chemicals, dyes or heat, is not required to hold a cosmetology license.

Section 3. Registration. A braider shall register with the state board, pay a fee of no more than 25 dollars, and complete a free online course of no more than four hours on sanitation and infection control.

Section 4. Effective date. This Act takes effect on January 1 following enactment.$t$, '{}'::text[], false, false, true,
  now() - interval '4 days', now() - interval '4 days')
on conflict (id) do nothing;

-- Thumbs up (and a few not-sound votes) from the test reviewers, spread over past days.
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '79010982-d110-5386-9522-84ebbd67de37', true, now() - interval '195 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '79010982-d110-5386-9522-84ebbd67de37', true, now() - interval '410 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '79010982-d110-5386-9522-84ebbd67de37', true, now() - interval '419 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '79010982-d110-5386-9522-84ebbd67de37', true, now() - interval '172 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', 'ae0394e8-a59a-5f1f-82a5-451e131f88b4', true, now() - interval '381 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', 'ae0394e8-a59a-5f1f-82a5-451e131f88b4', false, now() - interval '383 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', 'ae0394e8-a59a-5f1f-82a5-451e131f88b4', true, now() - interval '338 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', 'ae0394e8-a59a-5f1f-82a5-451e131f88b4', true, now() - interval '333 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', 'ae0394e8-a59a-5f1f-82a5-451e131f88b4', true, now() - interval '114 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', 'ae0394e8-a59a-5f1f-82a5-451e131f88b4', true, now() - interval '57 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '25a8f831-19e8-5ee0-be61-8fa62e8239a8', true, now() - interval '94 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '25a8f831-19e8-5ee0-be61-8fa62e8239a8', true, now() - interval '277 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '25a8f831-19e8-5ee0-be61-8fa62e8239a8', true, now() - interval '110 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '25a8f831-19e8-5ee0-be61-8fa62e8239a8', true, now() - interval '222 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '25a8f831-19e8-5ee0-be61-8fa62e8239a8', true, now() - interval '150 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '25a8f831-19e8-5ee0-be61-8fa62e8239a8', true, now() - interval '255 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '64e228de-3014-5cfa-90b4-55dd0f5d4772', true, now() - interval '183 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '64e228de-3014-5cfa-90b4-55dd0f5d4772', true, now() - interval '211 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', '64e228de-3014-5cfa-90b4-55dd0f5d4772', true, now() - interval '321 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '64e228de-3014-5cfa-90b4-55dd0f5d4772', true, now() - interval '144 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '64e228de-3014-5cfa-90b4-55dd0f5d4772', true, now() - interval '183 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '64e228de-3014-5cfa-90b4-55dd0f5d4772', true, now() - interval '108 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '46451904-89e2-5ff2-bbe1-921cc8b26a0f', true, now() - interval '101 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '46451904-89e2-5ff2-bbe1-921cc8b26a0f', true, now() - interval '287 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '46451904-89e2-5ff2-bbe1-921cc8b26a0f', false, now() - interval '92 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', '46451904-89e2-5ff2-bbe1-921cc8b26a0f', true, now() - interval '301 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '46451904-89e2-5ff2-bbe1-921cc8b26a0f', true, now() - interval '176 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '46451904-89e2-5ff2-bbe1-921cc8b26a0f', true, now() - interval '106 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '50a6d507-775d-5a70-a8d8-751fc56583a7', true, now() - interval '227 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '50a6d507-775d-5a70-a8d8-751fc56583a7', true, now() - interval '175 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '50a6d507-775d-5a70-a8d8-751fc56583a7', true, now() - interval '220 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '50a6d507-775d-5a70-a8d8-751fc56583a7', true, now() - interval '83 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '3086b235-9f27-5710-8b9f-94da25809076', true, now() - interval '192 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '3086b235-9f27-5710-8b9f-94da25809076', true, now() - interval '120 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '3086b235-9f27-5710-8b9f-94da25809076', true, now() - interval '79 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', '3086b235-9f27-5710-8b9f-94da25809076', true, now() - interval '68 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '3086b235-9f27-5710-8b9f-94da25809076', false, now() - interval '185 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '3086b235-9f27-5710-8b9f-94da25809076', true, now() - interval '185 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', '2fdc505f-4cb9-54e6-83bc-3f421129f77a', true, now() - interval '201 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '2fdc505f-4cb9-54e6-83bc-3f421129f77a', true, now() - interval '144 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '2fdc505f-4cb9-54e6-83bc-3f421129f77a', true, now() - interval '157 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '2fdc505f-4cb9-54e6-83bc-3f421129f77a', false, now() - interval '62 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'f32cca79-31fe-5fe5-b5a9-87e68f701fb8', true, now() - interval '188 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', 'f32cca79-31fe-5fe5-b5a9-87e68f701fb8', true, now() - interval '112 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', 'f32cca79-31fe-5fe5-b5a9-87e68f701fb8', true, now() - interval '197 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', 'f32cca79-31fe-5fe5-b5a9-87e68f701fb8', false, now() - interval '102 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', 'f32cca79-31fe-5fe5-b5a9-87e68f701fb8', true, now() - interval '127 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '258d3cf0-a4c0-5d23-8a14-d84f881c361a', true, now() - interval '97 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '258d3cf0-a4c0-5d23-8a14-d84f881c361a', true, now() - interval '172 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', '258d3cf0-a4c0-5d23-8a14-d84f881c361a', false, now() - interval '33 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '258d3cf0-a4c0-5d23-8a14-d84f881c361a', true, now() - interval '28 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '258d3cf0-a4c0-5d23-8a14-d84f881c361a', true, now() - interval '102 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '258d3cf0-a4c0-5d23-8a14-d84f881c361a', true, now() - interval '69 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '800479cc-d4c7-509f-8d29-49fbf4e3cdeb', true, now() - interval '140 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', '800479cc-d4c7-509f-8d29-49fbf4e3cdeb', true, now() - interval '99 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '800479cc-d4c7-509f-8d29-49fbf4e3cdeb', true, now() - interval '125 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '800479cc-d4c7-509f-8d29-49fbf4e3cdeb', true, now() - interval '114 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '5660f87c-2dad-5bbd-a2df-99eee00e496f', false, now() - interval '76 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '5660f87c-2dad-5bbd-a2df-99eee00e496f', true, now() - interval '100 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '5660f87c-2dad-5bbd-a2df-99eee00e496f', true, now() - interval '85 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '5660f87c-2dad-5bbd-a2df-99eee00e496f', true, now() - interval '14 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', '5660f87c-2dad-5bbd-a2df-99eee00e496f', true, now() - interval '85 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '5660f87c-2dad-5bbd-a2df-99eee00e496f', true, now() - interval '93 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '5660f87c-2dad-5bbd-a2df-99eee00e496f', true, now() - interval '40 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', '6b3cb8f9-267d-59fa-8516-1846ddda9c31', true, now() - interval '58 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '6b3cb8f9-267d-59fa-8516-1846ddda9c31', true, now() - interval '30 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '2102cdef-15c9-54a8-abd9-b26046fc68a0', true, now() - interval '70 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '2102cdef-15c9-54a8-abd9-b26046fc68a0', true, now() - interval '206 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '2102cdef-15c9-54a8-abd9-b26046fc68a0', true, now() - interval '310 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', 'aa4063e5-fb62-5da6-8e9e-915419c245f9', true, now() - interval '184 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', 'aa4063e5-fb62-5da6-8e9e-915419c245f9', true, now() - interval '195 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'aa4063e5-fb62-5da6-8e9e-915419c245f9', true, now() - interval '116 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', 'aa4063e5-fb62-5da6-8e9e-915419c245f9', true, now() - interval '84 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', 'aa4063e5-fb62-5da6-8e9e-915419c245f9', true, now() - interval '243 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '58f94cda-dd42-5adb-b09d-4b059a1472a7', false, now() - interval '32 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '58f94cda-dd42-5adb-b09d-4b059a1472a7', true, now() - interval '82 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '58f94cda-dd42-5adb-b09d-4b059a1472a7', false, now() - interval '117 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '58f94cda-dd42-5adb-b09d-4b059a1472a7', true, now() - interval '149 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '58f94cda-dd42-5adb-b09d-4b059a1472a7', true, now() - interval '98 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', '58f94cda-dd42-5adb-b09d-4b059a1472a7', true, now() - interval '235 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', 'e0de1960-9679-5433-99be-f607e1bcb8b0', true, now() - interval '136 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'e0de1960-9679-5433-99be-f607e1bcb8b0', true, now() - interval '129 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', 'e0de1960-9679-5433-99be-f607e1bcb8b0', true, now() - interval '107 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '4cec679f-fb95-5270-acba-c2599fd778de', true, now() - interval '10 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '4cec679f-fb95-5270-acba-c2599fd778de', true, now() - interval '14 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '4cec679f-fb95-5270-acba-c2599fd778de', true, now() - interval '104 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '4cec679f-fb95-5270-acba-c2599fd778de', true, now() - interval '138 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '4cec679f-fb95-5270-acba-c2599fd778de', false, now() - interval '96 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', 'f8dbae6e-57ec-5f17-b963-6d1370cf5077', true, now() - interval '23 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', 'f8dbae6e-57ec-5f17-b963-6d1370cf5077', true, now() - interval '7 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', 'f8dbae6e-57ec-5f17-b963-6d1370cf5077', true, now() - interval '23 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', 'f8dbae6e-57ec-5f17-b963-6d1370cf5077', true, now() - interval '81 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', 'f8dbae6e-57ec-5f17-b963-6d1370cf5077', false, now() - interval '87 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', 'f8dbae6e-57ec-5f17-b963-6d1370cf5077', true, now() - interval '59 hours') on conflict do nothing;

-- Markups (private reviews) on the test posts.
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('5dcb7de1-8fe3-50bd-99b6-7edc5735f93f', '79010982-d110-5386-9522-84ebbd67de37', '07995813-2bde-5f2c-b299-9881a331e090', 1, $t$Geofence warrants ask a company to hand over location records for every device inside a drawn area during a window of time.$t$, 0, $t$This is a strong opener. Consider saying who keeps the records, since readers may not know.$t$, $t$Geofence warrants ask a company like Google to hand over location records for every device inside a drawn area during a window of time.$t$, 'accepted', now() - interval '17 days', now() - interval '1 day')
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('32a3686b-3ccd-55ba-be9a-54eeb6fe2f53', '79010982-d110-5386-9522-84ebbd67de37', '573aba1b-085d-5c10-853d-6359e0afd0d6', 1, $t$That makes the suspect list everyone who happened to be nearby, not someone the police have cause to suspect.$t$, 1, $t$Could you add one real example of an innocent person caught in a geofence?$t$, null, 'open', now() - interval '17 days', null)
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('6103b3b2-af5c-56a1-8b13-4ef8bf4f48d5', '79010982-d110-5386-9522-84ebbd67de37', '233d7db7-64a3-562f-b4db-b689b90f03a3', 1, null, null, $t$Easy to follow even for a non-lawyer. Thank you.$t$, null, 'open', now() - interval '17 days', null)
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('f762df14-2131-5511-8365-4e097d2dc912', 'ae0394e8-a59a-5f1f-82a5-451e131f88b4', '0cd00891-0a75-56ad-9d6c-d307c6d697ea', 1, $t$Many people lose their driver's licenses for unpaid fines and fees rather than for unsafe driving.$t$, 0, $t$Many is vague. If you can find a number, use it.$t$, null, 'open', now() - interval '15 days', null)
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('05b4533a-827e-5799-8755-b85ab1c093b4', 'ae0394e8-a59a-5f1f-82a5-451e131f88b4', '0ebfc5f4-0a42-57a5-84d0-9d73396e988b', 1, null, null, $t$You might address how states should handle people who truly refuse to pay.$t$, null, 'dismissed', now() - interval '15 days', now() - interval '1 day')
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('ea082c77-5187-5a3f-befb-2332a7abf2ad', '25a8f831-19e8-5ee0-be61-8fa62e8239a8', '573aba1b-085d-5c10-853d-6359e0afd0d6', 1, $t$Qualified immunity protects officials unless they violated clearly established law.$t$, 0, $t$Clear framing.$t$, $t$Qualified immunity shields officials from lawsuits unless they violated clearly established law.$t$, 'open', now() - interval '14 days', null)
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('b6c46852-5a97-5a1c-a85b-a9a7367b50e4', '64e228de-3014-5cfa-90b4-55dd0f5d4772', '7d827593-2df8-5162-aefd-72a30586a808', 1, $t$Many public defenders carry caseloads far above what national standards recommend. [citation needed: recent caseload study]$t$, 1, $t$Add the national standard you mean, so readers can check it.$t$, null, 'open', now() - interval '13 days', null)
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('dfd9855b-153d-5111-89d7-ff9eeb573302', '46451904-89e2-5ff2-bbe1-921cc8b26a0f', '4b7de0d6-2256-545f-9150-fc5216dfd7d7', 1, $t$When a county sells a home for unpaid taxes, the sale often brings in far more than the debt.$t$, 0, $t$Good. A short example with numbers would make the surplus problem vivid.$t$, null, 'accepted', now() - interval '12 days', now() - interval '1 day')
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('b196ae64-205a-5225-882c-86703512888e', '50a6d507-775d-5a70-a8d8-751fc56583a7', '0ebfc5f4-0a42-57a5-84d0-9d73396e988b', 1, null, null, $t$Maybe one sentence on what Chevron deference was, for non-lawyers.$t$, $t$Loper Bright Enterprises v. Raimondo overruled Chevron deference, the rule that courts defer to an agency's reasonable reading of an unclear statute.$t$, 'open', now() - interval '10 days', null)
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('9712babd-61f3-5aec-9132-8082f1b629c7', '3086b235-9f27-5710-8b9f-94da25809076', '573aba1b-085d-5c10-853d-6359e0afd0d6', 1, $t$Most criminal cases end in a plea bargain, not a trial.$t$, 0, $t$This is the key point. Bold it or lead with it.$t$, null, 'open', now() - interval '9 days', null)
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('a26709a6-5dff-5d4a-9537-5579df2e717d', '2fdc505f-4cb9-54e6-83bc-3f421129f77a', '29f44478-f565-59ea-88fc-d981b457c5ce', 1, null, null, $t$The warrant idea is good, but say who would audit the public log.$t$, null, 'open', now() - interval '8 days', null)
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('bf3f3039-6091-5118-85ea-466065a76830', 'f32cca79-31fe-5fe5-b5a9-87e68f701fb8', '0cd00891-0a75-56ad-9d6c-d307c6d697ea', 1, $t$Once it does, it cannot pick speakers based on whether they agree with the council.$t$, 1, $t$Is there a case closer to city council meetings? Rosenberger is about a university.$t$, null, 'open', now() - interval '7 days', null)
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('d3a54985-e15b-5616-ab33-243dac71b475', '258d3cf0-a4c0-5d23-8a14-d84f881c361a', '07995813-2bde-5f2c-b299-9881a331e090', 1, null, null, $t$Consider citing the Federal Arbitration Act's text on what Congress can carve out.$t$, null, 'open', now() - interval '6 days', null)
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('76000041-3249-55fe-b923-2cbdd538c308', '2102cdef-15c9-54a8-abd9-b26046fc68a0', '0ebfc5f4-0a42-57a5-84d0-9d73396e988b', 1, null, null, $t$Section 3 should say whether the right covers appeals.$t$, null, 'open', now() - interval '11 days', null)
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('b6bd81a6-13f6-5d95-8ef8-0e123584cf88', 'aa4063e5-fb62-5da6-8e9e-915419c245f9', '233d7db7-64a3-562f-b4db-b689b90f03a3', 1, null, null, $t$Should Section 2 also cover tower dumps?$t$, null, 'open', now() - interval '10 days', null)
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('9f6c5944-14d5-5fcb-be06-8be6932727ff', '58f94cda-dd42-5adb-b09d-4b059a1472a7', '573aba1b-085d-5c10-853d-6359e0afd0d6', 1, null, null, $t$Section 3: two percent of income may still be too much for people with no income.$t$, null, 'open', now() - interval '8 days', null)
on conflict (id) do nothing;

-- Comments and a counterargument.
insert into public.comments (id, post_id, author_id, kind, body, created_at) values ('e640dbdd-be79-501a-b5ec-7e938e30adb7', '79010982-d110-5386-9522-84ebbd67de37', '29f44478-f565-59ea-88fc-d981b457c5ce', 'comment', $t$The Fifth Circuit has addressed geofence warrants directly. Worth adding once you confirm the cite.$t$, now() - interval '16 days') on conflict (id) do nothing;
insert into public.comments (id, post_id, author_id, kind, body, created_at) values ('a9080819-bff7-5fa4-b85e-c629af0441da', '79010982-d110-5386-9522-84ebbd67de37', '4b7de0d6-2256-545f-9150-fc5216dfd7d7', 'counter', $t$Counterpoint: geofence data has solved real cases where there were no other leads. The answer may be tighter limits, not a ban.$t$, now() - interval '16 days') on conflict (id) do nothing;
insert into public.comments (id, post_id, author_id, kind, body, created_at) values ('ed9d907c-86f8-5c0e-99ec-6e1b57c3ea96', '46451904-89e2-5ff2-bbe1-921cc8b26a0f', '7d827593-2df8-5162-aefd-72a30586a808', 'comment', $t$Michigan's experience after Tyler might make a good example here.$t$, now() - interval '11 days') on conflict (id) do nothing;
insert into public.comments (id, post_id, author_id, kind, body, created_at) values ('339e98a9-f53d-5e7a-93af-45433ef4fa4f', '800479cc-d4c7-509f-8d29-49fbf4e3cdeb', '233d7db7-64a3-562f-b4db-b689b90f03a3', 'comment', $t$My state restored rights automatically a few years ago and nobody noticed any problems.$t$, now() - interval '4 days') on conflict (id) do nothing;

-- One test report for the moderator Review queue.
insert into public.flags (id, user_id, post_id, reason, note) values ('8d1c159c-4b5e-5811-9296-0f32a2aff706', '4b7de0d6-2256-545f-9150-fc5216dfd7d7', 'e0de1960-9679-5433-99be-f607e1bcb8b0', 'Spam', $t$Test flag: this is a test report for the moderator review queue.$t$) on conflict (id) do nothing;

-- Your own posts: thumbs up from five test reviewers, and two review notes each, on your six newest posts.
do $$
declare p record; r uuid; n int := 0;
  testers uuid[] := array['0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '7d827593-2df8-5162-aefd-72a30586a808', '07995813-2bde-5f2c-b299-9881a331e090', '233d7db7-64a3-562f-b4db-b689b90f03a3', '0cd00891-0a75-56ad-9d6c-d307c6d697ea', '29f44478-f565-59ea-88fc-d981b457c5ce', '573aba1b-085d-5c10-853d-6359e0afd0d6', '4b7de0d6-2256-545f-9150-fc5216dfd7d7']::uuid[];
  notes text[] := array[
    'Clear and persuasive. The second paragraph could use one concrete example.',
    'Strong thesis. Consider answering the most obvious objection directly.',
    'I would cite the specific statute or case you mean, so readers can check it.',
    'Well organized. A shorter title might get more readers.'];
begin
  for p in select id, version, author_id from public.posts
           where author_id <> all(testers) and not hidden and not unpublished
           order by created_at desc limit 6 loop
    for k in 1..5 loop
      r := testers[k];
      insert into public.votes (user_id, post_id, sound) values (r, p.id, k <> 4) on conflict do nothing;
    end loop;
    for k in 1..2 loop
      r := testers[k + 5];
      if not exists (select 1 from public.markups where post_id = p.id and reviewer_id = r) then
        insert into public.markups (post_id, reviewer_id, post_version, note)
        values (p.id, r, p.version, notes[1 + (n + k) % 4]);
      end if;
    end loop;
    n := n + 1;
  end loop;
end $$;

commit;

-- Two evenly split posts, so "Most contested this week" has something to show.
update public.votes v set sound = (rn % 2 = 0)
from (select user_id, post_id, row_number() over (partition by post_id order by user_id) as rn
      from public.votes
      where post_id in (select id from public.posts
                        where title in ('Driver''s License Fairness Act',
                                        'Tax-foreclosure surplus should be refunded automatically'))
        and user_id in (select id from auth.users where email like '%@test.loki.invalid')) s
where v.user_id = s.user_id and v.post_id = s.post_id;
