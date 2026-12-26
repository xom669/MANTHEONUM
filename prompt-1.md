# MANTHEONUM v1 — Execution Prompt (`prompt-1.md`)

> **Goal:** Turn the existing Flutter + Drift SQLite + Supabase scaffold in `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum` into a working, installable **v1** application with **Android (`.apk`)**, **macOS (`.app` / `.dmg`)**, and **Windows (`.msi`)** builds, connected to the live Supabase backend, tested, and pushed cleanly to `https://github.com/xom669/MANTHEONUM.git` (`main`).

> **Security Rule (Mandatory):** Do **NOT** hardcode, print, or commit any secrets, API keys, database passwords, or GitHub tokens (`ghp_...`) into source code, docs, workflows, or `.git/config`. Read Supabase public config from `/Users/dipanjanbaidya/d/MANTHEONUM/SUPABASE_AUTHS.md` into the gitignored `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/.env.local`. Never commit `SUPABASE_AUTHS.md` or `.env.local`.

---

## 1. Current Verified Repository & Environment State

- **Repo root:** `/Users/dipanjanbaidya/d/MANTHEONUM` (branch `main`, synced with `origin/main` at `83f073f`)
- **Flutter app root:** `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum`
- **Reference specs & logs:**
  - `/Users/dipanjanbaidya/d/MANTHEONUM/README.md`
  - `/Users/dipanjanbaidya/d/MANTHEONUM/REVIEW.md`
  - `/Users/dipanjanbaidya/d/MANTHEONUM/UPDATES_2026-12-25.md`
  - `/Users/dipanjanbaidya/d/MANTHEONUM/.MD FILES/implementation-to-be-done-2026-12-25.md`
  - `/Users/dipanjanbaidya/d/MANTHEONUM/.MD FILES/v1-notes.md`
  - `/Users/dipanjanbaidya/d/MANTHEONUM/.MD FILES/definition.md`
  - `/Users/dipanjanbaidya/d/MANTHEONUM/.MD FILES/design.md`
  - `/Users/dipanjanbaidya/d/MANTHEONUM/.MD FILES/structure.md`
  - `/Users/dipanjanbaidya/d/MANTHEONUM/.MD FILES/data-structure.md`
  - `/Users/dipanjanbaidya/d/MANTHEONUM/prototype` (visual/behavior reference only — do **not** ship as v1)
- **Local untracked/modified files already present (from `flutter create`):**
  - `mantheonum/android/`, `mantheonum/macos/`, `mantheonum/windows/`, `mantheonum/.metadata`, `mantheonum/test/widget_test.dart`
  - Modified: `mantheonum/analysis_options.yaml`, `mantheonum/pubspec.lock`
  - Untracked docs: `.MD FILES/v1-notes.md`, `REVIEW.md`, `SUPABASE_AUTHS.md`
- **Local toolchain check (this Mac):**
  - **Flutter:** Installed at `~/development/flutter` (Flutter `3.50.4` / Dart `3.14.4`).
  - **Xcode:** `Xcode 27.3` (`Build version 27C47`) installed — ready to build **macOS**.
  - **Android SDK:** `/Users/dipanjanbaidya/Library/Android/sdk` is **not** installed yet — install Android Studio/SDK cmdline-tools locally **or** build `.apk` via GitHub Actions (`ubuntu-latest`).
  - **Windows `.msi`:** Cannot be compiled natively on macOS — build via **GitHub Actions (`windows-latest`)** with Visual Studio C++ Build Tools + WiX Toolset v4 (or on a Windows machine).
  - **CLI tools:** `gh`, `supabase`, and `psql` are not currently installed locally.

---

## 2. Prompt Instructions — Execute In Order

### Step 1: Git Hygiene & Secret Protection
1. Run `git status` and `git pull --ff-only origin main` inside `/Users/dipanjanbaidya/d/MANTHEONUM`.
2. Update `/Users/dipanjanbaidya/d/MANTHEONUM/.gitignore` to ignore `SUPABASE_AUTHS.md` (and verify `mantheonum/.gitignore` already ignores `.env`, `.env.*`, `!.env.example`, `android/key.properties`, `*.jks`, `*.keystore`).
3. Map Supabase credentials from `/Users/dipanjanbaidya/d/MANTHEONUM/SUPABASE_AUTHS.md` into the gitignored file `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/.env.local`.
   - **Important key-name mismatch to fix during mapping:**
     - `SUPABASE_AUTHS.md` uses: `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`
     - `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/data/remote/supabase_config.dart` expects:
       ```env
       SUPABASE_URL=<value of NEXT_PUBLIC_SUPABASE_URL from SUPABASE_AUTHS.md>
       SUPABASE_ANON_KEY=<value of NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY from SUPABASE_AUTHS.md>
       ```
   - Never place any DB password or `service_role` key inside client files.

### Step 2: Apply & Verify Live Supabase Schema
1. Apply `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/supabase/migrations/0001_initial_schema.sql` to the Supabase project referenced in `/Users/dipanjanbaidya/d/MANTHEONUM/SUPABASE_AUTHS.md`:
   - Via Supabase Dashboard SQL Editor (if `supabase`/`psql` CLI is not installed), **or** install Supabase CLI / `psql` and push the migration.
2. Verify all 7 tables (`tasks`, `task_logs`, `folders`, `items`, `blocks`, `tags`, `item_tags`), `sync_server_seq` sequence + triggers, `apply_sync_mutation` RPC, RLS policies (`user_id = auth.uid()`), private Storage bucket `mantheonum-files` (25 MB limit), and Realtime publication are live.
3. Confirm Email/Password Auth is enabled in Supabase Auth settings (and decide if email confirmation is required for v1 testing).

### Step 3: Fix Existing Scaffold Issues & Broken Generated Test
1. Fix or replace `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/test/widget_test.dart`:
   - Currently imports `package:material_ui/material_ui.dart` and references non-existent `MyApp()`.
   - Replace with a real smoke test pumping `ProviderScope(child: MantheonumApp())` from `package:mantheonum/main.dart`, keeping existing tests in:
     - `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/test/task_engine_test.dart`
     - `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/test/sync_and_folder_test.dart`
2. Run `flutter test` and `flutter analyze` inside `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum` and fix all issues before adding features.

### Step 4: Implement v1 Authentication, Secure Storage & User Isolation
Files to update:
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/pubspec.yaml`
  - Add `flutter_secure_storage` for cross-platform session storage (macOS Keychain, Windows Credential Locker, Android Keystore).
  - Run `flutter pub get`.
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/main.dart`
  - Wire Supabase `localStorage` to a `flutter_secure_storage`-backed implementation (with safe fallback/offline launch if cached session exists).
  - Add an auth gate around `AdaptiveShell()` (`/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/app/adaptive_shell.dart`):
    - If `SupabaseConfig.isConfigured` and no session is active, show `AuthScreen` (with option to sign in, sign up, reset password, or continue offline local-first).
    - If offline with a cached session, allow direct launch into `AdaptiveShell()` using local Drift SQLite.
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/features/auth/auth_screen.dart`
  - Upgrade from sign-in-only to support **Sign In**, **Sign Up** (`signUp`), and **Forgot Password** (`resetPasswordForEmail`), plus clear validation and error states following the dark MANTHEONUM theme.
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/app/providers.dart`
  - Reactively track Supabase `onAuthStateChange` so `currentUserIdProvider`, `remoteDataSourceProvider`, and `syncEngineProvider` update immediately on sign-in / sign-out.
  - On first sign-in for a user on a device, trigger full incremental pull starting at `server_seq = 0`.
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/features/settings/settings_screen.dart`
  - Add **Account** card showing signed-in email, **Sign Out** button (warn if `outboxCount > 0` before proceeding), and clear/scope local Drift SQLite on sign-out so data never leaks between users on a shared device.
  - Add honest privacy/sync note: encrypted in transit + protected by RLS, not end-to-end encrypted; note cross-device reminder cancellation latency.

### Step 5: Verify Automatic Real-Time Sync & Debounce Typing
Files to inspect/update:
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/data/sync/sync_engine.dart`
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/data/remote/supabase_remote_source.dart`
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/data/local/app_database.dart`
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/data/repositories/task_repository.dart`
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/data/repositories/folder_repository.dart`
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/features/folders/block_editor.dart`

Requirements:
1. Confirm every mutation commits atomically via `AppDatabase.runWithOutbox()` and calls `SyncEngine.onLocalMutation()` so changes sync automatically when online and queue safely offline.
2. Add a short debounce (e.g., 500–800 ms + flush on blur/dispose) for continuous note-block typing in `block_editor.dart` so keystrokes do not spam `apply_sync_mutation` RPC calls.
3. Verify Supabase Realtime events trigger the debounced `server_seq` pull across signed-in devices.
4. Confirm `supabase_config.dart` works cleanly with `sb_publishable_...` keys passed via `--dart-define-from-file=.env.local` using `Supabase.initialize(url:, publishableKey:)`.

### Step 6: Wire Native Platform Configurations & Services (All 3 OS Targets)

#### Shared Dart Platform Services
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/platform/reminder_service.dart`
  - Replace `debugPrint` stubs with real `flutter_local_notifications` + `timezone` scheduling, permission checking/requesting, and notification action handling (`action_done`, `action_snooze_15`, `action_skip`) wired to `TaskRepository`.
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/platform/capture_bridge.dart`
  - Wire `MethodChannel('mantheonum/capture')` so native share intents (Android) and global hotkeys (macOS/Windows) open `CaptureSheet` (`/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/features/capture/capture_sheet.dart`) pre-filled with the shared URL/text/file path.
- Reference contract: `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/platform/platform_notes.md`

#### macOS Runner (`/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/macos/`)
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/macos/Runner/Release.entitlements` — **Critical fix:** currently lacks network client permission! Add:
  - `com.apple.security.network.client` (`true`) — required for Supabase sync in release sandbox
  - `com.apple.security.files.user-selected.read-write` (`true`) — required for `file_picker` attachments/export
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/macos/Runner/DebugProfile.entitlements` — add the same `network.client` and `files.user-selected.read-write` entitlements.
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/macos/Runner/Info.plist` — verify app name (`MANTHEONUM`), bundle ID, and minimum macOS deployment target matching plugin requirements.
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/macos/Runner/AppDelegate.swift` — configure `UNUserNotificationCenter` delegate & action categories (`action_done`, `action_snooze_15`, `action_skip`) and optional menu bar/hotkey hook via `mantheonum/capture`.

#### Android Runner (`/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/android/`)
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/android/app/src/main/AndroidManifest.xml`:
  - Update `android:label="MANTHEONUM"` (currently lowercase `"mantheonum"`).
  - Add permissions: `INTERNET`, `ACCESS_NETWORK_STATE`, `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`, `VIBRATE`.
  - Add `<intent-filter>` for `android.intent.action.SEND` (`text/plain` and `*/*`) on `.MainActivity` for Share-to-Folder capture.
  - Register `flutter_local_notifications` scheduled notification & boot receivers so alarms survive reboot.
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/android/app/src/main/kotlin/com/mantheonum/mantheonum/MainActivity.kt`:
  - Forward initial and `onNewIntent` `ACTION_SEND` text/URL/file payloads to Flutter over `MethodChannel('mantheonum/capture')`.
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/android/app/build.gradle.kts`:
  - Enable core library desugaring if required by `flutter_local_notifications` (`isCoreLibraryDesugaringEnabled = true` + desugaring dependency).
  - Wire conditional release signing from gitignored `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/android/key.properties` (copied from `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/packaging/android/key.properties.example`), falling back safely to debug signing only for unconfigured local test builds — never commit keystores or `key.properties`.

#### Windows Runner (`/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/windows/`)
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/windows/CMakeLists.txt` & `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/windows/runner/flutter_window.cpp`:
  - Verify display name, window title (`MANTHEONUM`), and optional global hotkey (`Ctrl+Shift+S`) via Win32 `RegisterHotKey` invoking `mantheonum/capture`.
- `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/packaging/windows/mantheonum.wxs` — **Critical fix:** currently only bundles `mantheonum.exe` and `flutter_windows.dll`!
  - Update the WiX v4 definition to harvest/include the **entire** `build\windows\x64\runner\Release\` output (`mantheonum.exe`, `flutter_windows.dll`, all plugin DLLs, `data\icudtl.dat`, `data\app.so`, `data\flutter_assets\**`, and any `native_assets`) using WiX v4 `<Files Include="build\windows\x64\runner\Release\**" />` (or `heat.exe` / generated `.wxs`) so the installed `.msi` launches cleanly on a fresh Windows PC.
  - Keep a Start Menu shortcut and clean uninstall/upgrade (`UpgradeCode` already defined).

### Step 7: Build Release Artifacts (`.apk`, macOS `.dmg`/`.app`, Windows `.msi`)

Every release build **must** pass `--dart-define-from-file=.env.local` (or individual `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...` flags in CI).

1. **macOS (local on this Mac with Xcode 27.3):**
   ```bash
   cd /Users/dipanjanbaidya/d/MANTHEONUM/mantheonum
   flutter build macos --release --dart-define-from-file=.env.local
   bash packaging/macos/build_dmg.sh
   ```
   - Expected outputs:
     - `mantheonum/build/macos/Build/Products/Release/mantheonum.app`
     - `mantheonum/build/macos/MANTHEONUM.dmg`
   - Smoke-test launch on macOS: verify dark theme renders, Supabase auth/sync connects over HTTPS (sandbox entitlement works), and offline mode persists across restarts.

2. **Android `.apk` (local after installing Android SDK, or via GitHub Actions `ubuntu-latest`):**
   ```bash
   cd /Users/dipanjanbaidya/d/MANTHEONUM/mantheonum
   flutter build apk --release --dart-define-from-file=.env.local
   # Optional smaller ABIs:
   flutter build apk --split-per-abi --release --dart-define-from-file=.env.local
   ```
   - Expected output: `mantheonum/build/app/outputs/flutter-apk/app-release.apk` (and split APKs if run).

3. **Windows `.msi` (via Windows host or GitHub Actions `windows-latest`):**
   ```powershell
   cd mantheonum
   flutter build windows --release --dart-define-from-file=.env.local
   wix build packaging\windows\mantheonum.wxs -arch x64 -o build\windows\MANTHEONUM-0.1.0-x64.msi
   ```
   - Verify the installed `.msi` contains `mantheonum.exe`, `flutter_windows.dll`, plugin DLLs, and `data/` (`icudtl.dat`, `app.so`, `flutter_assets/`).

4. **Create Automated Multi-Platform CI/CD Workflow:**
   - Add `/Users/dipanjanbaidya/d/MANTHEONUM/.github/workflows/release.yml` with 3 parallel jobs triggered on `workflow_dispatch` and version tags (`v*`):
     - `build-android` (`ubuntu-latest`): Java 17 + Flutter `3.50.4` → generates `.env.local` from GitHub Secrets (`SUPABASE_URL`, `SUPABASE_ANON_KEY`) → builds `app-release.apk` → uploads artifact (and optionally attaches to GitHub Release on tag).
     - `build-macos` (`macos-latest`): Flutter `3.50.4` → builds `mantheonum.app` + `MANTHEONUM.dmg` via `packaging/macos/build_dmg.sh` → uploads artifact.
     - `build-windows` (`windows-latest`): Flutter `3.50.4` + WiX Toolset v4 (`dotnet tool install --global wix`) → builds Windows release + `MANTHEONUM-0.1.0-x64.msi` from updated `packaging/windows/mantheonum.wxs` → uploads artifact.
   - Note: Configure `SUPABASE_URL` and `SUPABASE_ANON_KEY` as **GitHub Repository Secrets** (never hardcode them in YAML).

### Step 8: Verification & Tests
1. Run inside `/Users/dipanjanbaidya/d/MANTHEONUM/mantheonum`:
   - `flutter analyze` (0 errors)
   - `flutter test` (all unit + widget tests passing, including auth gate / outbox / conflict / streak tests)
2. Validate XML & shell scripts:
   - `xmllint --noout mantheonum/packaging/windows/mantheonum.wxs`
   - `bash -n mantheonum/packaging/macos/build_dmg.sh`
3. Verify no secrets are staged:
   - Inspect `git diff --staged` and `git status` — confirm `SUPABASE_AUTHS.md`, `mantheonum/.env.local`, `android/key.properties`, `*.jks`, `*.keystore`, and any `ghp_` token are **absent**.
4. Update `/Users/dipanjanbaidya/d/MANTHEONUM/README.md` with actual v1 build status, verified artifact paths, and CI download instructions.

### Step 9: Commit & Push to GitHub Safely
1. Stage only source code, tests, docs, CI workflow, and packaging/platform runner changes (never secrets or build output artifacts).
2. Commit with a clear message describing the v1 native build, auth/sync/notifications wiring, and packaging workflow.
3. Push to `https://github.com/xom669/MANTHEONUM.git` (`main`) using **one-time** credentials (username `xom669` and the user's one-time PAT supplied via environment/prompt — **do NOT embed the token in `.git/config` or shell history**).
4. Remind the user to **revoke/rotate** the one-time GitHub token immediately after the push completes (since it was previously shared in chat).

---

## 3. Definition of Done

- [ ] `SUPABASE_AUTHS.md` gitignored; `mantheonum/.env.local` created locally with `SUPABASE_URL` + `SUPABASE_ANON_KEY`.
- [ ] `0001_initial_schema.sql` applied and verified on live Supabase project (`fusfubwmfboxrcacjxhi`).
- [ ] `test/widget_test.dart` fixed; `flutter analyze` and `flutter test` pass cleanly.
- [ ] Auth gate (`AuthScreen` with Sign In / Sign Up / Password Reset), `flutter_secure_storage`, reactive user scoping, and Sign Out warning implemented.
- [ ] Auto-sync verified on writes with debounced block editing; Realtime pull tested.
- [ ] macOS entitlements (`network.client`, `files.user-selected.read-write`), Android manifest/permissions/share-intent/desugaring, and WiX v4 `mantheonum.wxs` full-directory bundling fixed.
- [ ] macOS `.dmg` built and launch-verified locally; `.github/workflows/release.yml` produces **Android `.apk`**, **macOS `.dmg`**, and **Windows `.msi`** artifacts cleanly.
- [ ] Changes pushed cleanly to `xom669/MANTHEONUM` (`main`) with zero leaked secrets or tokens.
