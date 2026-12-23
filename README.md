# Sapna Chat

A white and orange messaging app built with Flutter. This is **Phase 1 of 10**: the complete frontend on sample data. There is no backend yet.

![Main screens](docs/screenshots/phone_main.png)

## Run it

You need **Flutter 3.47 or newer** (check with `flutter --version`, update with `flutter upgrade`). Older versions cannot resolve the packages, because Material now ships as the separate `material_ui` package.

```sh
flutter pub get
flutter run              # phone or emulator
flutter run -d chrome    # web
```

Checks:

```sh
dart format lib test
flutter analyze
flutter test
```

Android asks for SDK platform 37, which `permission_handler` 13 is built against. Android Studio or Gradle downloads it on the first build.

If iOS falls back to CocoaPods, add `PERMISSION_CAMERA=1` to the Podfile as the `permission_handler` README shows. Swift Package Manager, the current default, reads it from `Info.plist`.

## Try these

- **Login:** any correctly formatted email and password, for example `aarav@example.com` and `chai12345`.
- **One-time code:** any 6 digits continue. `000000` shows the error state. No SMS is ever sent.
- **Message actions:** press and hold a message, or right-click on a computer. Swipe right to reply.
- **Incoming call design:** Calls > More options > Preview incoming call.
- **Theme:** Settings > Dark mode.

## Structure

```
lib/
  main.dart, app.dart
  config/        app_config.dart: name, version, preview flags
  core/          constants, theme, router, utils, helpers, extensions
  models/        user, chat, message, story, call, contact
  providers/     app_providers.dart: repositories and app-wide state
  services/
    repositories/  interfaces the app depends on
    mock/          sample data and mock implementations
    media_service.dart
  features/      splash, onboarding, authentication, home, chats,
                 stories, calls, contacts, profile, settings
  shared/        reusable widgets and components
test/            unit, user-flow and every-route layout tests
tool/            generate_brand_assets.py: logo, icons, illustrations
```

Each feature owns its `screens`, `widgets` and `controllers`.

### Connecting a backend later

Screens never touch sample data directly. They read Riverpod controllers, which call the interfaces in `services/repositories/repositories.dart`. In a later phase:

1. Write Supabase classes that implement those interfaces.
2. Bind them in `providers/app_providers.dart`.
3. Extend the interfaces with writes (send, edit, react) and streams, and call them from the controllers, which change local state only today.
4. `usersProvider`, `currentUserProvider` and the `SampleUsers.meId` constant still come from sample data. Replace them with the signed-in session.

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
| `cached_network_image` | Remote avatars and photos, ready for Phase 2 |
| `lottie` | Empty-state animation |
| `image_picker` | Profile, story and chat photos |
| `permission_handler` | Camera permission on phones |
| `flutter_lints` (dev) | Lint rules |
