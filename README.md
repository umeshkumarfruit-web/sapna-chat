# Sapna Chat

A white and orange messaging app built with Flutter. This is **Phase 2 of 10**: real accounts, profiles, settings, pictures and online status on Supabase. Chats, contacts, stories and calls still show sample data.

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

- **Message actions:** press and hold a message, or right-click on a computer. Swipe right to reply.
- **Incoming call design:** Calls > More options > Preview incoming call.
- **Theme:** Settings > Dark mode.

## Structure

```
lib/
  main.dart, app.dart
  config/        app_config.dart: name, version, code timing
  core/          config, constants, errors, theme, router, utils, helpers
  models/        user, settings, presence, chat, message, story, call
  providers/     app_providers.dart: repositories and app-wide state
  services/
    supabase_service.dart
    repositories/  interfaces the app depends on
    mock/          sample data and mock implementations
    media_service.dart
  features/      splash, onboarding, authentication, home, chats,
                 stories, calls, contacts, profile, settings, presence
  shared/        reusable widgets and components
supabase/        config, migrations, database security tests
test/            unit, account, user-flow, every-route and live tests
tool/            generate_brand_assets.py: logo, icons, illustrations
```

Each feature owns its `screens`, `widgets` and `controllers`.

### Where data comes from

| Real, from Supabase | Sample, until its phase |
|---|---|
| Login, session, logout | Chats and messages |
| My profile, username, picture | Contacts, friend requests, blocking |
| Theme, notification and privacy settings | Stories |
| My online status and last seen | Calls |
| Account deletion request | Other people's profiles and online dots |

Real features follow one path: screen, then provider, then repository in `features/<name>/data`, then `services/supabase_service.dart`. Only repositories talk to Supabase, and they turn every failure into an `AppException` with a message for people.

Sample features still use the interfaces in `services/repositories`. Replace their mock classes in later phases.

## Documents

| File | About |
|---|---|
| [SUPABASE_SETUP.md](SUPABASE_SETUP.md) | Start here: project, tables, keys |
| [AUTHENTICATION_SETUP.md](AUTHENTICATION_SETUP.md) | SMS provider, codes, live test |
| [STORAGE_SETUP.md](STORAGE_SETUP.md) | Profile pictures |
| [DATABASE_SCHEMA.md](DATABASE_SCHEMA.md) | Tables and functions |
| [SECURITY.md](SECURITY.md) | Access rules and launch checklist |
| [PHASE_2_REPORT.md](PHASE_2_REPORT.md) | What was tested, and what was not |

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
| `http` | Recognises network failures |
| `lottie` | Empty-state animation |
| `image_picker` | Profile, story and chat photos |
| `permission_handler` | Camera permission on phones |
| `flutter_lints` (dev) | Lint rules |
