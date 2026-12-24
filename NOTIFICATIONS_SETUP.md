# Push notifications

A new message shows a notification with sound on the home and lock screen, also when the app is closed. **Reply** answers from the notification without opening the app. Firebase Cloud Messaging is free, and needs no paid Firebase plan.

This works on **Android**. The iPhone needs a paid Apple developer account and more work, and the web version sends nothing yet. A call rings in the same way, with **Decline** and **Answer**, and opens above the lock screen.

The code is finished. These steps connect your own Firebase project, once.

## 1. Create the Firebase project

1. Open [console.firebase.google.com](https://console.firebase.google.com) and choose **Create a project**. Google Analytics is not needed.
2. Choose **Add app > Android**. The package name is `com.sapnachat.app`. Add a second Android app, `com.vibechat.app`, for Vibe Chat.
3. Download `google-services.json`, after adding both apps, and put it in `android/app/`. Skip the other steps on that page.

Without this file the app still builds and runs, only without notifications.

## 2. Get the server key

In Firebase, open **Project settings > Service accounts > Generate new private key**. A JSON file is downloaded.

**This file is a secret.** Never put it in this folder, in Git or in a chat. Delete it after step 4.

## 3. Update the database

Run `supabase/migrations/024_send_push_notifications.sql`, `025_create_stories.sql`, `026_create_message_receipt_functions.sql`, `027_delete_conversation.sql`, `028_create_group_calls.sql` and `029_send_call_notifications.sql`, with `supabase db push` or in the **SQL Editor**. `018` to `023` must have run before.

## 4. Publish the function

In the Supabase dashboard:

1. **Edge Functions > Deploy a new function > Via Editor**. Name it `send-push`, paste `supabase/functions/send-push/index.ts` and deploy.
2. In the settings of the function, turn **Verify JWT** off. The function checks the password from step 5 instead.
3. **Edge Functions > Secrets**: add `FIREBASE_SERVICE_ACCOUNT` with the whole content of the JSON file from step 2.

Or with the Supabase CLI: `supabase functions deploy send-push`, then `supabase secrets set`.

## 5. Connect the database to the function

In the **SQL Editor**, with your project ref. The second line makes up a password that only the database knows:

```sql
select vault.create_secret('https://YOUR-PROJECT-REF.supabase.co/functions/v1/send-push', 'push_function_url');
select vault.create_secret(encode(extensions.gen_random_bytes(32), 'hex'), 'push_function_secret');
```

To stop all notifications: `delete from vault.secrets where name = 'push_function_url';`

## 6. Build and try

```sh
flutter build apk --release --obfuscate --split-debug-info=build/symbols --dart-define-from-file=.env.production
```

`--obfuscate` and `--split-debug-info` make the download smaller. Add `--dart-define=APP_BRAND=vibe` for Vibe Chat.

Then `sh tool/shrink_apk.sh build/app/outputs/flutter-apk/app-release.apk Sapna-Chat.apk` packs it below 30 MB.

Install it on two phones, sign in with two accounts that are friends, and allow notifications. Close the app on one phone and write from the other.

## If nothing arrives

| Check | What it means |
|---|---|
| `select * from push_tokens;` is empty | The build has no `google-services.json`, or the app was not opened after signing in |
| `select status_code, error_msg from net._http_response order by created desc limit 5;` | `403`: the password of step 5 is missing. `401`: Verify JWT is still on. `404`: wrong address. No rows: step 5 is missing |
| **Edge Functions > send-push > Logs** | What Firebase answered |
| Only one phone gets nothing | Xiaomi, Oppo, Vivo and Realme stop closed apps. Allow **Autostart** and choose **No restrictions** for the battery. An app closed with **Force stop** gets nothing until it is opened again |

## How it works

1. A trigger on `messages` calls `send-push` through `pg_net`, after the message is saved. If this fails, the message is still sent.
2. The function asks `get_push_messages` whom to notify. Muted chats, blocked people, messages already read and people who turned notifications off are left out. With **Show message preview** off, the text is only "New message".
3. Firebase wakes the app, which draws the notification itself: Firebase cannot add a reply field.
4. A reply goes to `reply_from_notification` with the key of that notification. The key works in one conversation, for 7 days, until that phone signs out. The database keeps only its hash.

Calls take the same way: a trigger on `call_members` announces that a phone should ring, and later that it should stop. **Decline** goes to `decline_from_notification` with a key that works for that call only, for 2 minutes.

The name of the sender and the preview pass through Google's servers.
