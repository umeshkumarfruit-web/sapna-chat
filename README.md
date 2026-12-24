# Sapna Chat

A white and orange messaging app built with Flutter. Real accounts, contacts, friend requests, one-to-one chats with photos, videos, documents and voice messages, and audio and video calls with up to four people. Stories for friends that last 24 hours.

![Account screens](docs/screenshots/phase2_account.png)

![Main screens](docs/screenshots/phone_main.png)

## Run it

You need **Flutter 3.47 or newer** (check with `flutter --version`, update with `flutter upgrade`). Older versions cannot resolve the packages, because Material now ships as the separate `material_ui` package.

Then create your Supabase project with [SUPABASE_SETUP.md](SUPABASE_SETUP.md) and run:

```sh
cp .env.example .env.development     # add your URL and publishable key
flutter pub get
flutter run --dart-define-from-file=.env.development
```

Without keys the app opens a page that says what is missing. It never pretends to log in.

Checks:

```sh
dart format lib test
flutter analyze
flutter test
```

Android asks for SDK platform 37, which `permission_handler` 13 is built against. Android Studio or Gradle downloads it on the first build.

If iOS falls back to CocoaPods, add `PERMISSION_CAMERA=1` to the Podfile as the `permission_handler` README shows. Swift Package Manager, the current default, reads it from `Info.plist`.

## Try these

- **Find people:** Contacts > Find people. Search by username, name or a whole mobile number.
- **Requests:** Contacts > Incoming and Sent. Both people see changes without refreshing.
- **Chat:** open a friend's profile and choose Message. Both people see messages, ticks and typing live.
- **Message actions:** press and hold a message, or right-click on a computer. Swipe right to reply.
- **Calls:** open a chat with a friend and tap the phone or the camera. Both people need the app open. Once connected, **Add people** at the top left rings another friend, and **Share screen** shows them this screen (Android app and computer browsers).
- **Theme:** Settings > Dark mode.

## Structure

```
lib/
  main.dart, app.dart
  config/        app_config.dart: name, version, code timing
  core/          config, constants, errors, theme, router, utils, helpers
  models/        user, contact, settings, presence, chat, message, story, call
  providers/     app_providers.dart: repositories and app-wide state
  services/
    supabase_service.dart
    media_service.dart
  features/      splash, onboarding, authentication, home, chats, messages,
                 media_sharing, voice_notes, message_reactions,
                 notifications, stories, calls, contacts, friend_requests, user_search,
                 blocked_users, profile, settings, presence
  shared/        reusable widgets and components
supabase/        config, migrations, database security tests
test/            unit, account, contacts, chats, user-flow, every-route and live tests
tool/            generate_brand_assets.py: logo, icons, illustrations
```

Each feature owns its `screens`, `widgets` and `controllers`.

### Where data comes from

| Real, from Supabase | Sample, until its phase |
|---|---|
| Login, session, logout | |
| My profile, username, picture | |
| Contacts, friend requests, search, blocking | |
| Other people's profiles, online status, last seen | |
| Chats, messages, files, voice messages | |
| Audio and video calls, call history | |
| Stories with viewers, likes and replies | |
| Theme, notification and privacy settings | |
| Account deletion request | |

Real features follow one path: screen, then provider, then repository in `features/<name>/data`, then `services/supabase_service.dart`. Only repositories talk to Supabase, and they turn every failure into an `AppException` with a message for people.

Nothing in the app is sample data any more.

## Contacts and friend requests

**Migrations.** Phase 3 adds `011` to `017`: `friend_requests`, `friendships`, `blocked_users`, the `phone_discoverable` setting, search, and the Realtime trigger. Run `supabase db push`, or run the files by hand in order. Nothing in `001` to `010` changed.

**Functions and access rules.** The app can only read its own rows in the three tables. Every change goes through a database function that locks the pair of people first, so two simultaneous taps cannot create two requests or two friendships. The functions are listed in [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md), the rules in [SECURITY.md](SECURITY.md).

**Realtime.** Each person listens to one private channel, `connections:<user id>`. Database triggers send an empty "changed" message there and the app reloads the list, also after every reconnect. In the dashboard, keep **Realtime > Settings > Allow public access** off. No table needs to be added to a publication.

**Supabase configuration.** Besides the migrations, nothing new. `016` turns on the `pg_trgm` extension by itself.

**Tests.** `flutter test` runs everything that needs no server. With the Supabase CLI, `supabase test db` runs all database checks. The two-account test needs a development project and two test numbers, as [AUTHENTICATION_SETUP.md](AUTHENTICATION_SETUP.md#run-the-live-test) explains.

**Known limitations**

- A rejected person can ask again. Blocking stops that. There is a limit of 100 requests per day.
- A friend's new name or picture appears after the next reload of the list, not at once.
- Supabase checks access to a presence channel when it is joined and when the token is renewed. Someone you block while they are watching may see your online dot until then, at most an hour with the default settings.
- Profile pictures are public files. Someone who saved the address can still open it after a block.
- Searches of 2 letters read the whole profile table. Fine for thousands of people, not for millions.
- There are no push notifications for requests yet.

## Chats

**How it works.** `ChatsController` holds the chat list, `ConversationController` one open chat, `OutboxController` the messages on their way. The app makes each message's id, so sending again after a lost answer never creates a second message. Every change in a conversation gets the next number, and a device that was away asks for everything after the last number it has.

**Migrations.** Phase 4 adds `018` to `022`. Nothing in `001` to `017` changed. `019` creates the private `chat-media` bucket: see [STORAGE_SETUP.md](STORAGE_SETUP.md).

**Realtime.** `inbox:<user id>` says which conversation changed, never what is in it. `typing:<conversation id>` carries typing signals, which are not stored. Both are private channels. Keep **Allow public access** off.

**Notifications.** On Android, new messages show a notification with sound and a reply field. `024` and your own Firebase project turn them on: [NOTIFICATIONS_SETUP.md](NOTIFICATIONS_SETUP.md).

**Stories.** `025` creates them: words or a photo for friends, for 24 hours. The owner sees who watched and who liked. An answer lands in the chat with a small picture of the story, which opens it. Muting and reporting stories come later.

**Ticks.** One tick: sent, the other phone has not received it. Two grey ticks: delivered. Two orange ticks: seen. Hold a message of yours and tap **Info** for the times. `026` adds this, and lets an Android phone report "delivered" from the notification while the app is closed.

**Environment variables.** None are new.

**Known limitations**

- Without a notification, "delivered" waits until the app is opened: on the iPhone, on the web, in muted chats and with notifications off.
- Messages are **not end-to-end encrypted**. They are encrypted on the way and protected by access rules, but whoever runs the Supabase project can read them.
- Messages that are still waiting to be sent are lost when the app is closed.
- "Delete for me" reaches your other open devices when they reload the chat.
- A file that someone has already opened may stay in their device's cache after it is deleted.
- Uploads show that they are running, not how far they are.
- A video's first picture is read from the video itself, so it takes a moment to appear.
- Voice messages recorded in some browsers are WebM, which older iPhones cannot play.
- Files can be up to 25 MB. The free Supabase plan stores 1 GB in total.

## Calls

**How it works.** `CallController` runs the one call of a device, whatever page is open. `CallDevice` is the microphone and camera. For each other person, a `CallConnection` arranges a `CallPeer`, the WebRTC connection to their device. The database decides who may call whom, notices when someone is busy, and keeps the history. Sound and picture go **directly from device to device**, or through a relay when the networks do not allow that. WebRTC encrypts them on the way, and the relay cannot read them. Nothing is recorded.

While it rings, both devices already fetch the relay and open the channel, so an answered call connects quickly. A shared screen travels in the place of the camera picture. Android requires a notification during that time: `ScreenShareService`.

**Web builds** need `--dart-define=WEBRTC_USE_HTML_ELEMENT_VIEW=true`, as in `.github/workflows/deploy.yml`. The browser then shows the video itself. Without it, pictures can stay black.

**Migrations.** `023_create_calls.sql` and `028_create_group_calls.sql`. Run them before publishing the app.

**Realtime.** `calls:<user id>` says which call changed. `call:<call id>` lets the devices find each other and closes with the call. Both are private channels.

**Cost.** None. The app uses two public STUN servers, from Google and Cloudflare, which only tell a device its own internet address.

**Known limitations**

- It rings only while the other person has the app open. Ringing a closed app needs push notifications: [NOTIFICATIONS_SETUP.md](NOTIFICATIONS_SETUP.md).
- Some pairs of networks, often mobile data or offices, do not allow a direct connection. A relay (TURN) solves this. Set it up once: [CALLS_SETUP.md](CALLS_SETUP.md). Without it, such calls fail and the app says so.
- A direct connection shows each device the internet address of the other. Only friends can call each other, but someone who is added to a call may be a stranger to the others.
- On Android, the system can silence the microphone while the app is in the background.
- "Camera off" sends black pictures. The camera light may stay on.
- Up to four people. Every device sends its sound and picture to each of the others, so a group video call needs a good connection. Everyone in it needs version 5.3 or newer.
- An audio call cannot become a video call. Phone browsers cannot share a screen. A shared screen comes without the sound of other apps.

## Documents

| File | About |
|---|---|
| [SUPABASE_SETUP.md](SUPABASE_SETUP.md) | Start here: project, tables, keys |
| [AUTHENTICATION_SETUP.md](AUTHENTICATION_SETUP.md) | SMS provider, codes, live test |
| [STORAGE_SETUP.md](STORAGE_SETUP.md) | Profile pictures and chat files |
| [NOTIFICATIONS_SETUP.md](NOTIFICATIONS_SETUP.md) | How to turn on push notifications |
| [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md) | Tables and functions |
| [SECURITY.md](SECURITY.md) | Access rules and launch checklist |
| [DEPLOYMENT.md](DEPLOYMENT.md) | Put it online for free: GitHub Pages, Supabase, Google sign-in |
| [CALLS_SETUP.md](CALLS_SETUP.md) | The relay that calls on mobile data need |
| [CALLS_REPORT.md](CALLS_REPORT.md) | How calls were tested |
| [PHASE_4_REPORT.md](PHASE_4_REPORT.md) | What was tested, and what was not |
| [PHASE_3_REPORT.md](PHASE_3_REPORT.md), [PHASE_2_REPORT.md](PHASE_2_REPORT.md) | The same for earlier phases |

## Design system

| Token | Light | Dark |
|---|---|---|
| Primary | `#FF7900` | `#FF7900` |
| Secondary | `#FF9A3D` | `#FF9A3D` |
| Tint | `#FFF0E4` | `#3A2616` |
| Background | `#FFFFFF` | `#171412` |
| Text | `#292929` | `#F6F1EC` |

Small orange text on white uses `#BF5600`, because `#FF7900` is too light to read at that size. For the same reason small grey text is `#6F6F6F` instead of `#777777`.

The logo is a typing indicator whose third dot has become a dream star. The loader and the empty states repeat the idea. Edit `tool/generate_brand_assets.py` and run it to rebuild every icon.

Fonts are Figtree and Baloo 2, bundled under the SIL Open Font License.

## Dependencies

| Package | Used for |
|---|---|
| `material_ui` | Material 3 widgets |
| `flutter_riverpod` | State and dependency injection |
| `go_router` | Routes and the adaptive shell |
| `google_fonts` | Typography from bundled files |
| `flutter_svg` | Logo, avatars, illustrations |
| `cached_network_image` | Remote avatars and photos |
| `supabase_flutter` | Auth, database, storage, realtime |
| `file_picker`, `image_picker` | Choosing files |
| `video_player`, `just_audio` | Playing videos and voice messages |
| `flutter_webrtc` | Audio and video calls |
| `record`, `path_provider` | Recording voice messages |
| `uuid` | Message ids |
| `http` | Recognises network failures |
| `lottie` | Empty-state animation |
| `image_picker` | Profile, story and chat photos |
| `permission_handler` | Camera permission on phones |
| `flutter_lints` (dev) | Lint rules |
