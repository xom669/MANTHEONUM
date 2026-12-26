# Work done so far — MANTHEONUM v1 (2026-12-26)

## Completed this session
- Fixed `lib/platform/reminder_service.dart` for `flutter_local_notifications` 17.2.4:
  - Removed nonexistent `WindowsInitializationSettings` / `WindowsNotificationDetails`.
  - Scheduling now per-platform: `AndroidFlutterLocalNotificationsPlugin.zonedSchedule` (exactAllowWhileIdle) + `IOSFlutterLocalNotificationsPlugin.zonedSchedule` (Darwin).
  - Permission check uses `IOSFlutterLocalNotificationsPlugin.checkPermissions()`; `requestPermissions(sound:alert:badge:)` named args.
  - Defined local `enum ReminderPermissionState { unknown, granted, denied }`.
  - Removed `unawaited()` around void `onNotificationAction` callback.
- `flutter analyze`: clean (0 errors/warnings for our code; only pre-existing `material.dart` deprecation infos).
- `flutter test`: **all 10 tests pass** (task_engine 5, sync_and_folder 4, widget 1).

## Completed earlier (from summary)
- Auth gate: `MantheonumApp` restores cached Supabase session via `flutter_secure_storage` (Keychain/Credential Locker/Keystore), listens to `onAuthStateChange`, routes to AuthScreen / AdaptiveShell / restoring spinner.
- Providers: `authStateProvider` (StreamProvider from Supabase auth) + `currentUserIdProvider` with local fallback.
- Auth screen: sign-in/sign-up/password-reset with validation, offline-continue option, dark theme.
- Settings screen: Account card (email, outbox count), Sign Out (blocked if outbox non-empty), `clearAllSyncedData()`, privacy note.
- `app_database.clearAllSyncedData()` — deletes all 7 synced tables + outbox, resets sync cursor.
- Block editor: 600ms debounce on text edits.
- Capture bridge: MethodChannel `mantheonum/capture` for native share intents / hotkeys.
- Platform configs: macOS entitlements/Info.plist/AppDelegate (Cmd+Shift+S global hotkey, UNNotificationCenter categories); Android manifest/MainActivity/build.gradle (capture channel, SEND intent filters, desugaring, signing fallback); Windows `flutter_window.cpp`/main.cpp (Ctrl+Shift+S via RegisterHotKey, capture channel, window title MANTHEONUM); WiX `mantheonum.wxs` v4 (harvest Release output, Start Menu shortcut, MajorUpgrade).
- Secrets hygiene: `.env.local` (gitignored) holds `SUPABASE_URL`/`SUPABASE_ANON_KEY`; `SUPABASE_AUTHS.md` added to `.gitignore`; never committed.

## Blocked / not yet done
- macOS `.app`/`.dmg` build: Flutter aborts without CocoaPods (`flutter_local_notifications`, `flutter_secure_storage_macos` need pods). CocoaPods install was interrupted; needs user-assisted install (sudo password or brew).
- Android `.apk`: no Android SDK locally; use GHA ubuntu-latest or install SDK.
- Windows `.msi`: can't compile on macOS; needs windows-latest GHA + WiX v4.
- Live Supabase schema (`0001_initial_schema.sql`) not applied to project `fusfubwmfboxrcacjxhi` — user must apply via Supabase Dashboard SQL Editor (no local psql/supabase CLI, no DB password).
- `.github/workflows/release.yml` not created.
- `README.md` not updated.
- Not yet committed/pushed to `https://github.com/xom669/MANTHEONUM.git` main.

See `PACKUP.md` for the full resume checkpoint including git status and ordered next actions.
