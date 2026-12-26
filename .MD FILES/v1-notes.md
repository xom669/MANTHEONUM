# MANTHEONUM — v1 Requirements & Notes

Captured from planning discussion (2026-12-25).

## Goals
- Prototyping is largely complete; moving to build **v1** across **macOS**, **Windows**, and **Android**.

## Notes & Requirements

### 1. Authentication & Accounts
- Each user has an account entry in the database (e.g., "User 1" with email and password; possibly a username as well).
- Login flow using **email (or username) + password**.
- On login, fetch that user's data from the database onto the current device (and keep it synced across macOS, Windows, and Android).
- **Confirmed backend — Supabase (matches existing schema):**
  - Use **Supabase Auth** (`auth.users`) instead of a custom password table — handles hashing, sessions/refresh tokens, and password resets securely.
  - All 7 synced tables in [0001_initial_schema.sql](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/supabase/migrations/0001_initial_schema.sql) already reference `auth.users(id)` and enforce RLS (`user_id = auth.uid()`).
  - After sign-in, `SyncEngine` pulls rows incrementally using `server_seq` into local Drift SQLite (and on a fresh device, starts from `server_seq = 0` to fetch all user data).
  - If **username** login is desired later, add a `profiles` table mapping unique `username -> email/user_id` with a narrow lookup RPC; otherwise stick to **email + password** for v1.
- **Proposed Auth Architecture (Flutter + Drift + Supabase):**
  1. **Identity & credentials:** Supabase Auth (`auth.users`) handles password hashing, sign-up, sign-in, and password reset; client only ships `SUPABASE_URL` and public `SUPABASE_ANON_KEY` via `--dart-define`.
  2. **Session storage:** Short-lived JWT + refresh token stored per device using `flutter_secure_storage` (macOS Keychain, Windows Credential Locker, Android Keystore), with offline launch allowed from cached Drift SQLite.
  3. **Authorization & isolation:** JWT attached to every request; Postgres RLS enforces `user_id = auth.uid()` on all 7 tables and Storage paths (`{user_id}/{item_id}/{filename}`).
  4. **Login -> data fetch:** On first login on a device, `SyncEngine` pulls from `server_seq = 0` into local Drift SQLite; subsequent changes go through local outbox push, incremental `server_seq` pull, and Realtime signals.
  5. **Sign-out / user switch:** Warn if outbox has unsynced items, revoke session, and clear/scope local SQLite by `user_id` so cached rows never leak between users.
  6. **Current scaffold gap:** `lib/main.dart` currently opens `AdaptiveShell()` without an auth gate/UI, and `flutter_secure_storage` is not yet in `pubspec.yaml`.

### 2. Automatic Notion-Style Real-Time Sync
- Every user change (creating/editing a note, creating/updating a task, etc.) should automatically sync to Supabase as soon as the action completes — no manual "Save/Sync" button needed.
- **Already built into [sync_engine.dart](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/data/sync/sync_engine.dart):**
  - Local write + outbox entry commit atomically via `AppDatabase.runWithOutbox()`.
  - `onLocalMutation()` immediately calls `syncNow()` when online (queues safely offline and flushes on reconnect).
  - Supabase Realtime emits change signals that trigger a 250 ms-debounced pull on other logged-in devices.
- **Implementation detail to verify for v1:** Ensure every repository calls `onLocalMutation()` after writes, and add a short debounce (e.g., on pause/blur) for continuous note-block typing so keystrokes don't spam RPC calls.

### 3. Cross-Platform Notification System
- Want notifications across **Android (phone)**, **macOS**, and **Windows** (packages `flutter_local_notifications` and `timezone` are already in [pubspec.yaml](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/pubspec.yaml)).
- **Android:** Local scheduled reminders with **Done / Snooze +15m / Skip** actions; request notification & exact-alarm permissions; reschedule after reboot; Settings hint for battery optimization exemption.
- **macOS:** Local notifications with permission prompt; menu bar & optional start-at-login support.
- **Windows:** Scheduled toast notifications; system tray & optional start-at-login support.
- **Sync behavior & caveat:** Each device schedules local notifications from its synced SQLite tasks. If you complete a task on one device while another hasn't synced yet, the unsynced device can still ring. Instant cross-device cancellation/push alerts would require remote push (e.g., FCM/APNs via Supabase Edge Functions).

### 4. Packaging & Release (Templates Already in `mantheonum/packaging/`)
All release builds must pass Supabase public env vars (`--dart-define-from-file=.env.local`).
- **macOS (`.dmg`):** Uses [build_dmg.sh](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/packaging/macos/build_dmg.sh) after `flutter build macos --release` → outputs `build/macos/MANTHEONUM.dmg`.
  - Requires **Xcode** on macOS.
  - Sharing without Gatekeeper warnings needs an **Apple Developer account** for code signing + notarization.
- **Windows (`.msix` or `.msi`):**
  - Option A (easier, already configured in [pubspec.yaml](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/pubspec.yaml)): `dart run msix:create`.
  - Option B (classic installer): WiX v4 template in [mantheonum.wxs](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/packaging/windows/mantheonum.wxs) — note it currently only lists `mantheonum.exe` and `flutter_windows.dll`, so the `data/` directory and plugin DLLs need to be included before release.
  - Requires building on **Windows** (with Visual Studio C++ tools) or a Windows GitHub Actions runner.
- **Android (`.apk` / `.aab`):**
  - Signing template at [key.properties.example](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/packaging/android/key.properties.example) → copy to gitignored `android/key.properties` with a release keystore, then run `flutter build apk --release` (or `--split-per-abi` / `appbundle` for Play Store).
  - Requires **Android SDK**.
- **Docker / Kubernetes:** **Not needed** for v1 packaging or backend.
  - Native `.dmg` (Xcode on macOS) and `.msix`/`.msi` (VS C++ on Windows) require native OS runners, not Linux containers.
  - Hosted **Supabase** eliminates custom server containers; Docker is only used optionally for local Supabase CLI dev (`supabase start`) or Linux Android CI, and Kubernetes would be overkill.
  - Recommended CI/CD instead: **GitHub Actions** (`macos-latest`, `windows-latest`, `ubuntu-latest`) to build all three artifacts automatically.

## Open Questions
- Confirm whether **username** login is needed in addition to **email + password** (if so, decide how usernames map to auth accounts, e.g., unique username column looked up before Supabase Auth sign-in).
- Note: store password credentials through a proper auth system (like Supabase Auth / hashed passwords), never as plain text in a database row.
- Confirm whether **local scheduled notifications** are enough for v1 or if **remote push notifications** (for instant cross-device cancellation/alerts) should also be in v1.
- Confirm whether **Windows MSIX vs MSI** / **Android sideload APK vs Play Store** are targeted for v1.
