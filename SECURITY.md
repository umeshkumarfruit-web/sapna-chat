# Security

The app is treated as untrusted. Anyone can take the publishable key out of it and call the API, so every rule lives in the database.

## Who can do what

| Data | Owner | Other signed-in people | Signed out |
|---|---|---|---|
| Own profile row | Read. Change name, bio, picture | Name, username, bio and allowed picture, through `get_public_profiles` | Nothing |
| Username | Change through `change_username` | See above | Nothing |
| Settings | Read, change | Nothing | Nothing |
| Presence | Read. Update through `touch_presence` | Last seen, if set to Everyone | Nothing |
| Devices | Read, add, rename, remove | Nothing | Nothing |
| Username history | Read | Nothing | Nothing |
| Deletion requests | Read, create, cancel | Nothing | Nothing |
| Friend requests | Read those sent or received. Change through functions | Nothing | Nothing |
| Friendships | Read own. Remove through `remove_friend` | Nothing | Nothing |
| Blocks | The blocker reads own, changes through functions | Nothing, not even the blocked person | Nothing |
| Conversations, messages, reactions | Through functions, only as one of the two people | Nothing | Nothing |
| Chat files | Open while a visible message uses them. Upload into own folder | Nothing | Nothing |
| Avatar files | List, add, replace, delete | Open by address | Open by address |

Two layers protect each table: grants limit the columns, row level security limits the rows.

## Phone numbers

They exist only in `auth.users`, which the API does not expose. No table, function or channel returns one, and the app shows a number only to its owner.

Search can find a person by number only if they turned on **Find me by mobile number**, and only with the whole number. The answer contains their profile, not the number. Someone who tries many numbers can still learn which of them belong to people who opted in.

## SECURITY DEFINER functions

They run with the owner's rights, so they are kept small: each takes the caller from `auth.uid()`, uses an empty `search_path`, and can be run only by signed-in people. The two exceptions are `reply_from_notification` and `delivered_from_notification`, which need the key of a notification instead. Supabase's advisor lists them as warnings. That is expected.

## Live presence

Each person has one private Realtime channel, `presence:<user id>`. Only they can announce on it. Only people allowed to see their last seen can listen. "My contacts" means friends. A block closes it for both people.

## Friend requests and blocks

- The app has no insert, update or delete right on the three tables. The functions take the caller from the session, never from a parameter.
- Only the receiver can accept or reject, only the sender can cancel. Any other attempt gets the same answer as a request that does not exist.
- Each function locks the pair of people first. Unique indexes are the second safeguard.
- A blocked person does not find the blocker, cannot open their profile, and gets "not available" when they send a request: the same answer as for an account that does not exist. They may still guess it, because a friendship disappears.
- `connections:<user id>` carries empty messages. Only its owner can listen, and the app cannot send on it.

## Chats

- The chat tables have no grants and no policies for the app. Functions check on every call that the caller is one of the two people. Someone else gets the same answer as for a conversation that does not exist.
- Only friends without a block can write, react, edit, forward into a chat, upload or signal typing. The history stays readable. Deleting for everyone still works after a block.
- Deleting for everyone really removes the text, the reactions and the link to the file. The time limits use the server's clock.
- Read receipts work both ways: someone who hides theirs sees none. Their reads show as delivered, and the reading time is not stored.
- Files are private. The server builds the path itself and takes type and size from storage, not from the app. A file opens through a link that works for 15 minutes, and a sent file cannot be replaced.
- Realtime messages contain only the id of a conversation.
- **There is no end-to-end encryption.** Whoever runs the Supabase project can read messages.

## Stories

- Only friends without a block see a story, for 24 hours. The tables have no grants and no policies for the app, like the chat tables.
- The owner sees who watched and who liked it. Viewers do not see each other. Watching a story always shows, also with read receipts off.
- The owner can still open an ended story from an answer in a chat, until they delete it. Everyone else sees "This story has ended".
- Photos are private and open through a link that works for 15 minutes.

## Notifications

- A phone answers from its lock screen without a session. Each notification carries a random key that allows one thing: writing in that conversation as the person it was sent to. It ends after 7 days, or when that phone signs out. The database keeps only its hash.
- The key and the preview pass through Google's servers. Turning **Show message preview** off keeps the words out.
- The phone decides what a locked screen allows. Many ask for the PIN before a reply, some do not. Android can also hide the notifications there.
- `send-push` accepts only calls with a password that the database made up and keeps in its vault. The Firebase service account stays in the function's secrets.

## Calls

- Only friends without a block can call. A block or an unfriend takes the person who did it out of a running call; with two people, that ends it.
- Anyone in a call can add a friend of theirs. The others may not know that person. Nobody can be added who has a block with someone in the call.
- The `calls` and `call_members` tables have no grants and no policies for the app, like the chat tables.
- `call:<call id>` can be joined only by people who are in the call or are being rung for it. It carries connection details, never sound or picture.
- WebRTC encrypts sound and picture between the devices. The keys are checked with details that travel through Supabase, so this is not a claim of independently reviewed end-to-end encryption.
- People in a call can see each other's internet address, because they connect directly.
- `call-servers` gives relay passwords only to the people of a call that is ringing or running. With Cloudflare they expire after four hours. With a provider that has one fixed password, a person who was in a call could keep using it, which costs traffic but opens no calls: change it at the provider if that happens. The relay sees internet addresses and the amount of data, not sound or picture.

## Keys

- The publishable key is meant to be in the app.
- The secret or `service_role` key skips every rule above. Keep it on servers only.
- `.env*` files are ignored by Git, except `.env.example`.
- If a secret key leaks, replace it in **Settings > API Keys** at once. Deleting the commit is not enough.

## Errors

The app shows its own short messages. Server text, SQL and stack traces are never shown.

## Known trade-offs

- **Login shows whether a number has an account.** Otherwise a mistyped number would create an empty account and cost an SMS. Rate limits slow down guessing.
- **Session storage:** the session is kept in the app's private storage on phones and in local storage on the web, as the Supabase package does by default. It is not in the Keychain or Keystore.
- **A released username is free at once.** Consider a waiting time before launch, so nobody can take over a name that was just dropped.
- **Deletion is only a request.** A server job must process it: delete the files, then the Auth user, then mark the request completed.

## Before launch

- [ ] A daily job deletes the files from `list_abandoned_chat_media()` and `list_old_story_media()`
- [ ] Two separate projects, production without test numbers
- [ ] Rate limits, country limits and a spending alert for SMS
- [ ] "Allow public access" off in Realtime settings
- [ ] Security Advisor checked
- [ ] Live test passed on the development project
- [ ] Deletion requests are processed
