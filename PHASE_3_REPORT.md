# Phase 3 completion report

**Status: built, and tested against a local database and API. Not yet verified on a hosted Supabase project, with Supabase's Realtime server, or on a phone.**

## How it was tested

| Part | What ran |
|---|---|
| Database | Real PostgreSQL 18 with migrations 001 to 017. Supabase's own `auth`, `storage` and `realtime` schemas were small stand-ins |
| Data API | Real PostgREST 16.8, with two signed-in accounts. Tokens were made for the test instead of by Supabase Auth |
| Realtime | The triggers and the access rule in the database. In the app, an in-memory server. **The connection to Supabase Realtime itself has not run** |
| App | Flutter 3.50.1: widget tests, Android debug build, web build |

## 1. Features completed

- Search by username (whole or part), display name, and whole mobile number if its owner allows it. Waits for typing to stop, loads in pages.
- Send, accept, reject and cancel friend requests.
- Contacts with three tabs: My contacts (with search), Incoming, Sent.
- Profile of another person with only the actions that fit: add, cancel, accept, reject, remove, block, unblock.
- Block and unblock, with a list under Settings > Privacy.
- "My contacts" in the privacy settings now means friends. New switch: Find me by mobile number, off by default.
- Lists, open profiles and search results follow changes without a refresh.

## 2. Files

New in `lib/features`: `blocked_users`, `friend_requests`, `user_search`, and in `contacts` the data, provider and presence files. Changed: contacts screens and widgets, `presence_provider`, privacy, help, settings model and repository, router, error messages, `app.dart`. Removed: the sample contacts and the sample block list.

## 3. Migrations

`011` friend_requests, `012` friendships, `013` blocked_users, `014` privacy rules, `015` functions, `016` search, `017` Realtime. `001` to `010` are unchanged.

## 4. Row level security

| Table | Policy | Direct writes |
|---|---|---|
| `friend_requests` | Read as sender or receiver | None |
| `friendships` | Read as one of the two | None |
| `blocked_users` | Read as the blocker | None |
| `realtime.messages` | Listen to your own `connections:` channel | None |

Changes go through functions that take the caller from the session. Details: [SECURITY.md](SECURITY.md).

## 5. Tests

| Suite | Result |
|---|---|
| `flutter test`, no server needed | 91 of 91 |
| Database checks (pgTAP) | 167 of 167: 68 from Phase 2, 99 new |
| Two accounts through the real API (`live_connections_test`) | 8 of 8, including simultaneous requests. The Realtime test was skipped |
| `live_backend_test` from Phase 2 | Skipped: needs Supabase Auth and Storage |
| `flutter analyze`, `dart format` | Clean |
| Android debug build | Built, not started on a phone |

A bug these found, now fixed: search loaded every page at once instead of while scrolling.

## 6. Still to configure

1. Run migrations 011 to 017: `supabase db push`.
2. **Realtime > Settings > Allow public access**: off.
3. Everything still open from Phase 2: project, keys, SMS provider.
4. Then run both live tests on the development project ([AUTHENTICATION_SETUP.md](AUTHENTICATION_SETUP.md#run-the-live-test)). This is the first real check of Realtime.

## 7. Known limitations

No bugs are known. The limitations are in the [README](README.md#contacts-and-friend-requests). Chats, stories and calls are still sample data, so there is no Message button on a friend's profile yet.

Phase 4 has not been started.
