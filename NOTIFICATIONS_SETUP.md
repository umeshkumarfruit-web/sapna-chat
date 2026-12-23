# Push notifications

**Nothing is sent yet.** The database and the app are prepared. Sending needs a Firebase project, which only the owner of the app can create.

## What is ready

- `push_tokens`, `register_push_token` and `remove_push_token` store the address of each device.
- `get_push_messages(message_id)` returns the devices to notify, with title and text. It leaves out muted chats, blocked people, messages that were already read, and people who turned notifications off. With **Show message preview** off, the text is only "New message".
- In the app, `lib/features/notifications/push_service.dart` has the `PushService` interface and the repository for tokens. `NoPushService` is used until there is a real one.

## What is left

1. Create a Firebase project and add the Android, iOS and web apps. iOS also needs an Apple developer account and an APNs key.
2. Add `firebase_core` and `firebase_messaging`, and write a `FirebasePushService`: ask for permission, return the token, and report the `conversation_id` of a tapped notification.
3. Register the token after sign-in, and remove it before sign-out. Open `AppRoutes.chat(id)` when a notification is tapped.
4. Write a Supabase Edge Function that calls `get_push_messages` with the `service_role` key and sends each row through the FCM HTTP v1 API. Delete tokens that FCM reports as gone. Keep the Firebase service account in the function's secrets, never in this repository.
5. Add a Database Webhook on inserts into `messages` that calls the function.
