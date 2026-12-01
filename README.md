# LOKI

Lawyering, Opinions, Knowledge, Insight. An iPhone app for community-refined legal arguments and single-subject bills.

Alpha Build 1 (private, single tester). The spec lives outside this repo.

## Milestone 1: shell, sign-in, profiles, account deletion

### One-time setup

1. **Supabase project.** At supabase.com, create a project in a US region (free tier).
2. **Database.** Dashboard, SQL Editor, New query. Paste all of `supabase/migrations/0001_profiles.sql`, then Run.
   - If it says the `pg_cron` extension is unavailable: Database, Extensions, turn on `pg_cron`, then run the file again.
3. **Sign-in links.** Authentication, URL Configuration, Redirect URLs, Add URL: `loki-legal://auth-callback`, Save.
   This lets the emailed link open LOKI. (Email codes would need custom SMTP; new free projects can't edit email templates without it.)
4. **Connect the app.** Project Settings, API. Copy the **Project URL** and the **publishable** key (older projects call it `anon`) into `LOKI/App/Config.swift`.
   Never copy the `secret` or `service_role` key anywhere in this repo.
5. **Xcode.** Open `LOKI.xcodeproj`. Select the LOKI target, Signing & Capabilities, and pick your Personal Team.
   If Xcode says the bundle identifier is taken, change it to something unique (for example add `.v1`).
6. **iPhone.** Plug it in, choose it as the run destination, press Run. The first time:
   - iPhone: Settings, Privacy & Security, Developer Mode, on (the phone restarts).
   - iPhone: Settings, General, VPN & Device Management, trust your developer certificate.

Free Apple accounts sign apps for 7 days. When LOKI stops opening, press Run in Xcode again.

### Milestone 1 test

- [ ] Sign in by tapping the emailed link on the iPhone
- [ ] Set a pen name, role, bio and interests
- [ ] Edit the profile and see it saved after closing and reopening the app
- [ ] Turn AI screening off and on
- [ ] Sign out, sign back in
- [ ] Schedule deletion in 30 days, see the date, keep the account
- [ ] Delete now (use a second email address if you want to keep your main account)

## Milestone 2: library, writing, voting

### Setup

Supabase dashboard, SQL Editor, New query. Paste all of `supabase/migrations/0002_posts_votes.sql`, then Run (confirm the destructive-operations warning).

### Milestone 2 test

- [ ] Write an argument, labeled AI-assisted or Written without AI, and publish it
- [ ] Write a bill; publishing is blocked until "single subject" is checked
- [ ] Leave Write mid-draft, come back, and find the draft saved
- [ ] Find your post in the Library; search, filter by category and type, and sort
- [ ] Open a post, tap badges for their definitions
- [ ] Revise your post; its version goes up
- [ ] Post anonymously; it shows "Anonymous (you)" to you
- [ ] See your posts and draft in My work
- [ ] Delete a post
- [ ] Voting on someone else's post (needs a second account; your own posts can't be voted on)

## Milestone 3: edits, discussion, flags, blocking, review

### Setup

SQL Editor, New query: paste all of `supabase/migrations/0003_community.sql`, Run.
The first account ever created becomes the moderator (the Review tab appears for it).

### Milestone 3 test

- [ ] From a second account: propose an edit, reply in its talk thread, post a counterargument and a comment
- [ ] From your account: see "Edits waiting for you" in My work; view the changes; accept it; version goes up and history shows it
- [ ] Mark a counterargument as your pick
- [ ] Flag something from the second account; see it in Review; keep it up or hide it with a note
- [ ] Block the second account from yours; their writing disappears; unblock in Profile
- [ ] On an anonymous post, your replies show as "The author"

## Milestone 4, part 1: home, views, work in progress

### Setup

SQL Editor, New query: paste all of `supabase/migrations/0004_views_progress.sql`, Run.

### Test

- [ ] Home button (top left, and the LOKI masthead) returns to the Library from anywhere
- [ ] Navigation pills are snug around the words
- [ ] Post with "Still working on it" on; it shows a Work in progress badge; turn it off from the post page
- [ ] Open your post from a second account; your post shows 1 view (only to you)

## Milestone 4, part 2: Theodore, Zelda, the conduct check

### Setup

1. Database: run all of `supabase/setup_all.sql` in the SQL Editor (it contains every migration, in order, and is safe to re-run).
2. Supabase, Edge Functions, Secrets: add `COURTLISTENER_TOKEN` with your CourtListener API token.
3. Supabase, Edge Functions, Deploy a new function, Via Editor: name `zelda`, paste `supabase/functions/zelda/index.ts`, Deploy (keep Verify JWT on).
4. iPhone: Settings, Apple Intelligence & Siri, on.

### Test

- [ ] Write: choose AI-assisted; Theodore drafts into the fields; Undo works; the AI choice locks to AI-assisted
- [ ] Theodore answers questions in the chat (Stress-test, Strongest counterargument)
- [ ] Citations: Zelda marks a real case Found with a link, a fake one Not found, a statute Not read as a case citation
- [ ] Post page: Explain it simply shows an AI-written summary
- [ ] Conduct check: an insulting comment gets a "Before this goes up" note; Edit it / Post anyway both work; turning it off in Profile skips it

## Milestone 4, part 3: engagement, notifications, Apple Watch

### Setup

1. Database: run all of `supabase/setup_all.sql` again (safe to re-run).
2. Deploy `supabase/functions/push/index.ts` as an Edge Function named `push`.
3. Apple Developer, Keys: create an APNs key; add Supabase secrets `APNS_KEY` (the .p8 text), `APNS_KEY_ID`, `APNS_TEAM_ID`, `APNS_TOPIC` (`com.plumbermalumber.loki`).
4. Xcode: set the paid Team on both targets (LOKI and LOKIWatch).

### Test

- [ ] Tiers: badge tips explain Verified (10), Bronze (25), Silver (50), Gold (100), Platinum (250)
- [ ] Unpublish a post; it leaves the Library for others; republish brings back votes and comments
- [ ] Post author ticks "Mark as seen"; the commenter sees "Seen by the author" and gets a notification
- [ ] Second account comments or proposes an edit; the author gets a push and an Inbox entry
- [ ] Message the author; the request appears in Messages; accept; chat; report ends it and reaches Review
- [ ] Tap an author's name for their profile page
- [ ] Contact: send a problem report; it appears in Review, Feedback
- [ ] Share a post; the link opens LOKI on another iPhone with LOKI installed
- [ ] Argument of the day card in the Library, and the 9am reminder
- [ ] Used in court: report with a public https link; badge appears
- [ ] Apple Watch: New idea, dictate; it appears in My work, Ideas; Start a draft

## Connectors, Private mode, Theodore on Apple Watch

### Setup

1. Database: run all of `supabase/setup_all.sql` again.
2. Deploy `supabase/functions/mcp/index.ts` as an Edge Function named `mcp`, with **Verify JWT turned off** (the connector link is the key).
3. In LOKI: Profile, Connect an AI app, Create a connector link; follow the steps shown for Claude, ChatGPT or Gemini.

### Test

- [ ] In Claude: "Search LOKI for geofence", "Read that post", "Save a draft bill to LOKI that bans geofence warrants"
- [ ] The draft appears in My work, Ideas, from Claude, labeled AI-assisted; Review and edit opens it in Write, locked to AI-assisted
- [ ] Revoke the link; Claude can no longer reach LOKI
- [ ] Private mode on: Write shows the reminder; Zelda is off
- [ ] Watch: Ask Theodore; answer appears; Save to Ideas

## Layout

- `LOKI/` app source (Xcode picks up new files in this folder automatically)
  - `App/` configuration, backend connection, app state
  - `Design/` colors, fonts, shared components
  - `Models/`, `Views/`
  - `Resources/Fonts/` open-license fonts (SIL OFL, licenses included)
- `supabase/migrations/` database schema and security rules, run in order

## Rules

- No secrets in this repo. Server keys live in Supabase's secret storage.
- No analytics, ad or tracking SDKs.
- Every AI-touched item is labeled.
