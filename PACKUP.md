# PACKUP — Resume checkpoint for MANTHEONUM v1

**Date:** 2026-12-26  
**Working dir:** `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum`  
**Repo:** `https://github.com/xom669/MANTHEONUM.git` (main)  
**Output style:** Concise

## Where things stand

### ✅ Done
- `reminder_service.dart` rewritten to match `flutter_local_notifications` 17.2.4 API (removed `WindowsInitializationSettings`/`WindowsNotificationDetails`, use per-platform `AndroidFlutterLocalNotificationsPlugin.zonedSchedule` + `IOSFlutterLocalNotificationsPlugin.zonedSchedule`, `checkPermissions()` on IOS plugin, `ReminderPermissionState` enum defined locally).
- `flutter analyze`: **clean** — 0 errors/warnings for our code (only pre-existing `package:flutter/material.dart` deprecation infos + `flutter_lints.yaml` include warning).
- `flutter test`: **all 10 tests pass** (task_engine 5, sync_and_folder 4, widget 1).
- Auth gate + secure-storage session restore + sign-in/sign-up/reset + settings Account card + Sign Out + `clearAllSyncedData()` all implemented and compiling.
- All platform configs done: macOS entitlements/Info.plist/AppDelegate (global hotkey Cmd+Shift+S, notification categories), Android manifest/MainActivity/build.gradle (capture channel, signing fallback, desugaring), Windows `flutter_window.cpp`/main.cpp (Ctrl+Shift+S hotkey, capture channel), WiX `mantheonum.wxs` (full Release harvest + shortcut + MajorUpgrade).
- `.env.local` created (gitignored) with `SUPABASE_URL` + `SUPABASE_ANON_KEY`; `SUPABASE_AUTHS.md` added to `.gitignore`. Never commit either.

### 🚧 In progress / blocked
- **macOS release build:** `flutter build macos --release --dart-define-from-file=.env.local` exits 0 but aborts before producing `*.app` because **CocoaPods is not installed** ("CocoaPods not installed or not in valid state. Skipping pod install."). Plugins `flutter_local_notifications` and `flutter_secure_storage_macos` need it. Attempted `gem install cocoapods` — interrupted by user before completion. `sudo` requires a password (no interactive terminal).
  - Next: install CocoaPods (user-assisted, or use `brew install cocoapods` if brew available), then re-run the macOS build, then `bash packaging/macos/build_dmg.sh`.
- **Android .apk:** Not built. No Android SDK locally. Options: install SDK locally, or build via GitHub Actions `ubuntu-latest`.
- **Windows .msi:** Cannot compile natively on macOS. Needs `windows-latest` GitHub Actions with WiX v4.
- **Live Supabase schema:** `supabase/migrations/0001_initial_schema.sql` is complete but NOT applied to project `fusfubwmfboxrcacjxhi`. No local psql/supabase CLI and no DB password → user must apply via Supabase Dashboard SQL Editor. Confirm Email/Password Auth enabled; decide email confirmation for v1.
- **GitHub Actions:** `.github/workflows/release.yml` not yet created (3 jobs: android/macos/windows, `workflow_dispatch` + `v*` tags; secrets `SUPABASE_URL`/`SUPABASE_ANON_KEY` as GH Secrets).
- **README:** Not yet updated with v1 build status / artifact paths / CI download instructions.
- **Commit & push:** Not done. Changes are staged in working tree (see `git status` below). Must confirm no secrets staged (`.env.local`, `SUPABASE_AUTHS.md`, `android/key.properties`, `*.jks`, `*.keystore`, `ghp_` all gitignored — verified). Commit message ends with `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`; user to revoke/rotate the one-time PAT after push.

### Git status (working tree, uncommitted)
```
 M .gitignore
 M mantheonum/analysis_options.yaml
 M mantheonum/lib/app/adaptive_shell.dart
 M mantheonum/lib/app/providers.dart
 M mantheonum/lib/data/local/app_database.dart
 M mantheonum/lib/features/auth/auth_screen.dart
 M mantheonum/lib/features/folders/block_editor.dart
 M mantheonum/lib/features/settings/settings_screen.dart
 M mantheonum/lib/main.dart
 M mantheonum/lib/platform/capture_bridge.dart
 M mantheonum/lib/platform/reminder_service.dart
 M mantheonum/packaging/windows/mantheonum.wxs
 M mantheonum/pubspec.lock
 M mantheonum/pubspec.yaml
?? ".MD FILES/v1-notes.md"
?? REVIEW.md
?? mantheonum/.metadata
?? mantheonum/android/
?? mantheonum/macos/
?? mantheonum/test/widget_test.dart
?? mantheonum/windows/
?? prompt-1.md
```
Ignored (confirmed): `mantheonum/.env.local`, `mantheonum/android/key.properties`, `SUPABASE_AUTHS.md`.

### Key files
- `lib/platform/reminder_service.dart` — reminder scheduler (fixed)
- `lib/main.dart` — MantheonumApp auth gate + secure storage restore
- `lib/app/providers.dart` — authStateProvider, currentUserIdProvider
- `lib/features/auth/auth_screen.dart` — sign in / sign up / reset / offline
- `lib/features/settings/settings_screen.dart` — Account card + Sign Out
- `lib/data/local/app_database.dart` — clearAllSyncedData()
- `packaging/macos/build_dmg.sh` — validated (`bash -n` OK)
- `packaging/windows/mantheonum.wxs` — validated (`xmllint --noout` OK)

### Next actions (in order)
1. Install CocoaPods; re-run macOS release build; run `build_dmg.sh`; smoke-test the .app/.dmg.
2. Apply `0001_initial_schema.sql` to live Supabase via Dashboard (user action).
3. Build Android .apk (local SDK or GHA ubuntu-latest).
4. Build Windows .msi (GHA windows-latest + WiX v4).
5. Create `.github/workflows/release.yml`.
6. Update README.md.
7. Verify no secrets staged; commit + push to main; user rotates PAT.
