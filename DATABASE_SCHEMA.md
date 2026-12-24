# Database schema

Twenty-five SQL files in `supabase/migrations` build everything, in order.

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
| `018_create_conversations` | Conversations, messages, receipts, deletions, reactions, files |
| `019_create_chat_media_storage` | Private `chat-media` bucket and its policies |
| `020_create_message_functions` | Everything the app does with messages |
| `021_create_message_realtime` | Inbox and typing channels |
| `022_create_push_tokens` | Device addresses for notifications |
| `023_create_calls` | Calls, their functions and channels |
| `024_send_push_notifications` | Sends notifications, and answers from them |
| `025_create_stories` | Stories, who watched and liked them, answers, the private `stories` bucket |
| `026_create_message_receipt_functions` | When a message arrived and was read, "delivered" from a notification |
| `027_delete_conversation` | Deleting a chat for one person |
| `028_create_group_calls` | Up to four people in a call |

Never edit a file that has already run on a project. Add `026_...sql` instead.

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

**user_settings**: `theme` (light, dark, system), `notification_enabled`, `last_seen_visibility` and `profile_photo_visibility` (everyone, contacts, nobody), `read_receipts_enabled`, `phone_discoverable` (off by default), `keep_archived`, `notification_preview`.

**user_presence**: `is_online`, `last_seen_at`. `is_online` is only the last report. A crashed phone cannot update it, so the app never shows it as live.

**user_devices**: `device_name`, `platform`. Ready for push notifications. The app does not write to it yet.

**username_history**: `old_username`, `new_username`, `changed_at`. Written only by a trigger.

**account_deletion_requests**: `status` (pending, processing, completed, cancelled), dates. One open request per person.

**friend_requests**: `sender_id`, `receiver_id`, `status` (pending, accepted, rejected, cancelled), dates. One pending request per pair, in either direction. Finished requests stay.

**friendships**: `user_one_id`, `user_two_id`, `created_at`. The smaller id is always first, so a pair exists once.

**blocked_users**: `blocker_id`, `blocked_user_id`, `created_at`. Each pair once per direction.

The app has no direct access to the chat tables below, not even for reading.

**conversations**: `type` (direct), `user_one_id` and `user_two_id` (smaller id first, one conversation per pair), `last_message_id`, `last_message_at`, `last_message_seq`, `version` (grows with every change), dates.

**conversation_members**: one row per person. `last_read_seq`, `last_delivered_seq`, `shared_read_seq` (what the other person may know), `cleared_seq`, `deleted_seq`, `is_pinned`, `is_archived`, `is_muted`, dates.

**messages**: `id` (made by the app), `sender_id`, `message_type`, `content` (up to 4000 characters), `reply_to_message_id`, `forwarded_from_message_id`, `is_forwarded`, `seq` (place in the conversation), `version`, `edited_at`, `deleted_for_everyone_at`, dates.

**message_receipts**: `delivered_at`, and `read_at` only if the reader shares read receipts. **message_deletions**: who deleted what, `for_me` or `for_everyone`. **message_reactions**: one emoji per person and message. **message_media**: path, type, size, name, dimensions, length, waveform. **push_tokens**: `token`, `platform`.

**stories**: words or a photo, a background, when it ends (24 hours). **story_views**: who watched, and when they liked it. A message that answers a story has `is_story_reply` and `story_id`.

**calls**: `caller_id`, `callee_id`, `call_type`, `status` (ringing, active, ended, missed, declined, busy), when it was created, answered and ended.

**call_members**: everyone who was asked to join a call: `position` in the order of joining, `invited_by`, `status` (ringing, active, ended, missed, declined), when they were asked, joined and left, their last sign of life, and whether they cleared it from their history. One live call per person.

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
| `open_conversation(target)` | The conversation with a friend, made on first use |
| `get_conversations()`, `get_conversation(conversation)` | Chat list, or one entry of it |
| `get_messages(conversation, before_seq, page_size)` | One page, newest first |
| `get_message_changes(conversation, since_version, page_size)` | What a device missed |
| `search_messages(query, conversation, before_time, page_size)` | In one conversation or in all |
| `send_message(...)`, `forward_message(...)` | Friends only. Up to 120 messages a minute |
| `edit_message(message_id, content)` | Own messages, for 15 minutes |
| `delete_message_for_everyone(message_id)` | Own messages, for 24 hours |
| `delete_messages_for_me(message_ids)`, `clear_conversation(conversation)` | For the caller only |
| `set_reaction(message_id, emoji)` | Null removes it |
| `mark_read(conversation, up_to_seq)`, `mark_delivered()` | One call for many messages |
| `set_conversation_flags(...)`, `archive_all_conversations(archived)` | Pin, archive, mute |
| `start_call(call_id, target, kind)` | Friends only. One call at a time, 30 in 10 minutes |
| `accept_call(call_id)`, `end_call(call_id)` | Answer on one device; hang up, decline or give up |
| `invite_to_call(call_id, target)` | Adds a friend to a running call. Four people at most, nobody who is blocked by or blocks someone in it |
| `keep_call_alive(call_id)` | Every 20 seconds. Without it, a person leaves the call after a minute |
| `get_call(call_id)`, `get_ringing_call()`, `get_calls(before_time, page_size)` | One call, what rings now, the history |
| `clear_calls()` | For the caller only |
| `register_push_token(token, platform)`, `remove_push_token(token)` | This device |
| `get_stories()`, `get_story(story_id)` | Current stories of me and my friends, or one of them |
| `post_story(...)`, `delete_story(story_id)` | My stories |
| `view_story(story_id)`, `like_story(story_id, liked)`, `reply_to_story(...)` | Stories of friends |
| `get_message_receipt(message_id)` | For the sender: when it arrived and was read |
| `delete_conversation(conversation)` | For the caller only. The next message lists it again |
| `reply_from_notification(reply_key, message_id, content)` | Answers with the key of a notification. Works without a session |
| `delivered_from_notification(reply_key)` | Says that the message of that notification arrived. Works without a session |
| `block_user(target)`, `unblock_user(target)` | Blocking also ends the friendship and cancels the open request |

## Triggers

- A new Auth user gets a profile, settings and presence row.
- `updated_at` is set on every change.
- Reserved usernames are refused, and a username cannot be removed.
- Username changes are written to the history.
- Changes to requests, friendships and blocks send an empty message to the people concerned. For a block, only to the blocker.

For servers only: `list_abandoned_chat_media()`, `list_old_story_media()` `is_push_secret(secret)` and `get_push_messages(message_id)`.

## Usernames under pressure

The availability check is a hint for the person typing. The unique index on `lower(username)` decides. In 20 rounds of 8 people claiming one name at the same moment, exactly one won each time.

To reserve more names, add a migration that inserts lower-case names into `private.reserved_usernames`.
