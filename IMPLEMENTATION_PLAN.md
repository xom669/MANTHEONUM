# MANTHEONUM — Implementation Plan

> **Current Status:** Interactive Web Prototype Complete (`prototype/`) & Native Flutter + Supabase Scaffold Complete (`mantheonum/`, pending Flutter SDK for codegen/analyze/test/native builds)  
> **Target Native Platforms:** Windows, macOS, and Android (from one codebase)

---

## 1. Product Goal & v1 Scope

MANTHEONUM is a personal productivity and second-brain workspace combining **daily tasks**, **timed OS reminders**, and **hierarchical folders** holding **links, block-based notes, and files**, synced in near real time across all signed-in devices.

### Core v1 Features
1. **Tasks (3 Schedule Kinds)**
   - **Today only (`once`)**: `start_date = D`, `end_date = D`.
   - **For N days (`range`)**: `start_date = S`, `end_date = S + N - 1`.
   - **Daily (`daily`)**: `start_date = S`, `end_date = null` (stopping sets `end_date` while preserving past logs).
   - Occurrences are computed dynamically (`start_date <= D` and `end_date IS NULL OR D <= end_date`); `task_logs` rows are created only on actions (`done`, `skipped`, or `snoozed_until` while `pending`).
   - **Streaks & Weekly Momentum**: Consecutive days with all scheduled tasks `done` or `skipped` and at least one `done` (taskless days do not break the streak).
2. **Timed Reminders ("Did you do this?")**
   - Fires at `remind_time` even when the app is closed, with quick actions **Done**, **Snooze (+15m)**, and **Skip**.
3. **Hierarchical Folders & Block-Based Notes**
   - Collapsible **Favorites** and **Private** Notion/Mindstone-style tree sidebar (`>`, hover `+` to add sub-folder/note/link, `...` menu for Favorite/Rename/Emoji Icon/Duplicate/Delete, drag-and-drop nesting with cycle prevention, default protected `Inbox`).
   - **Notes**: Inline block editor supporting `text`, `checklist`, and `code` blocks (`/` insert menu, reorder, delete), plus a dedicated **Add Note** flow in Quick Capture, Today, and Folders.
   - **Links & Files**: Capture URLs with domain/source detection and graceful preview-unavailable fallback (e.g., Instagram); attach files up to **25 MB**.
4. **Fast Capture & Search**
   - **Android**: Native Share Sheet target (`<= 2` taps to save to a folder).
   - **Windows / macOS**: Global hotkey (`Ctrl+Shift+S` / `Cmd+Shift+S`) and paste capture.
   - **Search (`Ctrl+K` / `Cmd+K`)**: Instant local search across tasks, folders, links, notes, blocks, and `#tags`.
5. **Cloud Sync (Notion-Style Parity + Offline Safety)**
   - Local writes commit immediately so UI never blocks, push immediately via ordered `outbox` when online, and pull live updates across devices via **Supabase Realtime** + `server_seq`.

### Post-v1 (Deferred)
- AI assistant (auto-tagging, summaries, evening planning)
- Kanban / Table / Calendar database views
- Team collaboration / shared workspaces
- Folder PIN lock

---

## 2. Language & Technology Stack

| Layer | Choice | Language | Why |
|---|---|---|---|
| **Cross-Platform App (Windows, macOS, Android)** | **Flutter** | **Dart** | One codebase compiled to native desktop and mobile binaries with consistent dark bento UI. |
| **State Management** | **Riverpod** | **Dart** | Predictable, testable reactive state over local repositories. |
| **Local Database & Outbox** | **SQLite via Drift** | **Dart / SQL** | Offline-first local persistence; UI always reads/writes locally first. |
| **Cloud Backend & Live Sync** | **Supabase** (Auth, Postgres, Storage, Realtime) | **SQL / TypeScript (Edge if needed)** | Managed auth, Row-Level Security, 25 MB file storage, and real-time sync triggers. |
| **Windows Native Bridges** | Win32 / Flutter plugins | **Dart + C++ (runner)** | Global hotkey, system tray, scheduled toast notifications, start-at-login. |
| **macOS Native Bridges** | Cocoa / Flutter plugins | **Dart + Swift** | Menu bar item, global hotkey, `UNUserNotificationCenter` notifications. |
| **Android Native Bridges** | Android SDK / Intent filters | **Dart + Kotlin** | OS Share Sheet target, exact alarms, reboot notification rescheduling. |
| **Existing Web Prototype** | **React 19 + Vite 8** | **JavaScript (ES Modules) + CSS** | Runnable validation prototype already built in `prototype/`. |

---

## 3. Cloud Sync Architecture (Live Parity + Local-First)

1. **Local Transaction + Outbox**: Every create/update/delete writes the entity row (`tasks`, `task_logs`, `folders`, `items`, `blocks`, `tags`, `item_tags`) and appends an `outbox` entry in one local SQLite transaction.
2. **Immediate Push**: While online, the sync worker pushes `outbox` rows in sequence order to Supabase Postgres (`version` + deterministic UUIDv5 log IDs prevent duplicates).
3. **Realtime Pull**: Supabase Realtime broadcasts table changes as a lightweight signal to signed-in devices, which immediately pull all rows with `server_seq > last_server_seq` (also pulled on app launch and resume).
4. **Conflict Resolution**:
   - `task_logs`: Deterministic UUIDv5 from `task_id + log_date` avoids duplicate logs across offline devices.
   - `blocks`: Conflicting note block edits keep both copies so user writing is never lost.
   - Other tables: Server rejects stale `version`; client reconciles and reapplies latest intent.
5. **Security**: Row-Level Security (`user_id = auth.uid()`) on all synced tables; private Storage bucket paths `{user_id}/{item_id}/{filename}`. Only the Supabase public anon key is shipped in the client.

---

## 4. Data Schema Summary

Common columns on every synced table: `id (uuid)`, `user_id (uuid)`, `created_at`, `updated_at`, `deleted_at`, `version (int)`, `server_seq (bigint)`.

| Table | Key Columns |
|---|---|
| `tasks` | `title`, `notes`, `kind` (`once` \| `range` \| `daily`), `start_date`, `end_date`, `remind_time`, `sort_key` |
| `task_logs` | `task_id`, `log_date`, `status` (`pending` \| `done` \| `skipped`), `snoozed_until`, `completed_at` |
| `folders` | `parent_id`, `name`, `color`, `icon`, `favorite`, `is_inbox`, `sort_key` |
| `items` | `folder_id`, `type` (`link` \| `note` \| `file`), `title`, `url`, `source`, `domain`, `preview_status`, `thumbnail_url`, `file_path`, `mime_type`, `size_bytes`, `icon`, `favorite`, `sort_key` |
| `blocks` | `item_id`, `type` (`text` \| `checklist` \| `code`), `content (JSON)`, `sort_key` |
| `tags` / `item_tags` | `name` / `(item_id, tag_id)` |
| `outbox` / `sync_state` (local only) | `(seq, table_name, row_id, operation, payload, attempts)` / `last_server_seq` |

---

## 5. Design System & UI Architecture

- **Theme**: Dark-only v1 (`#121212` surface, `#181818` rail, `#1E1E1E` cards, `#2A2A2A` raised elements).
- **Feature Accents**: Coral `#F26B57` (tasks/streaks/primary CTAs), Purple `#6F63F6` (folders/momentum/capture), Yellow `#FFC857` (due reminders/overdue), Sky `#A9E4F2` (links/active nav), Sage `#C4D1C3` (notes/sync status), Error `#FF5449`.
- **Bundled Fonts**: `Archivo Narrow` Bold uppercase (titles), `Commissioner` 400/600 (body/labels), `Red Hat Mono` 500/600 `tabular-nums` (times/streaks/percentages).
- **Adaptive Layouts**:
  - **Desktop (Windows / macOS)**: Left Icon Rail + Bento Grid Today view + 3-pane Folders view (Collapsible `Favorites`/`Private` Tree | Item List | Detail & Block Editor).
  - **Mobile (Android)**: Single-column Today stack + Floating Bottom Bar (`Today`, `Folders`, `Add`, `Settings`) + 2-step Folders -> Detail + Native Share Sheet.
- **Honest UI States**: First-run empty state, empty folder, `"Offline — N queued"`, `"Syncing..."`, `"Sync failed — Retry"`, link preview unavailable (domain + URL shown), and notifications-blocked banner with fix CTA.

---

## 6. Target Flutter Project Structure

```text
mantheonum/
├── lib/
│   ├── main.dart
│   ├── app/            # router, theme, adaptive desktop/mobile shell
│   ├── core/           # local dates, deterministic UUIDv5, errors
│   ├── data/
│   │   ├── local/      # Drift SQLite tables, migrations, DAOs
│   │   ├── remote/     # Supabase client & realtime listener
│   │   ├── sync/       # ordered outbox push, server_seq pull, conflicts
│   │   └── repositories/
│   ├── features/       # auth, today, tasks, folders, capture, search, settings
│   ├── platform/       # notifications, share intent, global hotkey, tray
│   └── shared/widgets/ # bento cards, pills, block editor, tree sidebar
├── assets/fonts/       # bundled Archivo Narrow, Commissioner, Red Hat Mono
├── supabase/migrations/
└── test/
```

---

## 7. Packaging & Distribution Plan (Windows, macOS, Android)

### Windows — Classic `.msi` (or Modern `.msix`)
1. Build release binary (requires Visual Studio "Desktop development with C++" workload):
   ```powershell
   flutter build windows --release
   ```
   Output folder: `build/windows/x64/runner/Release/`
2. **Option A — Classic `.msi` Installer (WiX Toolset)**:
   - Use **WiX Toolset** (`.wxs` definition) targeting `build/windows/x64/runner/Release/` to bundle the `.exe`, `flutter_windows.dll`, and `data/` directory into a standard Windows `.msi` installer with Start Menu shortcuts and Add/Remove Programs uninstall support.
3. **Option B — Modern `.msix` Package (`msix` Dart package)**:
   - Run `flutter pub add --dev msix`, configure `msix_config` in `pubspec.yaml`, and run `dart run msix:create` to generate a `.msix` installer (test-signed locally or signed with a code-signing certificate for public distribution).

### macOS — Drag-to-Applications `.dmg`
1. Build on macOS (or a macOS GitHub Actions runner):
   ```bash
   flutter build macos --release
   ```
2. Create a drag-and-drop `.dmg` containing `MANTHEONUM.app` and a symlink to `/Applications` (using `create-dmg` or `hdiutil`).
3. *Note:* Public distribution without macOS Gatekeeper warnings requires an Apple Developer account for code-signing and notarization.

### Android — Sideloadable `.apk`
1. Configure release signing keystore (`android/key.properties`).
2. Build APK:
   ```bash
   flutter build apk --release
   # or smaller per-ABI APKs:
   flutter build apk --split-per-abi
   ```
3. Output: `build/app/outputs/flutter-apk/app-release.apk`.

---

## 8. Phased Build Roadmap

| Phase | Scope | Exit Criteria |
|---|---|---|
| **Phase 0 (Done)** | Specs + Stitch mockups + React/Vite prototype (`prototype/`) | 9/9 unit tests, 0 lint warnings, production build, browser verification, pushed to GitHub. |
| **Phase 1 — Skeleton** | Install Flutter SDK + VS C++ + Android SDK; project, bundled fonts, theme, adaptive shell | Code scaffolded in `mantheonum/`; awaiting SDK install + `.ttf` font files + `flutter create .`. |
| **Phase 2 — Offline Tasks** | Drift SQLite tables, `once`/`range`/`daily` schedule engine, Today bento, streaks | Implemented in `lib/data/` + `test/task_engine_test.dart`; run `build_runner` + `flutter test` after SDK install. |
| **Phase 3 — Reminders** | Scheduled OS notifications (`Done` / `Snooze` / `Skip`), reboot & battery guidance | Dart contract + UI banner implemented; native plugin wiring pending runner generation. |
| **Phase 4 — Folders, Notes & Capture** | Collapsible `Favorites`/`Private` tree, block editor, 25 MB files, Android share intent, `Ctrl+Shift+S` hotkey | Tree, block editor, capture sheet, and 25 MB check implemented; native hotkey/share intent hooks documented in `lib/platform/platform_notes.md`. |
| **Phase 5 — Cloud Sync (Supabase)** | Auth, Postgres migrations, RLS, Storage bucket, ordered outbox push + Realtime `server_seq` pull | Migration (`supabase/migrations/0001_initial_schema.sql`), `ConnectivityMonitor`, `SyncEngine`, and `blocks` conflict test implemented. |
| **Phase 6 — Search, Export & Installers** | `Ctrl+K` search, Settings, JSON export, Windows `.msi`/`.msix`, macOS `.dmg`, Android `.apk` | Search modal, Settings, JSON export, and packaging templates (`packaging/`) created; release builds pending SDKs. |
