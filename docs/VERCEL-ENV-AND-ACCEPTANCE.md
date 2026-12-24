# Riwaq — Supabase, Vercel environment and acceptance checklist

## 1. Supabase project gate

Create or select a **dedicated** Supabase project named for Riwaq. Do not use MORAJEI or any unrelated project.

Before running SQL, verify the project reference in the Supabase dashboard URL and project name. Open **SQL Editor**, paste `supabase/schema.sql`, run it, then inspect Table Editor and Database > Policies. This script has not been applied by this repository commit.

The schema enables RLS on all seven application tables and creates a private `riwaq-media` Storage bucket. It grants no anonymous table access. The browser must never receive a service-role or secret key.

Important application contract:
- Every new post must generate one UUID `request_key` and reuse that same key for every retry of that logical submission. The unique index `(author_id, request_key)` prevents duplicate rows.
- The client must reject a blank post unless at least one media row is attached; the database intentionally allows the post row to be created before its media row is uploaded.
- Private media must be served through short-lived signed URLs. Never make the bucket public.
- Private profile and follower-only post visibility are enforced by RLS. Test with real accounts, not an admin/service-role client.
- Notification rows are read/update-only for the recipient from the client. Creation belongs to trusted server-side logic or database triggers in a later implementation phase.

## 2. Environment variables

Get the project URL and publishable key from the dedicated Supabase project's **Connect** panel (or Project Settings > API Keys).

In Vercel:
1. Open the Vercel project **riwaq-social-app**.
2. Open **Settings → Environment Variables**.
3. Add `NEXT_PUBLIC_SUPABASE_URL` with the Supabase project URL.
4. Add `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` with the project's publishable key (the newer `sb_publishable_...` key; legacy anon key is supported only if the project still uses it).
5. Select Production, Preview and Development environments as required. Use the same dedicated Riwaq project for all environments initially; create a separate staging Supabase project before using Preview for external testers.
6. Save, then redeploy the latest deployment so the build receives the variables.

For local development, copy `.env.example` to `.env.local` and fill the same two values. Keep `.env.local` untracked.

Security rules:
- `NEXT_PUBLIC_*` values are shipped to the browser. Only the Supabase project URL and publishable key belong there.
- Never set `SUPABASE_SERVICE_ROLE_KEY`, `sb_secret_...`, database passwords, JWT signing secrets, or provider secrets as public variables.
- If a future server-only operation genuinely needs a secret, store it in Vercel without the `NEXT_PUBLIC_` prefix and access it only from server code. Do not add it until that server feature exists.
- Never paste credentials into chat, GitHub files, screenshots, or client-side code.

## 3. Two-account acceptance test

Create two normal email/password users in Supabase Auth: **Account A** and **Account B**. Complete email confirmation if enabled. Use two separate browser profiles or devices so their sessions do not overlap.

### Identity and session
- Sign up and sign in as A; verify the profile row uses A's Auth UUID.
- Sign out; verify protected screens return to the signed-out state.
- Sign in again, leave the app open until the access token refreshes, then load the feed and create a post. Verify the session remains valid.
- Repeat for B. A must never be able to write a profile, post, comment, like, or follow row with B's UUID.

### RLS isolation
- A creates a public post. B can read it.
- A creates a private post. B cannot read it until A accepts B's follow request (if A's profile is private); verify direct table queries and media access, not only whether the UI hides the post.
- B attempts to update or delete A's post, comment, media row, or like. Every attempt must affect zero rows or return an RLS error.
- B attempts to insert a like/comment/follow using A's user ID. The request must be rejected.
- A's notifications are not readable or writable by B.

### Idempotency and weak network
- Submit one post using request key K. Simulate a timeout after the server commits, then retry using the same K. Exactly one post must exist for A and K.
- Retry with a new key only when the user intentionally creates a new post.
- Start an image upload, interrupt connectivity, and verify the draft text and selected media remain available for retry. Confirm upload progress and failure state are visible.
- Reconnect; verify the offline banner disappears and retry completes without duplicating the post or media.

### Pagination, cache and media
- Seed enough posts to cross at least three pages. Verify cursor pagination has no duplicates or gaps when new posts arrive.
- Load the feed once, disconnect, and verify only previously cached/read data is shown with a clear stale/offline indicator. Do not present cached data as newly fetched.
- Upload JPEG, PNG and WebP images within the 10 MiB limit. Reject unsupported MIME types and oversized files. Verify the bucket remains private and signed URLs expire.

## 4. Current implementation status

The SQL schema and this operational checklist are committed to the repository. Authentication UI, refresh-session wiring, image compression/progress/retry, local draft persistence, offline cache, pagination, telemetry and the two-account tests are **not implemented or verified yet**. Do not describe Riwaq as production-ready until those phases are implemented and these acceptance checks pass.
