# MANTHEONUM — Implementation To Be Done (2026-12-25)

Consolidated requirements and implementation checklist from the v1 planning session on **2026-12-25**.

> **Scope note:** Code signing / software certificate authoring was explicitly dropped from this list.

---

## Target
Move from completed web prototyping into **v1** native apps across **macOS**, **Windows**, and **Android**, building on the existing Flutter + Drift SQLite + Supabase scaffold in `mantheonum/`.

---

## 1. Authentication & User Accounts (Supabase Auth)
- [ ] **Account creation & sign-in:** Use **Supabase Auth** (`auth.users`) with email + password (`signUp` / `signInWithPassword`) — no custom plain-text password table.
- [ ] **Optional username login:** Confirm whether username sign-in is needed alongside email; if so, add a `profiles` table mapping unique `username` → email/user ID via a narrow lookup RPC.
- [ ] **Auth gate & UI:** Update [main.dart](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/main.dart) (currently launches straight into `AdaptiveShell()`) to show a login / sign-up screen when unauthenticated (while allowing offline launch from cached session + Drift SQLite).
- [ ] **Secure session persistence:** Add `flutter_secure_storage` to [pubspec.yaml](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/pubspec.yaml) and wire it as Supabase's local storage (macOS Keychain, Windows Credential Locker, Android Keystore).
- [ ] **Login → data fetch:** On first login on a device, run `SyncEngine` from `server_seq = 0` to pull only that user's rows (enforced by RLS `user_id = auth.uid()` in [0001_initial_schema.sql](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/supabase/migrations/0001_initial_schema.sql)) into local Drift SQLite.
- [ ] **Sign-out & user switching:** Warn if the local outbox has unsynced edits, clear the session, and wipe or scope local SQLite by `user_id` so data never leaks between users on a shared device.
- [ ] **Config:** Ship only `SUPABASE_URL` and public `SUPABASE_ANON_KEY` via `--dart-define-from-file=.env.local` (never `service_role`).

---

## 2. Automatic Notion-Style Real-Time Sync
- [ ] **Verify immediate push on every write:** Confirm all repositories commit via `AppDatabase.runWithOutbox()` and call `SyncEngine.onLocalMutation()` in [sync_engine.dart](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/lib/data/sync/sync_engine.dart) so creating/updating tasks, notes, folders, and captures pushes immediately when online (and queues safely when offline, flushing on reconnect).
- [ ] **Debounce continuous typing:** Add a short debounce (e.g., on pause/blur) for note-block edits so keystrokes don't spam RPC calls while still syncing automatically once typing finishes.
- [ ] **Realtime pull across devices:** Verify Supabase Realtime change signals trigger the debounced `server_seq` pull so macOS, Windows, and Android stay aligned.

---

## 3. Cross-Platform Notification System
Build on `flutter_local_notifications` and `timezone` (already in [pubspec.yaml](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/pubspec.yaml)):
- [ ] **Android:** Local scheduled reminders with **Done / Snooze +15m / Skip** actions; request notification & exact-alarm permissions; reschedule after device reboot; add a battery-optimization tip in Settings.
- [ ] **macOS:** Local notifications with permission prompt, menu bar support, and optional start-at-login.
- [ ] **Windows:** Scheduled toast notifications, system tray support, and optional start-at-login.
- [ ] **Open decision:** Confirm whether local scheduled reminders are enough for v1, or if remote push (e.g., FCM/APNs via Supabase Edge Functions for instant cross-device cancellation) should also be added to v1.

---

## 4. Packaging & Distribution (Native Builds — No Docker / Kubernetes)
Remember every release build requires `--dart-define-from-file=.env.local`.
- [ ] **macOS (`.dmg`):** Run `flutter build macos --release` and package with [build_dmg.sh](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/packaging/macos/build_dmg.sh) (requires Xcode on macOS).
- [ ] **Windows (`.msix` or `.msi`):** Build on Windows (with VS C++ tools) using either `dart run msix:create` ([pubspec.yaml](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/pubspec.yaml)) or WiX v4 [mantheonum.wxs](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/packaging/windows/mantheonum.wxs).
  - If using `.msi`, update `mantheonum.wxs` to include the `data/` folder and plugin DLLs (currently only lists `mantheonum.exe` and `flutter_windows.dll`).
- [ ] **Android (`.apk` / `.aab`):** Configure gitignored `android/key.properties` from [key.properties.example](file:///Users/dipanjanbaidya/d/MANTHEONUM/mantheonum/packaging/android/key.properties.example) and run `flutter build apk --release` (or `--split-per-abi` / `appbundle`).
- [ ] **No Docker / Kubernetes needed for v1:** Native OS builds + hosted Supabase don't require containers. Optionally set up **GitHub Actions** (`macos-latest`, `windows-latest`, `ubuntu-latest`) for automated release artifacts.

---

## Open Decisions Before Starting Implementation
1. Is **username login** needed alongside email + password in v1?
2. Are **local scheduled notifications** sufficient for v1, or do we also want remote push for instant cross-device cancellation?
3. For Windows packaging, prefer **MSIX** (`dart run msix:create`) or classic **MSI** (WiX v4)?
