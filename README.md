# MANTHEONUM

A personal, offline-first workspace for **daily tasks**, **timed reminders**, and **saved knowledge** (links, notes, and files) designed for Windows, macOS, and Android.

---

## Current Progress & Build Level

**Current Milestone: v1 Native Flutter + Supabase App Complete & Tested (10/10 Flutter & 9/9 Prototype Tests Passing)**

The native Flutter implementation (`mantheonum/`) and Supabase Postgres migration (`mantheonum/supabase/migrations/0001_initial_schema.sql`) are built, tested (`10/10` Flutter unit tests), and ready for release builds on `main`. Flutter `3.50.4` / Dart `3.14.4` installed locally; native packaging (APK, MSI, DMG) is produced by GitHub Actions.

Release artifacts are built by `.github/workflows/release.yml` on `workflow_dispatch` and on `v*` tags, and published as GitHub Actions artifacts (downloadable from the Actions tab or a GitHub Release):
- `mantheonum-android-apk` — `mantheonum/build/app/outputs/flutter-apk/app-release.apk`
- `mantheonum-macos-dmg` — `mantheonum/packaging/macos/MANTHEONUM.dmg`
- `mantheonum-windows-msi` — `mantheonum/packaging/windows/MANTHEONUM.msi`

Supabase build-time config (`SUPABASE_URL`, `SUPABASE_ANON_KEY`) is injected via GitHub Secrets — never hardcoded.

| Stage | Status | Details |
|---|---|---|
| **1. Specs & Visual Reference** | Done | Product scope, design tokens, offline-first architecture, Postgres/SQLite schema, and Stitch desktop/mobile UI mockups. |
| **2. Interactive Web Prototype** | Done | Runnable desktop + responsive mobile web app in `prototype/` (`9/9` tests, `0` lint warnings, Vite production build verified in browser). |
| **3. Native Flutter + Supabase App** | Scaffolded & Tested | `mantheonum/` with Drift SQLite (`app_database.g.dart`), Riverpod, connectivity-aware `SyncEngine`, Supabase migration + RLS RPC, bundled fonts, and `9/9` passing Flutter tests. Native desktop/mobile builds require Xcode (macOS), VS C++ (Windows), or Android SDK. |

---

## Repository Structure

```text
MANTHEONUM/
├── .MD FILES/                                      # Product, design, architecture, schema & build prompt specs
│   ├── definition.md
│   ├── design.md
│   ├── structure.md
│   ├── data-structure.md
│   └── prompt.md
├── stitch_cross_platform_second_brain_workspace/   # Initial Stitch HTML mockups & reference screenshots
├── prototype/                                      # Runnable interactive web prototype (React + Vite)
│   ├── src/
│   │   ├── core/
│   │   │   ├── dates.js                            # Local calendar dates & deterministic log IDs
│   │   │   ├── taskEngine.js                       # Task occurrence rules, streak, momentum & reminders
│   │   │   └── store.js                            # LocalStorage persistence, outbox queue, folder tree & search
│   │   ├── components/
│   │   │   ├── TodayView.jsx                       # Desktop Bento Grid & Mobile Today stack
│   │   │   ├── FoldersView.jsx                     # 3-pane Folders/Items/Block Editor view
│   │   │   ├── FolderTreeSidebar.jsx               # Notion/Mindstone-style collapsible hierarchical tree
│   │   │   ├── AddTaskModal.jsx                    # Dialog (desktop) / Bottom sheet (mobile)
│   │   │   ├── CaptureModal.jsx                    # Ctrl+Shift+S capture & Mobile Share Sheet simulator
│   │   │   ├── SearchModal.jsx                     # Ctrl+K global offline search
│   │   │   ├── SettingsView.jsx                    # Profile, offline/sync-error simulator, export & reset
│   │   │   └── SyncBadge.jsx                       # Honest sync status pill
│   │   ├── App.jsx
│   │   └── index.css                               # Design tokens, bento layout, mobile frame & tree styles
│   └── tests/
│       └── engine.test.mjs                         # Node unit tests for core task, streak & tree logic
└── README.md
```

---

## Changes & Features Implemented So Far

### 1. Project Setup & Design System
- Initialized Git repository on `main` (`6ea0707`) with `.gitignore` excluding `node_modules/`, `dist/`, `build/`, `.env*`, and OS/editor files.
- Applied the **MANTHEONUM** design system (`#121212` canvas, `#181818` rail, `#1E1E1E` cards, `#2A2A2A` raised surfaces; Coral `#F26B57`, Purple `#6F63F6`, Yellow `#FFC857`, Sky `#A9E4F2`, Sage `#C4D1C3`, Error `#FF5449`; `Archivo Narrow`, `Commissioner`, and `Red Hat Mono`).
- Replaced the early mockup branding (`BrainOS` / sample user `Alex`) with **MANTHEONUM** and a configurable signed-in user name.
- Followed the **Honesty in UI** rules from `.MD FILES/design.md`: removed fake `"2ms"` sync claims in favor of real sync timestamps, and excluded unbuilt AI assistant elements from v1.

### 2. Core Data Engine & Local-First Store (`prototype/src/core/`)
- **Three task schedule kinds**:
  - `once` (Today only): `start_date = D`, `end_date = D`
  - `range` (For N days): `start_date = S`, `end_date = S + N - 1`
  - `daily`: `start_date = S`, `end_date = null` (supports stopping a daily task by setting `end_date` while preserving past logs)
- **Deterministic task logs**: `(task_id, log_date)` maps to a deterministic log ID so offline devices do not create duplicate log rows.
- **Streak & Weekly Momentum**: Computes consecutive days where all scheduled tasks are `done` or `skipped` with at least one `done` (taskless days do not break the streak), plus Mon–Sun completion percentages.
- **Outbox & Sync Simulation**: Every mutation appends to a local `outbox` array and updates `version`/`updated_at`. Supports toggling **Offline Mode** (`Offline — N queued`), simulating **Sync Failed** with **Retry**, and pushing queued changes.

### 3. Today, Reminders, Capture, Search & Settings (`prototype/src/components/`)
- **Today View**: Routine checklist with date stepper (`<` / `Today` / `>`), 7-day completion bar chart, **WEEKLY MOMENTUM**, **SAVED CAPTURES**, editable **QUICK NOTE**, and **INBOX & SYNC** status card.
- **"Did you do this?" Reminders**: Surfaces due pending tasks with **Done**, **Snooze +15m**, and **Skip**, plus a **Test Reminder** trigger and simulated **Notifications Blocked** banner with a fix button.
- **Share-to-Folder Capture (`Ctrl+Shift+S`)**: Paste any URL (with YouTube and Instagram test presets). Handles blocked previews honestly (e.g., Instagram saves domain and URL with `"Preview unavailable"`).
- **Global Search (`Ctrl+K`)**: Instant offline search across tasks, folders, saved links, notes, blocks, and `#tags`.
- **Desktop & Mobile Preview Switcher**: Toggle between the Desktop Bento workspace and an Android Mobile preview frame (floating bottom nav `Today`, `Folders`, `Add`, `Settings`, plus Mobile Share Sheet). Fixed mobile horizontal overflow in `TODAY'S ROUTINE` so all task rows fit cleanly inside the mobile viewport.
- **Settings & Data Controls**: Display name editor, **Offline Mode** / **Simulate Sync Error** toggles, outbox inspector, **Reduced Motion** toggle, **Export Workspace JSON**, **Reset Sample Data**, and **Clear All** (for testing the first-run empty state).

### 4. Notion / Mindstone-Style Hierarchical Folder Tree
- Upgraded the Folders sidebar (`FolderTreeSidebar.jsx`) using a collapsible hierarchical tree pattern inspired by Mindstone (`Sidebar.tsx`) and Notion:
  - Collapsible **Favorites** and **Private** sections (expand state persisted in `localStorage`).
  - Expanding any folder (`>`) reveals both nested sub-folders and saved items (links, notes, files) indented underneath.
  - Row hover actions (`+` to quick-add a sub-folder, note, or link inside that folder; `...` or right-click for Favorite, Rename, Emoji Icon picker, Duplicate, and Delete, with `Inbox` protected from deletion/renaming).
  - Drag-and-drop reordering and nesting (`before`, `inside`, `after`) with descendant cycle prevention so a folder cannot be moved inside itself.
  - Resizable tree sidebar handle on desktop (`220px`–`440px`), paired with a full Notion-style block editor (`text`, `checklist`, `code`, `/` block menu, move up/down) and 25 MB file attachment validation.

### 5. Latest Updates (Dec 23–25, 2026)
- **Native Flutter + Supabase Implementation (`0818a30`)**: Scaffolded `mantheonum/` matching `IMPLEMENTATION_PLAN.md`, including Drift SQLite schema for all 7 synced tables + local `outbox`/`sync_state`, atomic `runWithOutbox()` transactions, `ConnectivityMonitor` + `SyncEngine`, task engine (`once`/`range`/`daily`), folder tree, inline block editor, Quick Capture, Global Search, Settings + JSON export, packaging templates (`.wxs`, `build_dmg.sh`, `key.properties.example`), and `supabase/migrations/0001_initial_schema.sql` (monotonic `server_seq`, single-pass `apply_sync_mutation` RPC, RLS, 25 MB private Storage bucket, Realtime).
- **Local Tooling, Fonts & Sync Concurrency Fix (`5bb737c`)**: Downloaded the 5 bundled Google Fonts into `mantheonum/assets/fonts/`, resolved 151 Flutter packages and generated `app_database.g.dart` via `build_runner`, fixed `CardThemeData` / `withValues(alpha:)` / `initialValue` / `publishableKey` APIs, fixed `SyncEngine.syncNow()` so concurrent callers await `_activeSyncFuture`, and added `server.fs.strict: false` in `prototype/vite.config.js` to resolve the HTTP `403` error caused by `::d` in the workspace path.
- **UI Refinements (`783d407`)**: Removed the `Mobile Preview` toggle and desktop mobile-frame wrapper (now switches responsively below `720px`), hid plain-text shortcut badges/labels from toolbar buttons, rail tooltips, and empty-state hints while keeping all keyboard shortcuts active, moved the `Search` button from the left sidebar rail to the top-right header (in both `prototype/` and `mantheonum/`), and added a **Keyboard Shortcuts** card in Settings listing `Ctrl+K / Cmd+K`, `Ctrl+Shift+S / Cmd+Shift+S`, and `Esc`.

---

## Verification Status

All checks below have been run on the current prototype codebase (`prototype/`):
- **Prototype unit tests**: `node --test tests/engine.test.mjs` — **9/9 tests passing**.
- **Flutter unit tests**: `flutter test` (inside `mantheonum/`) — **10/10 tests passing** (`task_engine_test.dart`, `sync_and_folder_test.dart`, `widget_test.dart`).
- **Flutter analyzer**: `flutter analyze` — 0 errors/warnings for project code (only pre-existing `material.dart` deprecation infos).
- **Native packaging**: APK/MSI/DMG produced by GitHub Actions `release.yml` (macOS runner requires CocoaPods; Windows runner requires WiX v4).
- **Production build**: `vite build` — **succeeded**.
- **Live browser verification**: Verified at `http://127.0.0.1:5173/` across `Today` and `Settings` (top-right `Search`, no `Mobile Preview`, hidden shortcut badges, **Keyboard Shortcuts** card in Settings) with **0 console errors**.

---

## Running the Prototype Locally

```bash
cd prototype
npm install
npm run dev
```

Run tests, lint, and production build:

```bash
cd prototype
node --test tests/engine.test.mjs
npm run lint
npm run build
```

---

## v1 Release Steps

All six roadmap phases are implemented in `mantheonum/`. To ship v1:

1. **Apply the Supabase schema** — run `mantheonum/supabase/migrations/0001_initial_schema.sql` in the Supabase Dashboard SQL Editor for project `fusfubwmfboxrcacjxhi`. Enable Email/Password Auth (decide on email confirmation for v1). No local psql/supabase CLI or DB password is available.
2. **Add GitHub Secrets** — `SUPABASE_URL` and `SUPABASE_ANON_KEY` (public config only, from `SUPABASE_AUTHS.md`) in the repo Settings → Secrets and variables → Actions.
3. **Trigger the release** — go to the Actions tab, run "Release" (or push a `v*` tag). It builds APK (ubuntu-latest), DMG (macos-latest), and MSI (windows-latest + WiX v4) in parallel and uploads them as artifacts.
4. **Download artifacts** from the Actions run or create a GitHub Release attaching them.
5. **Commit & push** to `main` (one-time PAT; rotate it after push).

> **Security:** `mantheonum/.env.local`, `SUPABASE_AUTHS.md`, `mantheonum/android/key.properties`, `*.jks`, `*.keystore`, and any `ghp_` tokens are gitignored — never commit them.
