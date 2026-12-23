# Phase 4 completion report

**Status: built, and tested against a local database and in-memory stand-ins. Not yet verified with two real accounts on the hosted project, with Supabase's Realtime and Storage servers, or on a phone.**

## 1. Features completed

- One-to-one chats between friends. Text with sending, sent, delivered, read and failed states, retry, and catching up after an outage.
- Reply, edit (15 minutes), delete for me, delete for everyone (24 hours), forward, copy, select several, emoji reactions.
- Photos, videos, documents and voice messages in a private bucket.
- Typing, online and last seen, following the privacy settings.
- Chat list with preview, unread count, pin, archive, mute and clear. Search in one chat and in all.

## 2. Files

New in `lib/features`: `messages`, `media_sharing`, `voice_notes`, `message_reactions`, `notifications`, and the data part of `chats`. The sample chats were removed.

## 3. Migrations

`018` tables, `019` storage, `020` functions, `021` Realtime, `022` push tokens. `001` to `017` are unchanged.

## 4. Storage

Bucket `chat-media`: private, 25 MB per file, links valid for 15 minutes. See [STORAGE_SETUP.md](STORAGE_SETUP.md).

## 5. Row level security

It is on for all eight new tables, without policies or grants for the app. Only functions that check membership can reach them. The bucket and the `inbox:` and `typing:` channels have their own policies.

## 6. Tests

| Part | Result |
|---|---|
| Database, PostgreSQL 18, with stand-ins for Supabase's `auth`, `storage` and `realtime` | 270 checks pass, 103 of them new |
| Eight sessions opening one chat at once | One conversation |
| 200 messages from eight sessions, and one message sent four times at once | 201 messages, no number used twice |
| Conversation with about 59,000 messages | Reading a page and searching for a word took under 15 ms each |
| `flutter analyze` | No issues |
| `flutter test` | 107 pass. 22 live tests skipped: they need a server |
| Android debug build, web build | Build |
| Browser at phone size, with sample people | Opened a chat, sent a text, opened the message menu |

**Not tested:** real recording, playback, video, file upload and download; the connection to Supabase Realtime and Storage; iOS; a real phone.

## 7. Manual configuration

1. Run migrations `018` to `022` **before** publishing the app. The new app reads settings columns that `018` adds.
2. Keep **Realtime > Settings > Allow public access** off.
3. Schedule the cleaning of abandoned files.
4. Firebase, for notifications: [NOTIFICATIONS_SETUP.md](NOTIFICATIONS_SETUP.md).

## 8. Known limitations

No notifications are sent yet, and there is no end-to-end encryption. The full list is in [README.md](README.md#chats).
