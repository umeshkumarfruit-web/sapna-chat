# Phase 1 completion report

## Results

| Check | Result |
|---|---|
| `dart format` | Clean |
| Static analysis (`dart analyze` with `flutter_lints` and strict casts) | No issues found |
| Tests | 38 of 38 passed |
| Routes | 40 locations, each at 4 sizes in light and dark, no overflow |
| Large text | Every route at 1.6x text on a phone, no overflow |

Sizes tested: 320x568, 390x844, 834x1112, 1440x900.

### How this was checked

The build machine could not reach Flutter's download server or pub.dev. The toolchain was assembled from official sources instead: Flutter 3.50.4 source from GitHub, the Dart 3.14.5 SDK, and each package at its release tag. The app was compiled for the web, and the tests ran in Chrome.

**Not run:** the `flutter` command itself, an Android build, an iOS build, and anything on a real phone. The Android and iOS folders come from Flutter 3.50.4's own templates. Run `flutter pub get`, `flutter analyze`, `flutter test` and `flutter run` once on your machine before you build on this.

## Files

147 Dart files in `lib`, 5 in `test`, plus `android`, `ios`, `web`, `assets` and `tool`.

## Screens

Splash, 3 onboarding pages, login, create account, mobile number with country picker, one-time code, profile setup, username, chats, conversation, archived chats, updates, story viewer, story creation (camera or gallery, text editor, photo caption), calls, audio call, video call, incoming call, contacts, user profile, my profile, edit profile, share sheet with QR placeholder, settings, account, privacy, blocked contacts, wallpaper, chat history, archive settings, notifications, theme, help, about, delete account, page not found.

## Working locally

- Navigation, bottom bar, tablet rail, desktop sidebar and list-beside-chat layout
- Form validation, error and loading states
- Search in chats, calls and contacts (name, username, number)
- Send, reply, edit, forward, copy, react, delete for me, delete for everyone
- Pin, mute, archive and mark chats as read
- Story progress, tap, hold, like, reply, viewers list, and posting to this device
- Friend requests: accept, reject, send, cancel
- Profile editing and photo picking
- Light, dark and device themes, plus 6 chat wallpapers

## Preview only, and labelled so in the app

- Login and one-time code: nothing is verified
- Voice notes: the recorder counts seconds but records nothing, and Play makes no sound
- Documents: a sample file is attached, and opening is not available
- Calls: designs only, no camera or microphone
- QR code: a drawing that encodes nothing
- Notification, privacy, read-receipt and blocking choices are stored but not enforced

## Remaining limitations

1. Nothing is saved. A restart brings back the sample data, light mode and onboarding.
2. White text on `#FF7900` buttons has a contrast of about 2.6:1, below the 4.5:1 accessibility guideline. It follows the white and orange brief. Button labels are large and bold to help.
3. Photo picking and camera permission need a check on real phones.
4. The Android release build is signed with the debug key. Add your own before publishing.
5. The app id is `com.sapnachat.app` and the support address is a placeholder. Change both if you need to.

Phase 2 has not been started.
