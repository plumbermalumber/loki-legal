-- LOKI test data: 20 test reviewers, 49 arguments and bills, thumbs up, markups, comments, flags, a Used in court report and a test poll.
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

-- ============================================================
-- 30 more examples (added Dec 2026): 12 more test reviewers, 30 posts across every topic,
-- and every feature: AI-assisted labels, anonymous posts, work in progress, votes only, hidden change history,
-- verified tiers, evenly split votes, challenges (arguing against a post), accepted and open markups,
-- three flags on one post for the moderator Review queue, a Used in court report and a test poll.
begin;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '99473d51-1e49-54fd-b852-bf9e594f6eeb', 'authenticated', 'authenticated', 'tester9@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', $t$Priya Raman$t$, $t$Attorney$t$, $t$(Test account)$t$, array[$t$Civil Rights$t$,$t$Government$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '789f91d6-2e99-5031-b8e7-c27e4d692592', 'authenticated', 'authenticated', 'tester10@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('789f91d6-2e99-5031-b8e7-c27e4d692592', $t$Marcus Hale$t$, $t$Law student$t$, $t$(Test account)$t$, array[$t$Criminal$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('789f91d6-2e99-5031-b8e7-c27e4d692592', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '62a59995-eba0-57ae-aea8-60931164b9b8', 'authenticated', 'authenticated', 'tester11@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('62a59995-eba0-57ae-aea8-60931164b9b8', $t$Lena Brooks$t$, $t$Paralegal$t$, $t$(Test account)$t$, array[$t$Civil & Property$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('62a59995-eba0-57ae-aea8-60931164b9b8', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '89a42db7-723b-514d-9df2-dd644ed37201', 'authenticated', 'authenticated', 'tester12@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('89a42db7-723b-514d-9df2-dd644ed37201', $t$Omar Siddiqui$t$, $t$Interested citizen$t$, $t$(Test account)$t$, array[$t$Constitutional$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('89a42db7-723b-514d-9df2-dd644ed37201', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', 'authenticated', 'authenticated', 'tester13@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', $t$June Park$t$, $t$Law professor$t$, $t$(Test account)$t$, array[$t$Government$t$,$t$Constitutional$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'cfce0c7a-c908-507a-8741-6b7def2f7d62', 'authenticated', 'authenticated', 'tester14@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('cfce0c7a-c908-507a-8741-6b7def2f7d62', $t$Caleb Ortiz$t$, $t$Self-represented (pro se)$t$, $t$(Test account)$t$, array[$t$Civil & Property$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('cfce0c7a-c908-507a-8741-6b7def2f7d62', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '7500f357-3c7c-54fe-8d6b-c26f58268698', 'authenticated', 'authenticated', 'tester15@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('7500f357-3c7c-54fe-8d6b-c26f58268698', $t$Ruth Adeyemi$t$, $t$Lay advocate$t$, $t$(Test account)$t$, array[$t$Civil Rights$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('7500f357-3c7c-54fe-8d6b-c26f58268698', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '7c10c670-d6a0-5371-970a-7ee3d070cc4a', 'authenticated', 'authenticated', 'tester16@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('7c10c670-d6a0-5371-970a-7ee3d070cc4a', $t$Gus Whitfield$t$, $t$Jailhouse lawyer$t$, $t$(Test account)$t$, array[$t$Criminal$t$,$t$Constitutional$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('7c10c670-d6a0-5371-970a-7ee3d070cc4a', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'e9915786-ed42-5a3e-b2b1-f3776a26c4cc', 'authenticated', 'authenticated', 'tester17@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('e9915786-ed42-5a3e-b2b1-f3776a26c4cc', $t$Nora Quinn$t$, $t$Researcher$t$, $t$(Test account)$t$, array[$t$Other$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('e9915786-ed42-5a3e-b2b1-f3776a26c4cc', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '8597882b-722a-5590-b490-595ab9c16db3', 'authenticated', 'authenticated', 'tester18@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('8597882b-722a-5590-b490-595ab9c16db3', $t$Tariq Bell$t$, $t$Interested citizen$t$, $t$(Test account)$t$, array[$t$Government$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('8597882b-722a-5590-b490-595ab9c16db3', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', '704ec18e-a7d8-58b8-811b-66fa213a098b', 'authenticated', 'authenticated', 'tester19@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('704ec18e-a7d8-58b8-811b-66fa213a098b', $t$Ivy Chen$t$, $t$Law student$t$, $t$(Test account)$t$, array[$t$Constitutional$t$,$t$Other$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('704ec18e-a7d8-58b8-811b-66fa213a098b', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;
insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  created_at, updated_at, raw_app_meta_data, raw_user_meta_data, confirmation_token, recovery_token, email_change_token_new, email_change)
values ('00000000-0000-0000-0000-000000000000', 'acbe22c0-8f73-581a-9262-51f978340501', 'authenticated', 'authenticated', 'tester20@test.loki.invalid', '', now() - interval '60 days',
  now() - interval '60 days', now(), '{"provider":"email","providers":["email"]}', '{}', '', '', '', '')
on conflict (id) do nothing;
insert into public.profiles (id, pen_name, role, bio, interests) values ('acbe22c0-8f73-581a-9262-51f978340501', $t$Wes Navarro$t$, $t$Attorney$t$, $t$(Test account)$t$, array[$t$Criminal$t$,$t$Civil Rights$t$]::text[])
on conflict (id) do nothing;
insert into public.voter_status (user_id, device_verified_at) values ('acbe22c0-8f73-581a-9262-51f978340501', now() - interval '59 days')
on conflict (user_id) do update set device_verified_at = excluded.device_verified_at;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('ccbe3956-7a79-57a5-83b0-f83698285649', '233d7db7-64a3-562f-b4db-b689b90f03a3', 'argument', $t$Public comment periods cannot ban criticism of officials$t$, $t$1st Amendment: Speech & Press$t$, 'Local', $t$Springfield, Ohio$t$, $t$Ordinance$t$, $t$City council rules of decorum$t$,
  $t$Once a city council opens a public comment period, it cannot cut off speakers for criticizing council members by name.$t$, $t$Many councils have rules that forbid 'personal attacks' during public comment. In practice these rules are used to silence people who criticize officials.

A public comment period is a limited public forum. The government may limit topics and time, but it may not discriminate by viewpoint. Praise of a council member is allowed while criticism is cut off, which is viewpoint discrimination.

The best objection is that decorum keeps meetings orderly. Time limits and rules against disruption already do that without picking sides.$t$, array[$t$Rosenberger v. Rector & Visitors of Univ. of Va., 515 U.S. 819 (1995)$t$,$t$U.S. Const. amend. I$t$]::text[], false, true, false, false, 2, false, false, true, null,
  now() - interval '19 days', now() - interval '3 hours')
on conflict (id) do nothing;
insert into public.post_versions (post_id, version, title, thesis, body, citations, replaced_at) values ('ccbe3956-7a79-57a5-83b0-f83698285649', 1, $t$Public comment periods cannot ban criticism of officials$t$, $t$Once a city council opens a public comment period, it cannot cut off speakers for criticizing council members by name.$t$, $t$Many councils have rules against personal attacks during public comment. In practice these rules are used to silence people who criticize officials.

A public comment period is a limited public forum. The government may limit topics and time, but it may not discriminate by viewpoint. Praise of a council member is allowed while criticism is cut off, which is viewpoint discrimination.

The best objection is that decorum keeps meetings orderly. Time limits and rules against disruption already do that without picking sides.$t$, array[$t$Rosenberger v. Rector & Visitors of Univ. of Va., 515 U.S. 819 (1995)$t$,$t$U.S. Const. amend. I$t$]::text[], now() - interval '18 days') on conflict do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('c01e62f3-36f6-5f3e-9b5a-c37bffbcb8dd', 'ccbe3956-7a79-57a5-83b0-f83698285649', '62a59995-eba0-57ae-aea8-60931164b9b8', 1, $t$Many councils have rules against personal attacks during public comment.$t$, 0, $t$Tighter and more precise this way.$t$, $t$Many councils have rules that forbid 'personal attacks' during public comment.$t$, 'accepted', now() - interval '19 days', now() - interval '18 days')
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('8723de83-d4fa-591d-af18-396a534a726f', 'ccbe3956-7a79-57a5-83b0-f83698285649', '89a42db7-723b-514d-9df2-dd644ed37201', 1, null, null, $t$Clear argument. One more example would help.$t$, null, 'dismissed', now() - interval '19 days', now() - interval '18 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '426 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '336 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '179 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('cfce0c7a-c908-507a-8741-6b7def2f7d62', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '275 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('e9915786-ed42-5a3e-b2b1-f3776a26c4cc', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '452 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('acbe22c0-8f73-581a-9262-51f978340501', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '35 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '206 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7c10c670-d6a0-5371-970a-7ee3d070cc4a', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '13 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '128 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '413 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '289 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('89a42db7-723b-514d-9df2-dd644ed37201', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '345 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7500f357-3c7c-54fe-8d6b-c26f58268698', 'ccbe3956-7a79-57a5-83b0-f83698285649', true, now() - interval '144 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('8597882b-722a-5590-b490-595ab9c16db3', 'ccbe3956-7a79-57a5-83b0-f83698285649', false, now() - interval '391 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('8d5ca987-392c-58c1-8d47-d89d1a999ee7', '62a59995-eba0-57ae-aea8-60931164b9b8', 'argument', $t$Prison chaplain access should not depend on the inmate's faith$t$, $t$1st Amendment: Religion$t$, 'State', $t$Texas$t$, $t$Agency policy or practice$t$, $t$Prison chaplaincy policy$t$,
  $t$States that provide chaplains to inmates must offer comparable access to clergy of every faith that inmates practice.$t$, $t$Most state prisons hire chaplains, but the chaplains are overwhelmingly from a few faiths. Inmates of other faiths may wait months for a visit from their own clergy.

The Religious Land Use and Institutionalized Persons Act bars a substantial burden on religious exercise unless the prison shows a compelling interest and uses the least restrictive means. Denying equal clergy access is a substantial burden with no compelling reason behind it.

Volunteer clergy programs are a cheap fix. Prisons should be required to approve qualified volunteers on the same terms for every faith.$t$, array[$t$42 U.S.C. § 2000cc-1$t$,$t$Holt v. Hobbs, 574 U.S. 352 (2015)$t$]::text[], true, false, false, false, 1, false, false, true, null,
  now() - interval '15 days', now() - interval '15 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('789f91d6-2e99-5031-b8e7-c27e4d692592', '8d5ca987-392c-58c1-8d47-d89d1a999ee7', true, now() - interval '259 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '8d5ca987-392c-58c1-8d47-d89d1a999ee7', true, now() - interval '155 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('8597882b-722a-5590-b490-595ab9c16db3', '8d5ca987-392c-58c1-8d47-d89d1a999ee7', true, now() - interval '92 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '8d5ca987-392c-58c1-8d47-d89d1a999ee7', true, now() - interval '269 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('cfce0c7a-c908-507a-8741-6b7def2f7d62', '8d5ca987-392c-58c1-8d47-d89d1a999ee7', false, now() - interval '330 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '8d5ca987-392c-58c1-8d47-d89d1a999ee7', false, now() - interval '96 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '8d5ca987-392c-58c1-8d47-d89d1a999ee7', false, now() - interval '242 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '8d5ca987-392c-58c1-8d47-d89d1a999ee7', false, now() - interval '331 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('acbe22c0-8f73-581a-9262-51f978340501', '8d5ca987-392c-58c1-8d47-d89d1a999ee7', false, now() - interval '170 hours') on conflict do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('a6ca0e9b-f3c6-5a43-af89-26b58f803ff6', '8d5ca987-392c-58c1-8d47-d89d1a999ee7', '99473d51-1e49-54fd-b852-bf9e594f6eeb', 1, null, null, $t$Say who this would affect most, in one sentence.$t$, null, 'open', now() - interval '14 days', null)
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('fa437ca7-42dc-5040-8167-aea05b6aa798', '8597882b-722a-5590-b490-595ab9c16db3', 'argument', $t$Red flag laws need a prompt hearing to survive the Second Amendment$t$, $t$2nd Amendment$t$, 'State', $t$Multiple states$t$, $t$Statute$t$, $t$Extreme risk protection order statutes$t$,
  $t$Extreme risk protection orders are constitutional only if the person gets a full hearing within days, not weeks.$t$, $t$Extreme risk laws let a court take guns from someone who poses a danger. After United States v. Rahimi, temporarily disarming a person found to be dangerous fits the nation's historical tradition.

But the tradition Rahimi relied on involved judicial findings. An order issued without the person present is only defensible if a real hearing follows quickly.

States should require a full hearing within 14 days, with the burden on the petitioner to prove danger by clear and convincing evidence.$t$, array[$t$United States v. Rahimi, 602 U.S. 680 (2024)$t$]::text[], false, true, false, false, 1, false, false, true, null,
  now() - interval '23 days', now() - interval '23 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7c10c670-d6a0-5371-970a-7ee3d070cc4a', 'fa437ca7-42dc-5040-8167-aea05b6aa798', true, now() - interval '219 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('e9915786-ed42-5a3e-b2b1-f3776a26c4cc', 'fa437ca7-42dc-5040-8167-aea05b6aa798', true, now() - interval '489 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', 'fa437ca7-42dc-5040-8167-aea05b6aa798', true, now() - interval '379 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('89a42db7-723b-514d-9df2-dd644ed37201', 'fa437ca7-42dc-5040-8167-aea05b6aa798', true, now() - interval '443 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', 'fa437ca7-42dc-5040-8167-aea05b6aa798', true, now() - interval '307 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('02033b81-2066-59e7-99a6-afc3fe0eaa37', '0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'argument', $t$Civil forfeiture should require a criminal conviction$t$, $t$5th Amendment: Due Process & Self-Incrimination$t$, 'Federal', $t$$t$, $t$Statute$t$, $t$Civil asset forfeiture$t$,
  $t$The government should not be able to keep property through civil forfeiture unless the owner is convicted of a related crime.$t$, $t$Civil forfeiture lets the government sue property itself, so the owner never gets the protections of a criminal case. People who are never charged can lose cash, cars and homes.

Due process requires a meaningful chance to be heard before the government takes property. Forcing an uncharged owner to prove their own innocence turns that rule upside down.

The objection is that forfeiture strips profits from crime. A conviction requirement keeps that power for real criminals while protecting innocent owners.$t$, array[$t$Culley v. Marshall, 601 U.S. 377 (2024)$t$,$t$U.S. Const. amend. V$t$]::text[], false, true, false, false, 1, false, false, true, null,
  now() - interval '5 days', now() - interval '5 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('89a42db7-723b-514d-9df2-dd644ed37201', '02033b81-2066-59e7-99a6-afc3fe0eaa37', true, now() - interval '75 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '02033b81-2066-59e7-99a6-afc3fe0eaa37', true, now() - interval '71 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('8597882b-722a-5590-b490-595ab9c16db3', '02033b81-2066-59e7-99a6-afc3fe0eaa37', true, now() - interval '118 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '02033b81-2066-59e7-99a6-afc3fe0eaa37', true, now() - interval '33 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '02033b81-2066-59e7-99a6-afc3fe0eaa37', true, now() - interval '109 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', '02033b81-2066-59e7-99a6-afc3fe0eaa37', false, now() - interval '51 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '02033b81-2066-59e7-99a6-afc3fe0eaa37', false, now() - interval '93 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7c10c670-d6a0-5371-970a-7ee3d070cc4a', '02033b81-2066-59e7-99a6-afc3fe0eaa37', false, now() - interval '101 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('704ec18e-a7d8-58b8-811b-66fa213a098b', '02033b81-2066-59e7-99a6-afc3fe0eaa37', false, now() - interval '106 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7500f357-3c7c-54fe-8d6b-c26f58268698', '02033b81-2066-59e7-99a6-afc3fe0eaa37', false, now() - interval '82 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('e3bd6845-e149-5144-97e4-e43254e0a63b', '89a42db7-723b-514d-9df2-dd644ed37201', 'argument', $t$Gifted programs that rely only on teacher referrals violate equal protection$t$, $t$14th Amendment: Equal Protection$t$, 'Local', $t$Austin, Texas$t$, $t$Agency policy or practice$t$, $t$School district gifted admissions$t$,
  $t$When a school district admits students to gifted programs only by teacher referral and the results track race, it must switch to universal screening.$t$, $t$Districts that screen every student find far more gifted children from groups that referrals overlook. Referral-only systems leave talent undiscovered.

A facially neutral policy does not violate equal protection just because of disparate results. But a district that knows its process is skewed and keeps it anyway invites a finding of intent.

Universal screening costs little, treats every child the same and removes the doubt.$t$, '{}'::text[], false, false, false, false, 2, false, false, true, null,
  now() - interval '19 days', now() - interval '18 days')
on conflict (id) do nothing;
insert into public.post_versions (post_id, version, title, thesis, body, citations, replaced_at) values ('e3bd6845-e149-5144-97e4-e43254e0a63b', 1, $t$Gifted programs that rely only on teacher referrals violate equal protection$t$, $t$When a school district admits students to gifted programs only by teacher referral and the results track race, it must switch to universal screening.$t$, $t$Districts that test all students find more gifted kids. Referral-only systems leave talent undiscovered.

A facially neutral policy does not violate equal protection just because of disparate results. But a district that knows its process is skewed and keeps it anyway invites a finding of intent.

Universal screening costs little, treats every child the same and removes the doubt.$t$, '{}'::text[], now() - interval '18 days') on conflict do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('5e2ceba6-6db7-5049-b256-bb0e80b9e67c', 'e3bd6845-e149-5144-97e4-e43254e0a63b', '62a59995-eba0-57ae-aea8-60931164b9b8', 1, $t$Districts that test all students find more gifted kids.$t$, 0, $t$Tighter and more precise this way.$t$, $t$Districts that screen every student find far more gifted children from groups that referrals overlook.$t$, 'accepted', now() - interval '19 days', now() - interval '18 days')
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('00f8c267-be53-5d04-bec7-948973f95839', 'e3bd6845-e149-5144-97e4-e43254e0a63b', '89a42db7-723b-514d-9df2-dd644ed37201', 1, null, null, $t$Clear argument. One more example would help.$t$, null, 'dismissed', now() - interval '19 days', now() - interval '18 days')
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('b9b1b640-4c00-5d4b-aa7e-c746132d56ff', 'e3bd6845-e149-5144-97e4-e43254e0a63b', '0ebfc5f4-0a42-57a5-84d0-9d73396e988b', 1, null, null, $t$Strong thesis. Answer the most obvious objection head on.$t$, null, 'open', now() - interval '18 days', null)
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('910aedcd-180e-5f78-ac32-2652f5135330', '704ec18e-a7d8-58b8-811b-66fa213a098b', 'bill', $t$Pretrial Liberty Act$t$, $t$Criminal Procedure$t$, 'State', $t$New York$t$, $t$Statute$t$, $t$Bail statute$t$,
  $t$No one should be held in jail before trial only because they cannot afford to pay money bail.$t$, $t$SECTION 1. SHORT TITLE.
This Act may be cited as the Pretrial Liberty Act.

SEC. 2. ABILITY TO PAY.
(a) Before setting money bail, the court shall find what the person can afford to pay.
(b) The court shall not set money bail in an amount the person cannot pay.

SEC. 3. DETENTION HEARING.
A person may be held without bail only after a hearing at which the prosecution proves by clear and convincing evidence that no condition of release will reasonably assure public safety.$t$, array[$t$Bearden v. Georgia, 461 U.S. 660 (1983)$t$]::text[], true, false, false, true, 1, false, false, true, null,
  now() - interval '6 days', now() - interval '6 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '910aedcd-180e-5f78-ac32-2652f5135330', true, now() - interval '31 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '910aedcd-180e-5f78-ac32-2652f5135330', true, now() - interval '63 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '910aedcd-180e-5f78-ac32-2652f5135330', false, now() - interval '86 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '910aedcd-180e-5f78-ac32-2652f5135330', false, now() - interval '124 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', '910aedcd-180e-5f78-ac32-2652f5135330', false, now() - interval '100 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('cfce0c7a-c908-507a-8741-6b7def2f7d62', '910aedcd-180e-5f78-ac32-2652f5135330', false, now() - interval '28 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('066b900a-bf07-594c-ba8b-aac9eb8de1b6', '29f44478-f565-59ea-88fc-d981b457c5ce', 'argument', $t$Mandatory minimums should allow a safety valve for every offense$t$, $t$Sentencing$t$, 'Federal', $t$$t$, $t$Statute$t$, $t$Federal mandatory minimum sentences$t$,
  $t$Judges should be able to sentence below a mandatory minimum when the person poses little risk and played a minor role.$t$, $t$Mandatory minimums take sentencing out of the hands of the person who knows the case best, the judge. The federal drug safety valve shows a narrow exception can work.

Extending a safety valve to every offense keeps the minimums for serious cases while letting judges avoid absurd results.

The objection is that judges will be too lenient. Appeals and written reasons already check that.$t$, array[$t$18 U.S.C. § 3553(f)$t$]::text[], false, true, true, false, 1, false, false, true, null,
  now() - interval '8 days', now() - interval '8 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('62a59995-eba0-57ae-aea8-60931164b9b8', '066b900a-bf07-594c-ba8b-aac9eb8de1b6', true, now() - interval '39 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('e9915786-ed42-5a3e-b2b1-f3776a26c4cc', '066b900a-bf07-594c-ba8b-aac9eb8de1b6', true, now() - interval '148 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', '066b900a-bf07-594c-ba8b-aac9eb8de1b6', true, now() - interval '59 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('1353c4c5-7f8b-5295-8430-330e6370d6b5', '3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', 'argument', $t$Eyewitness identification needs a cautionary jury instruction$t$, $t$Evidence$t$, 'State', $t$$t$, $t$Court rule$t$, $t$Jury instructions on eyewitness identification$t$,
  $t$Whenever an eyewitness identification is central to a case, the jury should be told about the science of memory.$t$, $t$Mistaken eyewitness identification is a leading factor in wrongful convictions later overturned by DNA. Jurors trust confident witnesses, but confidence is a weak sign of accuracy.

New Jersey adopted detailed instructions after reviewing the research. Other states should follow.

I am still working on the section about lineup procedures.$t$, array[$t$State v. Henderson, 27 A.3d 872 (N.J. 2011)$t$]::text[], false, true, false, false, 1, true, false, true, null,
  now() - interval '8 days', now() - interval '8 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('cfce0c7a-c908-507a-8741-6b7def2f7d62', '1353c4c5-7f8b-5295-8430-330e6370d6b5', true, now() - interval '190 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('704ec18e-a7d8-58b8-811b-66fa213a098b', '1353c4c5-7f8b-5295-8430-330e6370d6b5', true, now() - interval '75 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '1353c4c5-7f8b-5295-8430-330e6370d6b5', true, now() - interval '2 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '1353c4c5-7f8b-5295-8430-330e6370d6b5', true, now() - interval '103 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '1353c4c5-7f8b-5295-8430-330e6370d6b5', true, now() - interval '71 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('89a42db7-723b-514d-9df2-dd644ed37201', '1353c4c5-7f8b-5295-8430-330e6370d6b5', true, now() - interval '181 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '1353c4c5-7f8b-5295-8430-330e6370d6b5', true, now() - interval '31 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('8597882b-722a-5590-b490-595ab9c16db3', '1353c4c5-7f8b-5295-8430-330e6370d6b5', true, now() - interval '123 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7500f357-3c7c-54fe-8d6b-c26f58268698', '1353c4c5-7f8b-5295-8430-330e6370d6b5', true, now() - interval '70 hours') on conflict do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('54519626-31fa-5c13-b93e-372139df1d0d', '1353c4c5-7f8b-5295-8430-330e6370d6b5', '0cd00891-0a75-56ad-9d6c-d307c6d697ea', 1, null, null, $t$Strong thesis. Answer the most obvious objection head on.$t$, null, 'open', now() - interval '7 days', null)
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('bb41720e-d801-5f85-a725-f62fa3d457a4', 'acbe22c0-8f73-581a-9262-51f978340501', 'bill', $t$Recorded Interrogations Act$t$, $t$Criminal Procedure$t$, 'State', $t$Michigan$t$, $t$Statute$t$, $t$Custodial interrogation$t$,
  $t$Every custodial interrogation for a felony should be recorded from start to finish.$t$, $t$SECTION 1. SHORT TITLE.
This Act may be cited as the Recorded Interrogations Act.

SEC. 2. RECORDING REQUIRED.
(a) A law enforcement agency shall make a complete audio and video recording of any custodial interrogation of a person suspected of a felony.
(b) The recording shall begin before the Miranda warning and continue until the interrogation ends.

SEC. 3. REMEDY.
If a required recording is not made, the court shall instruct the jury that it may consider the failure in weighing any statement.$t$, '{}'::text[], false, false, false, true, 1, false, false, true, null,
  now() - interval '15 days', now() - interval '15 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', 'bb41720e-d801-5f85-a725-f62fa3d457a4', true, now() - interval '180 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', 'bb41720e-d801-5f85-a725-f62fa3d457a4', true, now() - interval '94 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', 'bb41720e-d801-5f85-a725-f62fa3d457a4', true, now() - interval '263 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('89a42db7-723b-514d-9df2-dd644ed37201', 'bb41720e-d801-5f85-a725-f62fa3d457a4', true, now() - interval '226 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'bb41720e-d801-5f85-a725-f62fa3d457a4', true, now() - interval '165 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', 'bb41720e-d801-5f85-a725-f62fa3d457a4', true, now() - interval '248 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('cfce0c7a-c908-507a-8741-6b7def2f7d62', 'bb41720e-d801-5f85-a725-f62fa3d457a4', true, now() - interval '322 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('98881ffb-6bf2-5ede-915d-f1b6c3d95058', '573aba1b-085d-5c10-853d-6359e0afd0d6', 'bill', $t$Automatic Voter Registration Act$t$, $t$Voting Rights$t$, 'State', $t$Ohio$t$, $t$Statute$t$, $t$Voter registration$t$,
  $t$Eligible citizens should be registered to vote automatically when they deal with the state, unless they opt out.$t$, $t$SECTION 1. SHORT TITLE.
This Act may be cited as the Automatic Voter Registration Act.

SEC. 2. AUTOMATIC REGISTRATION.
(a) When an eligible person applies for a driver's license or state ID, the agency shall send the person's information to the Secretary of State for voter registration.
(b) The person shall be told in writing that they may decline registration within 21 days.

SEC. 3. PRIVACY.
Information sent under this Act may be used only for voter registration.$t$, array[$t$52 U.S.C. § 20504$t$]::text[], false, true, false, true, 1, false, false, true, null,
  now() - interval '16 days', now() - interval '16 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '355 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('8597882b-722a-5590-b490-595ab9c16db3', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '182 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '357 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('89a42db7-723b-514d-9df2-dd644ed37201', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '274 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7c10c670-d6a0-5371-970a-7ee3d070cc4a', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '200 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('789f91d6-2e99-5031-b8e7-c27e4d692592', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '98 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '23 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '280 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '272 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '6 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('acbe22c0-8f73-581a-9262-51f978340501', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '328 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('cfce0c7a-c908-507a-8741-6b7def2f7d62', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '323 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('62a59995-eba0-57ae-aea8-60931164b9b8', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', true, now() - interval '57 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '98881ffb-6bf2-5ede-915d-f1b6c3d95058', false, now() - interval '318 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('fb3be049-b16b-59d6-b0b3-4a093b8bbe9c', 'cfce0c7a-c908-507a-8741-6b7def2f7d62', 'argument', $t$Courthouses must provide sign language interpreters for jurors$t$, $t$Disability Rights$t$, 'Federal', $t$$t$, $t$Statute$t$, $t$Americans with Disabilities Act Title II$t$,
  $t$Excluding deaf people from jury service because the court won't pay for an interpreter violates the ADA.$t$, $t$Title II of the ADA requires public entities, including courts, to make reasonable modifications so people with disabilities can take part in services and programs.

Jury service is one of the few ways citizens take part in government directly. An interpreter is a reasonable modification, and many states already provide them.

The usual objection is that a thirteenth person in the jury room breaks secrecy. Interpreters take an oath, as they already do in other confidential settings.$t$, array[$t$42 U.S.C. § 12132$t$,$t$Tennessee v. Lane, 541 U.S. 509 (2004)$t$]::text[], true, false, false, false, 1, false, false, true, null,
  now() - interval '15 days', now() - interval '15 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7500f357-3c7c-54fe-8d6b-c26f58268698', 'fb3be049-b16b-59d6-b0b3-4a093b8bbe9c', true, now() - interval '246 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', 'fb3be049-b16b-59d6-b0b3-4a093b8bbe9c', true, now() - interval '3 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('704ec18e-a7d8-58b8-811b-66fa213a098b', 'fb3be049-b16b-59d6-b0b3-4a093b8bbe9c', true, now() - interval '191 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'fb3be049-b16b-59d6-b0b3-4a093b8bbe9c', false, now() - interval '82 hours') on conflict do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('be62061b-3d29-50ec-b8f7-bfb632e595c0', 'fb3be049-b16b-59d6-b0b3-4a093b8bbe9c', '233d7db7-64a3-562f-b4db-b689b90f03a3', 1, null, null, $t$Say who this would affect most, in one sentence.$t$, null, 'open', now() - interval '14 days', null)
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('b746955c-f8f1-51e4-92c4-e3ce7190729d', '0ebfc5f4-0a42-57a5-84d0-9d73396e988b', 'argument', $t$Hairstyle discrimination is race discrimination$t$, $t$Discrimination$t$, 'Multiple', $t$$t$, $t$Statute$t$, $t$Title VII; CROWN Acts$t$,
  $t$Firing someone for wearing natural hair or protective styles associated with their race should count as race discrimination.$t$, $t$Employers who ban locs, braids or twists are not regulating something neutral. Those styles are closely tied to race, and the bans fall almost entirely on Black workers.

Several states have passed CROWN Acts that say so directly. Federal courts have been split.

I am asking for votes only on this one. I want to know whether readers find the core claim sound.$t$, '{}'::text[], false, false, false, false, 1, false, true, true, null,
  now() - interval '22 days', now() - interval '22 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('789f91d6-2e99-5031-b8e7-c27e4d692592', 'b746955c-f8f1-51e4-92c4-e3ce7190729d', true, now() - interval '136 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', 'b746955c-f8f1-51e4-92c4-e3ce7190729d', true, now() - interval '156 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('cfce0c7a-c908-507a-8741-6b7def2f7d62', 'b746955c-f8f1-51e4-92c4-e3ce7190729d', true, now() - interval '156 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7500f357-3c7c-54fe-8d6b-c26f58268698', 'b746955c-f8f1-51e4-92c4-e3ce7190729d', true, now() - interval '232 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', 'b746955c-f8f1-51e4-92c4-e3ce7190729d', false, now() - interval '73 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('01fa47d7-5ac5-5671-8694-a6b96be109a4', '4b7de0d6-2256-545f-9150-fc5216dfd7d7', 'bill', $t$Officer Accountability Act$t$, $t$Qualified Immunity & § 1983$t$, 'State', $t$Colorado$t$, $t$Statute$t$, $t$State civil rights cause of action$t$,
  $t$People whose rights are violated by police should be able to sue under state law without a qualified immunity defense.$t$, $t$SECTION 1. SHORT TITLE.
This Act may be cited as the Officer Accountability Act.

SEC. 2. CAUSE OF ACTION.
A peace officer who, under color of law, deprives a person of a right secured by the state constitution is liable to that person.

SEC. 3. NO QUALIFIED IMMUNITY.
Qualified immunity is not a defense to an action under this Act.

SEC. 4. INDEMNIFICATION.
The employing agency shall pay any judgment, except that an officer found to have acted in bad faith shall pay 5 percent or $25,000, whichever is less.$t$, array[$t$Colo. Rev. Stat. § 13-21-131$t$]::text[], false, true, false, true, 1, false, false, true, null,
  now() - interval '22 days', now() - interval '22 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '01fa47d7-5ac5-5671-8694-a6b96be109a4', true, now() - interval '18 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('28062465-040c-5e7c-a764-2dc88cd8db20', '7500f357-3c7c-54fe-8d6b-c26f58268698', 'argument', $t$Agencies should publish the data behind every major rule$t$, $t$Administrative Law$t$, 'Federal', $t$$t$, $t$Regulation$t$, $t$Rulemaking record$t$,
  $t$A federal agency should not be able to rely on data in a major rule unless the public can see that data during the comment period.$t$, $t$Notice and comment only works if the public can check what the agency relied on. Agencies sometimes cite studies whose data no one outside can see.

The Administrative Procedure Act requires agencies to respond to significant comments. That is impossible if commenters cannot test the evidence.

Private data can be protected with redaction or controlled access. Secret evidence is not a reasoned decision.$t$, array[$t$5 U.S.C. § 553$t$]::text[], false, true, false, false, 2, false, false, false, null,
  now() - interval '8 days', now() - interval '7 days')
on conflict (id) do nothing;
insert into public.post_versions (post_id, version, title, thesis, body, citations, replaced_at) values ('28062465-040c-5e7c-a764-2dc88cd8db20', 1, $t$Agencies should publish the data behind every major rule$t$, $t$A federal agency should not be able to rely on data in a major rule unless the public can see that data during the comment period.$t$, $t$Notice and comment needs the public to be able to check the agency. Agencies sometimes cite studies whose data no one outside can see.

The Administrative Procedure Act requires agencies to respond to significant comments. That is impossible if commenters cannot test the evidence.

Private data can be protected with redaction or controlled access. Secret evidence is not a reasoned decision.$t$, array[$t$5 U.S.C. § 553$t$]::text[], now() - interval '7 days') on conflict do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('1019fd10-f1b7-556f-9e70-4f47de4a55ac', '28062465-040c-5e7c-a764-2dc88cd8db20', '62a59995-eba0-57ae-aea8-60931164b9b8', 1, $t$Notice and comment needs the public to be able to check the agency.$t$, 0, $t$Tighter and more precise this way.$t$, $t$Notice and comment only works if the public can check what the agency relied on.$t$, 'accepted', now() - interval '8 days', now() - interval '7 days')
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('a15d2b2f-0e26-5ad5-b081-89a82378a3f1', '28062465-040c-5e7c-a764-2dc88cd8db20', '89a42db7-723b-514d-9df2-dd644ed37201', 1, null, null, $t$Clear argument. One more example would help.$t$, null, 'dismissed', now() - interval '8 days', now() - interval '7 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '28062465-040c-5e7c-a764-2dc88cd8db20', true, now() - interval '53 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('704ec18e-a7d8-58b8-811b-66fa213a098b', '28062465-040c-5e7c-a764-2dc88cd8db20', true, now() - interval '154 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('e9915786-ed42-5a3e-b2b1-f3776a26c4cc', '28062465-040c-5e7c-a764-2dc88cd8db20', true, now() - interval '76 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '28062465-040c-5e7c-a764-2dc88cd8db20', true, now() - interval '103 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '28062465-040c-5e7c-a764-2dc88cd8db20', false, now() - interval '147 hours') on conflict do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('efc2ee9e-be6e-54a4-8af8-6f4f6e116c08', '28062465-040c-5e7c-a764-2dc88cd8db20', '29f44478-f565-59ea-88fc-d981b457c5ce', 1, null, null, $t$Say who this would affect most, in one sentence.$t$, null, 'open', now() - interval '7 days', null)
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('62fea11c-9bc1-5fa1-8b98-4b7367686776', '7d827593-2df8-5162-aefd-72a30586a808', 'argument', $t$States should be allowed to set stricter data breach rules than Congress$t$, $t$Preemption$t$, 'Federal', $t$$t$, $t$Statute$t$, $t$Federal data privacy proposals$t$,
  $t$Any federal privacy law should set a floor, not a ceiling, so states can protect their residents further.$t$, $t$Congress keeps debating a national privacy law, and industry wants it to preempt state laws like California's. That would replace stronger protections with weaker ones.

Floor preemption has worked before. Federal environmental and consumer laws often let states go further.

The objection is that a patchwork is costly. Companies already comply with the strictest state law in practice, so the cost is overstated.$t$, '{}'::text[], true, false, false, false, 1, false, false, true, null,
  now() - interval '12 days', now() - interval '12 days')
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('ed171a56-5e6b-5799-b2ee-f28cadca07cf', '99473d51-1e49-54fd-b852-bf9e594f6eeb', 'bill', $t$Right to Repair Farm Equipment Ordinance$t$, $t$Local Ordinances$t$, 'Local', $t$Ames, Iowa$t$, $t$Ordinance$t$, $t$Repair access$t$,
  $t$Dealers selling farm equipment in the city must make repair manuals and diagnostic tools available on fair terms.$t$, $t$SECTION 1. SHORT TITLE.
This Ordinance may be cited as the Right to Repair Farm Equipment Ordinance.

SEC. 2. REQUIREMENT.
A dealer that sells farm equipment within the city shall offer owners and independent repair shops the manuals, parts and diagnostic software it gives its own technicians, on fair and reasonable terms.

SEC. 3. ENFORCEMENT.
The city attorney may seek a civil penalty of up to $500 for each violation.$t$, '{}'::text[], false, false, true, true, 1, false, false, true, null,
  now() - interval '4 days', now() - interval '4 days')
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('205e78b6-349b-574a-a513-d269144125a5', '7c10c670-d6a0-5371-970a-7ee3d070cc4a', 'bill', $t$Licensing Fairness for Returning Citizens Act$t$, $t$Licensing & Occupational Rules$t$, 'State', $t$Pennsylvania$t$, $t$Statute$t$, $t$Occupational licensing$t$,
  $t$A licensing board should not deny a license because of a criminal record unless the offense directly relates to the job.$t$, $t$SECTION 1. SHORT TITLE.
This Act may be cited as the Licensing Fairness for Returning Citizens Act.

SEC. 2. DIRECT RELATIONSHIP.
A board shall not deny a license based on a conviction unless the conviction directly relates to the duties of the occupation.

SEC. 3. PRELIMINARY DECISION.
A person may ask a board at any time whether their record would disqualify them, and the board shall answer in writing within 30 days.$t$, '{}'::text[], false, false, false, true, 2, false, false, true, null,
  now() - interval '13 days', now() - interval '12 days')
on conflict (id) do nothing;
insert into public.post_versions (post_id, version, title, thesis, body, citations, replaced_at) values ('205e78b6-349b-574a-a513-d269144125a5', 1, $t$Licensing Fairness for Returning Citizens Act$t$, $t$A licensing board should not deny a license because of a criminal record unless the offense directly relates to the job.$t$, $t$SECTION 1. SHORT TITLE.
This Act may be cited as the Licensing Fairness for Returning Citizens Act.

SEC. 2. DIRECT RELATIONSHIP.
A board shall not deny a license based on a conviction unless it relates to the job.

SEC. 3. PRELIMINARY DECISION.
A person may ask a board at any time whether their record would disqualify them, and the board shall answer in writing within 30 days.$t$, '{}'::text[], now() - interval '12 days') on conflict do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('2e02dfca-9828-526b-a5a8-77e9bc732d14', '205e78b6-349b-574a-a513-d269144125a5', '62a59995-eba0-57ae-aea8-60931164b9b8', 1, $t$A board shall not deny a license based on a conviction unless it relates to the job.$t$, 0, $t$Tighter and more precise this way.$t$, $t$A board shall not deny a license based on a conviction unless the conviction directly relates to the duties of the occupation.$t$, 'accepted', now() - interval '13 days', now() - interval '12 days')
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('44a294a8-f1d3-51a5-b301-385093990e52', '205e78b6-349b-574a-a513-d269144125a5', '89a42db7-723b-514d-9df2-dd644ed37201', 1, null, null, $t$Clear argument. One more example would help.$t$, null, 'dismissed', now() - interval '13 days', now() - interval '12 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('789f91d6-2e99-5031-b8e7-c27e4d692592', '205e78b6-349b-574a-a513-d269144125a5', true, now() - interval '58 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '205e78b6-349b-574a-a513-d269144125a5', true, now() - interval '218 hours') on conflict do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('5db14d23-e131-551c-a6b9-c6fe901bbf86', '205e78b6-349b-574a-a513-d269144125a5', '07995813-2bde-5f2c-b299-9881a331e090', 1, null, null, $t$Well organized. The last paragraph could be shorter.$t$, null, 'open', now() - interval '12 days', null)
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('085d0314-f179-5e39-b8ae-3483459f32ae', '07995813-2bde-5f2c-b299-9881a331e090', 'argument', $t$Courts should read ambiguous criminal statutes in the defendant's favor$t$, $t$Statutory Interpretation$t$, 'Federal', $t$$t$, $t$Court precedent or doctrine$t$, $t$Rule of lenity$t$,
  $t$When a criminal statute is truly ambiguous after ordinary interpretation, courts should apply the rule of lenity rather than defer to prosecutors.$t$, $t$The rule of lenity says ties go to the defendant. It protects fair notice and keeps the power to define crimes with the legislature.

Courts have weakened lenity by applying it only when a statute is 'grievously' ambiguous. That standard almost never triggers.

A plain rule that ordinary ambiguity is enough would give people fair warning of what is a crime.$t$, array[$t$Wooden v. United States, 595 U.S. 360 (2022)$t$]::text[], false, true, false, false, 1, false, false, true, null,
  now() - interval '22 days', now() - interval '22 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '085d0314-f179-5e39-b8ae-3483459f32ae', true, now() - interval '123 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('acbe22c0-8f73-581a-9262-51f978340501', '085d0314-f179-5e39-b8ae-3483459f32ae', true, now() - interval '110 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('789f91d6-2e99-5031-b8e7-c27e4d692592', '085d0314-f179-5e39-b8ae-3483459f32ae', true, now() - interval '399 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', '085d0314-f179-5e39-b8ae-3483459f32ae', true, now() - interval '441 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('62a59995-eba0-57ae-aea8-60931164b9b8', '085d0314-f179-5e39-b8ae-3483459f32ae', false, now() - interval '16 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '085d0314-f179-5e39-b8ae-3483459f32ae', false, now() - interval '11 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('1d2abb68-82e8-50bd-bd32-7e53649a8646', '789f91d6-2e99-5031-b8e7-c27e4d692592', 'bill', $t$Right to Counsel in Eviction Act$t$, $t$Housing & Landlord-Tenant$t$, 'Local', $t$Cleveland, Ohio$t$, $t$Ordinance$t$, $t$Eviction proceedings$t$,
  $t$Low-income tenants facing eviction should have a free lawyer.$t$, $t$SECTION 1. SHORT TITLE.
This Ordinance may be cited as the Right to Counsel in Eviction Act.

SEC. 2. RIGHT TO COUNSEL.
A tenant whose household income is at or below 200 percent of the federal poverty guidelines shall have the right to free legal representation in an eviction case.

SEC. 3. NOTICE.
A landlord shall attach notice of this right to every eviction complaint.$t$, '{}'::text[], false, false, false, true, 1, false, false, true, null,
  now() - interval '19 days', now() - interval '19 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('4b7de0d6-2256-545f-9150-fc5216dfd7d7', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '222 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '13 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '199 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('62a59995-eba0-57ae-aea8-60931164b9b8', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '168 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '242 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('acbe22c0-8f73-581a-9262-51f978340501', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '354 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('89a42db7-723b-514d-9df2-dd644ed37201', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '244 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('cfce0c7a-c908-507a-8741-6b7def2f7d62', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '219 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '44 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '72 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '73 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '316 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0ebfc5f4-0a42-57a5-84d0-9d73396e988b', '1d2abb68-82e8-50bd-bd32-7e53649a8646', true, now() - interval '44 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('704ec18e-a7d8-58b8-811b-66fa213a098b', '1d2abb68-82e8-50bd-bd32-7e53649a8646', false, now() - interval '332 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('91f9149e-9568-5e74-b75a-01dffc90d264', 'e9915786-ed42-5a3e-b2b1-f3776a26c4cc', 'argument', $t$Minimum lot sizes are the quiet cause of high housing costs$t$, $t$Property & Land Use$t$, 'Local', $t$$t$, $t$Ordinance$t$, $t$Zoning minimum lot sizes$t$,
  $t$Cities should cut minimum lot sizes, because they ban the small, cheaper homes that first-time buyers can afford.$t$, $t$Large minimum lot sizes force every new house to sit on expensive land. That rules out starter homes in much of the country.

Houston shrank its minimum lot size in 1998 and saw thousands of townhomes built on lots that once held one house.

The objection is neighborhood character. Smaller lots still allow single-family homes, just more affordable ones.$t$, '{}'::text[], true, false, false, false, 1, false, false, true, null,
  now() - interval '25 days', now() - interval '25 days')
on conflict (id) do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('d0ed1b62-71dc-5fa7-835f-41a6a891511a', '91f9149e-9568-5e74-b75a-01dffc90d264', '4b7de0d6-2256-545f-9150-fc5216dfd7d7', 1, null, null, $t$Say who this would affect most, in one sentence.$t$, null, 'open', now() - interval '24 days', null)
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('980f312e-0c6c-5e7d-b398-04f1e1be2132', '233d7db7-64a3-562f-b4db-b689b90f03a3', 'bill', $t$Fair Arbitration Disclosure Act$t$, $t$Contracts & Arbitration$t$, 'Federal', $t$$t$, $t$Statute$t$, $t$Federal Arbitration Act$t$,
  $t$Consumers should be told, in plain words, that a contract takes away their right to go to court before they sign it.$t$, $t$SECTION 1. SHORT TITLE.
This Act may be cited as the Fair Arbitration Disclosure Act.

SEC. 2. DISCLOSURE.
A consumer contract with a predispute arbitration clause shall state on its first page, in at least 12-point type: 'By signing, you give up your right to sue in court.'

SEC. 3. EFFECT.
An arbitration clause that does not meet section 2 is unenforceable against the consumer.$t$, array[$t$9 U.S.C. § 2$t$]::text[], false, true, false, true, 1, false, false, true, null,
  now() - interval '8 days', now() - interval '8 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', '980f312e-0c6c-5e7d-b398-04f1e1be2132', true, now() - interval '7 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('62a59995-eba0-57ae-aea8-60931164b9b8', '980f312e-0c6c-5e7d-b398-04f1e1be2132', true, now() - interval '18 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', '980f312e-0c6c-5e7d-b398-04f1e1be2132', false, now() - interval '113 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('72f613d1-f073-566d-93d1-c8ba6a85419b', '62a59995-eba0-57ae-aea8-60931164b9b8', 'argument', $t$Non-compete agreements should be banned for hourly workers$t$, $t$Employment$t$, 'State', $t$$t$, $t$Statute$t$, $t$Non-compete agreements$t$,
  $t$No hourly worker should be bound by a non-compete agreement.$t$, $t$Non-competes were meant to protect trade secrets held by senior employees. Today they show up in contracts for sandwich makers and security guards.

For hourly workers, there is rarely a trade secret to protect. The agreement just stops them from taking a better job.

Several states already ban non-competes for low-wage workers. All should.$t$, '{}'::text[], false, false, false, false, 1, false, false, true, null,
  now() - interval '5 days', now() - interval '5 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('cfce0c7a-c908-507a-8741-6b7def2f7d62', '72f613d1-f073-566d-93d1-c8ba6a85419b', true, now() - interval '96 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '72f613d1-f073-566d-93d1-c8ba6a85419b', true, now() - interval '101 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('8597882b-722a-5590-b490-595ab9c16db3', '72f613d1-f073-566d-93d1-c8ba6a85419b', true, now() - interval '107 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', '72f613d1-f073-566d-93d1-c8ba6a85419b', true, now() - interval '106 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', '72f613d1-f073-566d-93d1-c8ba6a85419b', true, now() - interval '109 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '72f613d1-f073-566d-93d1-c8ba6a85419b', false, now() - interval '83 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7500f357-3c7c-54fe-8d6b-c26f58268698', '72f613d1-f073-566d-93d1-c8ba6a85419b', false, now() - interval '105 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('e9915786-ed42-5a3e-b2b1-f3776a26c4cc', '72f613d1-f073-566d-93d1-c8ba6a85419b', false, now() - interval '116 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', '72f613d1-f073-566d-93d1-c8ba6a85419b', false, now() - interval '12 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', '72f613d1-f073-566d-93d1-c8ba6a85419b', false, now() - interval '27 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('907a0d7c-2a1c-50e4-8021-b5f4f0f4b1f5', '8597882b-722a-5590-b490-595ab9c16db3', 'argument', $t$Courts should allow remote testimony in small claims by default$t$, $t$Civil Procedure$t$, 'State', $t$$t$, $t$Court rule$t$, $t$Small claims procedure$t$,
  $t$Small claims courts should let any party appear by video unless the judge finds a good reason to require them in person.$t$, $t$Taking a day off work to argue over a few hundred dollars makes many claims not worth bringing. Courts proved during the pandemic that video hearings work.

Defaulting to remote appearance would make small claims court usable for people with jobs, children or disabilities.

I'm still adding research on default judgment rates.$t$, '{}'::text[], false, false, false, false, 1, true, false, true, null,
  now() - interval '23 days', now() - interval '23 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('cfce0c7a-c908-507a-8741-6b7def2f7d62', '907a0d7c-2a1c-50e4-8021-b5f4f0f4b1f5', true, now() - interval '504 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7500f357-3c7c-54fe-8d6b-c26f58268698', '907a0d7c-2a1c-50e4-8021-b5f4f0f4b1f5', false, now() - interval '269 hours') on conflict do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('ba78020a-0de6-5508-a4f7-b2cdbcf97ff3', '907a0d7c-2a1c-50e4-8021-b5f4f0f4b1f5', 'acbe22c0-8f73-581a-9262-51f978340501', 1, null, null, $t$Well organized. The last paragraph could be shorter.$t$, null, 'open', now() - interval '22 days', null)
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('4258d94e-3121-5f40-9c59-0cb6674d345d', '0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'argument', $t$Immigration courts should be moved out of the Justice Department$t$, $t$Immigration$t$, 'Federal', $t$$t$, $t$Statute$t$, $t$Immigration courts$t$,
  $t$Immigration judges should work in an independent court, not for the agency that prosecutes immigration cases.$t$, $t$Immigration judges are employees of the Department of Justice. The Attorney General can overrule their decisions and set their case quotas.

A judge who answers to the prosecutor's boss is not independent. Congress created independent courts for tax and veterans' claims and can do the same here.

The objection is cost. Moving existing judges to a new court costs little compared to the appeals caused by rushed decisions.$t$, array[$t$8 C.F.R. § 1003.1$t$]::text[], false, true, false, false, 1, false, false, true, null,
  now() - interval '14 days', now() - interval '14 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('29f44478-f565-59ea-88fc-d981b457c5ce', '4258d94e-3121-5f40-9c59-0cb6674d345d', true, now() - interval '263 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7d827593-2df8-5162-aefd-72a30586a808', '4258d94e-3121-5f40-9c59-0cb6674d345d', true, now() - interval '84 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('789f91d6-2e99-5031-b8e7-c27e4d692592', '4258d94e-3121-5f40-9c59-0cb6674d345d', false, now() - interval '187 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('68888f01-9a0e-5ec4-95ea-b152a0d4cbf8', '89a42db7-723b-514d-9df2-dd644ed37201', 'bill', $t$Child Support Fairness for Incarcerated Parents Act$t$, $t$Family Law$t$, 'State', $t$California$t$, $t$Statute$t$, $t$Child support modification$t$,
  $t$Child support orders should pause automatically while a parent is incarcerated and cannot earn wages.$t$, $t$SECTION 1. SHORT TITLE.
This Act may be cited as the Child Support Fairness for Incarcerated Parents Act.

SEC. 2. SUSPENSION.
A child support order shall be suspended while the obligor is incarcerated for more than 90 consecutive days, unless the obligor has the means to pay.

SEC. 3. RESUMPTION.
The order resumes on the first day of the month after release.$t$, '{}'::text[], true, false, false, true, 1, false, false, true, null,
  now() - interval '4 days', now() - interval '4 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7c10c670-d6a0-5371-970a-7ee3d070cc4a', '68888f01-9a0e-5ec4-95ea-b152a0d4cbf8', true, now() - interval '61 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('acbe22c0-8f73-581a-9262-51f978340501', '68888f01-9a0e-5ec4-95ea-b152a0d4cbf8', false, now() - interval '33 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('66e178e0-5521-57ae-b874-cfdefc6e1367', '704ec18e-a7d8-58b8-811b-66fa213a098b', 'bill', $t$Working Family Tax Credit Act$t$, $t$Tax$t$, 'State', $t$Michigan$t$, $t$Statute$t$, $t$State earned income tax credit$t$,
  $t$The state earned income tax credit should equal 30 percent of the federal credit.$t$, $t$SECTION 1. SHORT TITLE.
This Act may be cited as the Working Family Tax Credit Act.

SEC. 2. CREDIT.
A resident taxpayer who claims the federal earned income tax credit may claim a state credit equal to 30 percent of the federal credit.

SEC. 3. REFUNDABLE.
Any credit that exceeds the taxpayer's liability shall be refunded.$t$, array[$t$26 U.S.C. § 32$t$]::text[], false, true, false, true, 1, false, true, true, null,
  now() - interval '21 days', now() - interval '21 days')
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('d06dab76-0c4e-550e-9dc9-b184f0550171', '29f44478-f565-59ea-88fc-d981b457c5ce', 'bill', $t$Face Data Protection Act$t$, $t$Privacy & Technology$t$, 'State', $t$Washington$t$, $t$Statute$t$, $t$Biometric privacy$t$,
  $t$Companies should not collect anyone's face scan without written consent.$t$, $t$SECTION 1. SHORT TITLE.
This Act may be cited as the Face Data Protection Act.

SEC. 2. CONSENT.
A private entity shall not collect a person's face geometry without first getting the person's written consent.

SEC. 3. RIGHT OF ACTION.
A person harmed by a violation may recover $1,000 for each negligent violation and $5,000 for each intentional one.$t$, array[$t$740 ILCS 14/15$t$]::text[], false, true, false, true, 1, false, false, true, null,
  now() - interval '16 days', now() - interval '16 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('acbe22c0-8f73-581a-9262-51f978340501', 'd06dab76-0c4e-550e-9dc9-b184f0550171', true, now() - interval '91 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('c24014dd-6dba-5b27-9066-0e4b5982b1db', '3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', 'argument', $t$State constitutions can protect privacy more than the Fourth Amendment$t$, $t$State Constitutional$t$, 'State', $t$Montana$t$, $t$Constitutional provision$t$, $t$Mont. Const. art. II, § 10$t$,
  $t$State courts should interpret their own constitutions' privacy clauses independently instead of copying federal Fourth Amendment law.$t$, $t$Ten states have explicit privacy clauses in their constitutions. Montana's says the right of privacy 'shall not be infringed without the showing of a compelling state interest.'

That text is stronger than the Fourth Amendment. Courts that simply follow federal precedent ignore what their own voters chose.

This post exists to test the moderator Review queue. It has three test flags.$t$, array[$t$Mont. Const. art. II, § 10$t$]::text[], true, false, false, false, 1, false, false, true, null,
  now() - interval '4 days', now() - interval '4 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('8597882b-722a-5590-b490-595ab9c16db3', 'c24014dd-6dba-5b27-9066-0e4b5982b1db', true, now() - interval '68 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('6f4ca2ce-a1b6-5a84-af95-cc4a5dc271d4', 'acbe22c0-8f73-581a-9262-51f978340501', 'argument', $t$Tribal courts should be able to prosecute all crimes on their land$t$, $t$Other$t$, 'Tribal', $t$$t$, $t$Statute$t$, $t$Tribal criminal jurisdiction$t$,
  $t$Congress should restore tribal criminal jurisdiction over non-Indians who commit crimes on tribal land.$t$, $t$Since Oliphant v. Suquamish Tribe, tribes cannot prosecute non-Indians for most crimes. That leaves a gap where federal prosecutors often decline cases.

Congress restored jurisdiction for domestic violence and some related crimes in 2013 and 2022. Those programs worked without the problems critics predicted.

Extending them to all crimes would close the gap.$t$, array[$t$Oliphant v. Suquamish Indian Tribe, 435 U.S. 191 (1978)$t$,$t$25 U.S.C. § 1304$t$]::text[], false, true, false, false, 1, false, false, true, '79010982-d110-5386-9522-84ebbd67de37',
  now() - interval '26 days', now() - interval '26 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '6f4ca2ce-a1b6-5a84-af95-cc4a5dc271d4', true, now() - interval '142 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', '6f4ca2ce-a1b6-5a84-af95-cc4a5dc271d4', true, now() - interval '241 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', '6f4ca2ce-a1b6-5a84-af95-cc4a5dc271d4', true, now() - interval '428 hours') on conflict do nothing;
insert into public.markups (id, post_id, reviewer_id, post_version, anchor_text, anchor_index, note, suggestion, status, created_at, decided_at)
values ('0b8e1b41-39b5-521f-acf5-2d872a9cd865', '6f4ca2ce-a1b6-5a84-af95-cc4a5dc271d4', '7d827593-2df8-5162-aefd-72a30586a808', 1, null, null, $t$Say who this would affect most, in one sentence.$t$, null, 'open', now() - interval '25 days', null)
on conflict (id) do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('f0c12170-5093-5b4b-a2b0-9736727ff558', '573aba1b-085d-5c10-853d-6359e0afd0d6', 'argument', $t$Against: geofence warrants should be narrowed, not banned$t$, $t$4th Amendment$t$, 'Federal', $t$$t$, $t$Court precedent or doctrine$t$, $t$Geofence warrants$t$,
  $t$Geofence warrants can satisfy the Fourth Amendment when they are narrow in time and place and unmask people in steps.$t$, $t$The argument for treating every geofence warrant as a general warrant goes too far. A warrant limited to a small area, a short window, and a step-by-step process for revealing identities is particular.

In a three-step process, police first get anonymous data, then narrow it, and only then ask the court to unmask a few devices. Each step is reviewed.

The better rule is strict limits and judicial approval at each step, not a ban.$t$, array[$t$Carpenter v. United States, 585 U.S. 296 (2018)$t$]::text[], false, true, false, false, 1, false, false, true, 'fa437ca7-42dc-5040-8167-aea05b6aa798',
  now() - interval '14 days', now() - interval '14 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('0cd00891-0a75-56ad-9d6c-d307c6d697ea', 'f0c12170-5093-5b4b-a2b0-9736727ff558', true, now() - interval '23 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('89a42db7-723b-514d-9df2-dd644ed37201', 'f0c12170-5093-5b4b-a2b0-9736727ff558', true, now() - interval '32 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', 'f0c12170-5093-5b4b-a2b0-9736727ff558', true, now() - interval '264 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('789f91d6-2e99-5031-b8e7-c27e4d692592', 'f0c12170-5093-5b4b-a2b0-9736727ff558', false, now() - interval '288 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('233d7db7-64a3-562f-b4db-b689b90f03a3', 'f0c12170-5093-5b4b-a2b0-9736727ff558', false, now() - interval '89 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('99473d51-1e49-54fd-b852-bf9e594f6eeb', 'f0c12170-5093-5b4b-a2b0-9736727ff558', false, now() - interval '297 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7500f357-3c7c-54fe-8d6b-c26f58268698', 'f0c12170-5093-5b4b-a2b0-9736727ff558', false, now() - interval '322 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('07995813-2bde-5f2c-b299-9881a331e090', 'f0c12170-5093-5b4b-a2b0-9736727ff558', false, now() - interval '77 hours') on conflict do nothing;
insert into public.posts (id, author_id, kind, title, category, jurisdiction_level, jurisdiction_place, law_type, law_name,
  thesis, body, citations, ai_assisted, author_attests, anonymous, single_subject, version, in_progress, votes_only, show_changes, challenges, created_at, updated_at)
values ('1a2bccd4-0639-5c92-b462-2cc3131604ce', 'cfce0c7a-c908-507a-8741-6b7def2f7d62', 'argument', $t$Against: red flag hearings within 14 days are still too slow$t$, $t$2nd Amendment$t$, 'State', $t$$t$, $t$Statute$t$, $t$Extreme risk protection order statutes$t$,
  $t$A person whose guns are taken without notice should get a hearing within 72 hours, not 14 days.$t$, $t$Fourteen days is two weeks without a constitutional right, based only on the other side's story. Emergency restraining orders in other areas often require a hearing within days.

Courts can schedule a short hearing within 72 hours. If the danger is real, the petitioner can prove it quickly.

The shorter timeline protects both public safety and the person's rights.$t$, '{}'::text[], false, false, false, false, 1, false, false, true, null,
  now() - interval '21 days', now() - interval '21 days')
on conflict (id) do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('7500f357-3c7c-54fe-8d6b-c26f58268698', '1a2bccd4-0639-5c92-b462-2cc3131604ce', true, now() - interval '195 hours') on conflict do nothing;
insert into public.votes (user_id, post_id, sound, created_at) values ('573aba1b-085d-5c10-853d-6359e0afd0d6', '1a2bccd4-0639-5c92-b462-2cc3131604ce', true, now() - interval '404 hours') on conflict do nothing;
insert into public.flags (id, user_id, post_id, reason, note) values ('98ac09e6-4833-5378-a467-f90b5d48a601', '3b6bf19c-7cde-57da-b8c0-b9b1a7c5fe93', 'd06dab76-0c4e-550e-9dc9-b184f0550171', 'Spam', $t$Test flag 1 of 3 for the Review queue.$t$) on conflict (id) do nothing;
insert into public.flags (id, user_id, post_id, reason, note) values ('80cb9cf7-1770-5757-8e53-368683f6987a', 'cfce0c7a-c908-507a-8741-6b7def2f7d62', 'd06dab76-0c4e-550e-9dc9-b184f0550171', 'Harassment', $t$Test flag 2 of 3 for the Review queue.$t$) on conflict (id) do nothing;
insert into public.flags (id, user_id, post_id, reason, note) values ('ff931a03-88ce-5176-a753-8c0c80854b1e', '7500f357-3c7c-54fe-8d6b-c26f58268698', 'd06dab76-0c4e-550e-9dc9-b184f0550171', 'Personal information', $t$Test flag 3 of 3 for the Review queue.$t$) on conflict (id) do nothing;
insert into public.flags (id, user_id, post_id, reason, note) values ('197d8478-51b9-582a-8fca-b5c578827745', '7c10c670-d6a0-5371-970a-7ee3d070cc4a', '01fa47d7-5ac5-5671-8694-a6b96be109a4', 'Impersonation', $t$Test flag: one flag only, so this post stays up.$t$) on conflict (id) do nothing;
insert into public.court_uses (id, post_id, reporter_id, court, decided, result, docket_url, public_record, created_at)
values ('12b134f3-6139-56b8-89d1-07c85f4a4acc', 'bb41720e-d801-5f85-a725-f62fa3d457a4', 'e9915786-ed42-5a3e-b2b1-f3776a26c4cc', $t$Michigan Court of Appeals (test example)$t$, $t$2026-10-14$t$, 'won', $t$https://www.courtlistener.com/?q=loki-test-example$t$, true, now() - interval '3 days')
on conflict (id) do nothing;
insert into public.polls (id, question, options, created_at, closes_at)
values ('c70687d2-83de-553c-8422-c524d6cb26c5', $t$Test poll: what should LOKI build next?$t$, array[$t$Favorites$t$,$t$A My interests page$t$,$t$A web page for each argument$t$]::text[], now(), now() + interval '14 days')
on conflict (id) do nothing;
commit;
