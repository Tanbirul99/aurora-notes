# Aurora Notes

A glassmorphic notes app for Android, built with Flutter. Notes float as frosted glass over a slowly drifting aurora, in light or dark.

<p>
  <img src="store/screenshots/01-home.png" width="24%" alt="Home screen in light mode">
  <img src="store/screenshots/02-checklist.png" width="24%" alt="A checklist in the editor">
  <img src="store/screenshots/03-dark.png" width="24%" alt="Home screen in dark mode">
  <img src="store/screenshots/05-reminder.png" width="24%" alt="Setting a reminder">
</p>

## Features

- Notes and checklists with autosave, undo and redo, and drag to reorder
- Pin, colour, label, archive, and a 7-day trash
- Search across notes, list items and labels, with matches highlighted
- Reminders that open the note when tapped
- Photos from the gallery or camera
- Backup to a single file, and restore on another phone
- Light, dark and system themes; respects large text and "remove animations"
- Private: no account, ads, tracking or internet permission

## Built with

Flutter, Riverpod (state), go_router (navigation), Drift on SQLite (storage), flutter_local_notifications (reminders), and a fragment shader for the aurora background.

## Project layout

| Path | What's there |
|---|---|
| `lib/app` | App widget, routes, opening animation |
| `lib/brand` | The painter behind the app icon and logo |
| `lib/core` | Theme, settings, reminder and photo services |
| `lib/data` | Database, repository, note actions, backup |
| `lib/features` | Home, editor, labels, onboarding, settings |
| `lib/ui` | Glass components, motion, aurora background |
| `shaders` | The aurora fragment shader |
| `store` | Google Play listing text, artwork, privacy policy |
| `tool` | Artwork renderers and the upload-key script |

## Run it

Needs Flutter with Dart 3.14 or newer, JDK 21, and Android SDK 37.

```sh
flutter pub get
flutter run            # on a connected Android phone (Android 7.0+)
flutter analyze
flutter test
```

If you change the database tables, regenerate the Drift code:

```sh
dart run build_runner build
```

## Release build

Release builds are signed with the key described in `android/key.properties`. That file and the keystore are never committed. Without them, release builds fall back to the debug key, which Google Play refuses.

```sh
flutter build appbundle --release
```

`store/README.md` has the full Google Play steps.

## Artwork

The icons, screenshots and feature graphic are rendered from code, using demo notes:

```sh
flutter test tool/brand_art_test.dart
flutter test tool/store_art_test.dart
```

## Fonts

Sora and Plus Jakarta Sans, both under the SIL Open Font License (see `assets/fonts`).
