# Phase 2 completion report

**Status: built and tested against a local backend. Not yet verified on a real Supabase project, with real SMS, or on a phone.** Those three need your accounts and devices.

## How it was tested

The build machine could not reach Supabase or Flutter's servers, so the backend was run locally:

| Part | What ran |
|---|---|
| Database | Real PostgreSQL 16 with these migrations |
| Auth | Real Supabase Auth 2.200.0, built from source. Codes were captured instead of sent by SMS |
| Storage | Real Supabase Storage 1.112.36 |
| Data API and Realtime | **Stand-ins** written for the test. Real PostgreSQL still applied the grants and policies |
| App | Compiled for the web, run in Chrome |

## 1. Backend architecture

Screen, provider, repository, Supabase. The router follows the real session and profile state. The database makes every access decision. Without keys the app stops at a setup page: there is no demo login.

## 2. Tables

`profiles`, `user_settings`, `user_presence`, `user_devices`, `username_history`, `account_deletion_requests`. Details: [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md).

## 3. Migrations

`001` to `009` as specified, plus `010` for private presence channels. All ran in order on an empty database.

## 4. Authentication tested

New account with a random code, wrong code, unknown number, provider failure, resend timer, restart, page refresh, expired access token renewed, session ended by the server, logout, login again. Expired codes and rate limits were tested as error handling, not by waiting for real ones.

## 5. Profile management tested

Setup, reserved, taken and free usernames, edit name, username and bio, username history, refusal of invalid data by the database. 20 rounds of 8 people claiming one username at once: one winner each time.

## 6. Storage tested

Upload, replace, remove, old file deleted, fake image refused, wrong type and size refused, another person's folder refused.

## 7. RLS tested

68 database checks with two accounts and a signed-out visitor, plus live tests through the API. Four rules were weakened on purpose to prove the checks notice. They did.

## 8. Screens connected

Login, create account, code, profile setup, username, my profile, edit profile, account, privacy, notifications (main switch), theme, delete account, logout, connection banner. Every Phase 1 screen still works.

## 9. Analysis

`dart format` clean. `dart analyze`: no issues.

## 10. Tests

| Suite | Result |
|---|---|
| Unit, account, flow, every-route and live tests | 82 of 82 |
| Database security (pgTAP) | 68 of 68 |
| Screen-level checks in the built app | 34 of 34 |

Bugs these found, now fixed: logout crashed, going offline was reported late, some server errors lost their reason, and a wrong code needed an extra tap before retrying.

## 11. Still to configure

1. Supabase project and migrations: [SUPABASE_SETUP.md](SUPABASE_SETUP.md)
2. SMS provider, with DLT registration for India: [AUTHENTICATION_SETUP.md](AUTHENTICATION_SETUP.md)
3. Keys in `.env.development` and `.env.production`
4. Android signing key and Apple team
5. On your machine: `flutter pub get`, `flutter analyze`, `flutter test`, then the live test

## 12. Known limitations

- **Never run:** the `flutter` command, Android and iOS builds, a real phone, hosted Supabase, real SMS, `supabase db push`, `config.toml` with the CLI.
- Chats, contacts, stories, calls, blocking and other people's online dots are sample data.
- "My contacts" in privacy hides the detail from everyone until friends exist.
- Deletion requests are stored, but nothing processes them yet.
- Devices are not registered yet, and there is no "log out other devices".
- If a phone loses power, last seen can be up to 5 minutes old.
- Login reveals whether a number has an account. [SECURITY.md](SECURITY.md) explains why, and lists the other trade-offs.

Phase 3 is described in [PHASE_3_REPORT.md](PHASE_3_REPORT.md).
