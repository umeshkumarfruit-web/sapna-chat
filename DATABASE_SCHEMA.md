# Database schema

Seventeen SQL files in `supabase/migrations` build everything, in order.

| File | Creates |
|---|---|
| `001_create_profiles` | `profiles`, reserved usernames, the `private` schema |
| `002_create_user_settings` | `user_settings` |
| `003_create_user_presence` | `user_presence` |
| `004_create_user_devices` | `user_devices` |
| `005_create_username_history` | `username_history` |
| `006_create_account_deletion_requests` | `account_deletion_requests` |
| `007_create_functions_and_triggers` | Triggers and the functions the app calls |
| `008_enable_rls_and_policies` | Row level security, grants, policies |
| `009_create_storage_policies` | `avatars` bucket and its policies |
| `010_create_realtime_presence_policies` | Private presence channels |
| `011_create_friend_requests` | `friend_requests` |
| `012_create_friendships` | `friendships` |
| `013_create_blocked_users` | `blocked_users` |
| `014_add_privacy_rules_for_friends` | `phone_discoverable`; "My contacts" now means friends |
| `015_create_connection_functions` | Requests, friends, blocks |
| `016_create_user_search` | Search and its indexes |
| `017_create_connection_realtime` | "Something changed" messages |

Never edit a file that has already run on a project. Add `018_...sql` instead.

## Tables

Every table belongs to `profiles`, and `profiles.id` is the Supabase Auth user id. Deleting the Auth user deletes everything except completed deletion requests, which lose their link to the person.

**profiles**: public identity. No phone number: that stays in `auth.users`.

| Column | Rule |
|---|---|
| `id` | Same as `auth.users.id` |
| `display_name` | 2 to 40 characters, null until setup is done |
| `username` | 3 to 30 letters, numbers, underscores. Unique without regard to case |
| `avatar_path` | Must point into the owner's own folder |
| `bio` | Up to 120 characters |
| `created_at`, `updated_at` | Set by the database |

**user_settings**: `theme` (light, dark, system), `notification_enabled`, `last_seen_visibility` and `profile_photo_visibility` (everyone, contacts, nobody), `read_receipts_enabled`, `phone_discoverable` (off by default).

**user_presence**: `is_online`, `last_seen_at`. `is_online` is only the last report. A crashed phone cannot update it, so the app never shows it as live.

**user_devices**: `device_name`, `platform`. Ready for push notifications. The app does not write to it yet.

**username_history**: `old_username`, `new_username`, `changed_at`. Written only by a trigger.

**account_deletion_requests**: `status` (pending, processing, completed, cancelled), dates. One open request per person.

**friend_requests**: `sender_id`, `receiver_id`, `status` (pending, accepted, rejected, cancelled), dates. One pending request per pair, in either direction. Finished requests stay.

**friendships**: `user_one_id`, `user_two_id`, `created_at`. The smaller id is always first, so a pair exists once.

**blocked_users**: `blocker_id`, `blocked_user_id`, `created_at`. Each pair once per direction.

## Functions the app calls

| Function | Does |
|---|---|
| `check_username_availability(candidate)` | Answers available, taken, reserved or invalid |
| `complete_profile(name, username, bio, avatar)` | Finishes setup, all or nothing |
| `change_username(new_username)` | The only way to change a username |
| `get_public_profiles(user_ids)` | The only way to read other people, up to 100 at a time |
| `touch_presence(online)` | Records online state and last seen, using the server's clock |
| `get_last_seen(user_ids)` | Last seen of people who allow it |
| `cancel_account_deletion()` | Cancels a pending request |
| `search_users(p_query, p_phone, p_limit, p_after_rank, p_after_username)` | Finds people, best matches first, in pages of up to 50 |
| `get_connections()` | Friends and open requests, both directions |
| `get_user_profile(target)` | One person and how the caller is connected to them |
| `get_blocked_users()` | People the caller blocked |
| `send_friend_request(target)` | Returns the id of the new request |
| `accept_friend_request(request_id)`, `reject_friend_request(request_id)` | Receiver only |
| `cancel_friend_request(request_id)` | Sender only |
| `remove_friend(target)` | Ends a friendship |
| `block_user(target)`, `unblock_user(target)` | Blocking also ends the friendship and cancels the open request |

## Triggers

- A new Auth user gets a profile, settings and presence row.
- `updated_at` is set on every change.
- Reserved usernames are refused, and a username cannot be removed.
- Username changes are written to the history.
- Changes to requests, friendships and blocks send an empty message to the people concerned. For a block, only to the blocker.

## Usernames under pressure

The availability check is a hint for the person typing. The unique index on `lower(username)` decides. In 20 rounds of 8 people claiming one name at the same moment, exactly one won each time.

To reserve more names, add a migration that inserts lower-case names into `private.reserved_usernames`.
