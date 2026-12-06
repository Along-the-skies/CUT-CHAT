# Verification report

## Completed locally

- `npm run typecheck` — passed after adding read tracking.
- `npm run lint` — passed with no warnings.
- `npm run build` — passed; Next.js generated `/`, `/app`, `/login`, `/register`, `/forgot-password`, `/reset-password`, and `/auth/callback`.
- Static code review — checked that read markers are membership-scoped, message updates preserve sender/conversation identity, unread counts use per-user read rows, and message notifications are created only for other unmuted members.
- Profile edits use the authenticated user's own profile row and retain database username and length constraints.
- Supabase reachability — read-only requests to the configured project returned HTTP 200 for the `profiles` table and `unread_counts` RPC, confirming those migration objects are present.

## Requires a Supabase project

Email delivery, shared-code acceptance/rejection, the five-account limit, RLS behavior with signed-in accounts, realtime delivery, storage permissions, and session recovery still need an end-to-end check with test accounts. Follow `README.md` to configure the code and test these flows before deploying.

