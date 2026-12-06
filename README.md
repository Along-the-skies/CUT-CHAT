# NEXUS

NEXUS is a private messaging app for a five-person circle, built with Next.js App Router, TypeScript, Tailwind CSS, and Supabase. The repository starts empty; this project includes the app, its initial database migration, and deployment notes.

## Features included

- Responsive dark-first sign-in and registration pages, password reset flow, email verification callback, and session-aware protected app route.
- Invite code and email allowlist enforced in a database trigger, with a transaction lock and a hard maximum of five profiles.
- Member directory, private one-to-one conversations, and one shared group conversation.
- Persistent messages with live database updates, typing broadcasts, reactions, replies, editing, deletion, saved messages, pins, conversation mute, global message search, unread badges, read receipts, and in-app notifications.
- Private Supabase Storage bucket, membership-based access policies, 25 MB file limit, and short-lived signed download links.
- Editable member profiles, member list, conversation information panel, and light/dark switch.
- RLS policies, database indexes, private media storage rules, and a full Supabase migration.

## Local setup

1. Install Node.js 20.9 or newer and npm.
2. Create a Supabase project. In its SQL editor, run `supabase/migrations/202612060001_initial_schema.sql`.
3. Copy `.env.example` to `.env.local` and fill in the project URL and publishable/anon key from Supabase project settings. Keep any service-role key server-only; the app does not need it at runtime.
4. In Supabase Authentication settings, enable email/password sign-in and configure the site URL plus redirect URL `http://localhost:3000/auth/callback`.
5. Create an invitation for each approved member. Generate a long random code and store only its SHA-256 digest:

   ```sql
   insert into public.invitations(email, code_hash, expires_at)
   values (
     lower('member@example.com'),
     encode(extensions.digest('paste-a-long-random-code-here', 'sha256'), 'hex'),
     now() + interval '14 days'
   );
   ```

   Send that code and the matching email to the invited person privately. Each invitation is one-use and tied to its email. The fifth approved profile fills the instance; further signups fail in the database.
6. Run `npm install`, `npm run dev`, then open `http://localhost:3000`.

The first verified member is made administrator of the seeded group. Later invited members join the same group as members. Keep invitation management in the Supabase SQL editor or a trusted admin environment; no public invitation endpoint is exposed.

## Vercel deployment

1. Push this repository to GitHub and import it into Vercel as a Next.js project.
2. Add `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` to Vercel's production and preview environments. Do not add a service-role key unless a separate server-only admin function is deliberately introduced.
3. Set the Supabase Authentication site URL to the production domain and add `https://YOUR_DOMAIN/auth/callback` as an allowed redirect.
4. Deploy and verify login, verification, reset, invitation rejection, membership access, and file access against the live Supabase project.

## Security and limitations

- This app is private by membership rules, but it does **not** implement end-to-end encryption. Supabase project administrators can access stored data.
- Public registration is unusable without a valid email-bound one-use code. The database limits successful profiles to five, including concurrent signup attempts.
- The service-role key is not used by browser code. Do not expose it via a `NEXT_PUBLIC_` variable.
- Realtime typing status uses Supabase broadcast. Presence tracks joined chat channels, but online/offline and last-seen indicators are not surfaced.
- Browser notifications, invitation admin UI, avatar upload, markdown, voice messages, scheduled/disappearing messages, and export are not implemented yet. The schema reserves some of these tables/settings.
- Image/video rendering is not included in the first pass; supported files download through member-authorized signed URLs.
- A live Supabase project and credentials were not provided, so backend policies and email configuration still need deployment-time verification.

## Commands

- `npm run dev` — local server
- `npm run build` — production build
- `npm run lint` — lint the project
- `npm run typecheck` — TypeScript check

## Repository layout

- `src/app` — pages, auth callback, and route protection
- `src/components` — sign-in and live messaging UI
- `src/lib/supabase` — browser and server Supabase clients
- `supabase/migrations` — schema, indexes, limits, RLS, storage, and realtime setup

