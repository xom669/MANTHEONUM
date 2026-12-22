# MANTHEONUM

A personal, offline-first workspace for **daily tasks**, **timed reminders**, and **saved knowledge** (links, notes, and files) designed for Windows, macOS, and Android.

---

## Current Progress & Build Level

**Current Milestone: Interactive Web Prototype Complete (Pre-Flutter Stage)**

Because the Flutter / Dart SDK is not yet installed on this development machine, MANTHEONUM has been built first as a **full interactive, local-first React + Vite prototype** (`prototype/`) that implements the v1 data model, schedule rules, design system, and UI flows so everything can be tested in a browser before starting the native Flutter build.

| Stage | Status | Details |
|---|---|---|
| **1. Specs & Visual Reference** | Done | Product scope, design tokens, offline-first architecture, Postgres/SQLite schema, and Stitch desktop/mobile UI mockups. |
| **2. Interactive Web Prototype** | Done | Runnable desktop + mobile-preview web app in `prototype/` with real local persistence, outbox queue simulation, unit tests, and Notion/Mindstone-style collapsible folder tree. |
| **3. Native Flutter + Supabase App** | Not Started | 6-phase native build for Windows, macOS, and Android (Drift SQLite + Riverpod + Supabase) defined in `.MD FILES/prompt.md`. |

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

---

## Verification Status

All checks below have been run on the current prototype codebase (`prototype/`):
- **Unit tests**: `node --test tests/engine.test.mjs` — **9/9 tests passing** (schedule bounds, soft deletes, stopping daily tasks, streak rules, deterministic log IDs, snooze reminders, weekly momentum, YouTube/Instagram capture & outbox sync, folder cycle prevention, and item+block duplication).
- **Linter**: `npm run lint` (`oxlint`) — **0 warnings, 0 errors**.
- **Production build**: `npm run build` (`vite build`) — **succeeded**.
- **Live browser verification**: Tested in browser across Desktop Today bento, Folders 3-pane hierarchical tree (`PRIVATE`, `FAVORITES`, nested creation, collapse/expand), Mobile Preview (no horizontal overflow), and Mobile Share Sheet with **0 console errors**.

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

## Next Steps (Native App Roadmap)

Follow `.MD FILES/prompt.md` when ready to build the native cross-platform app:
1. Install **Flutter SDK**, **Visual Studio Desktop C++ tools** (Windows), and **Android Studio / Android SDK**.
2. **Phase 1**: Flutter skeleton, bundled fonts (`Archivo Narrow`, `Commissioner`, `Red Hat Mono`), theme, and adaptive navigation (Windows + Android).
3. **Phase 2**: Offline tasks (`once`, `range`, `daily`), Drift SQLite tables, Today screen, and streaks.
4. **Phase 3**: Local scheduled notifications with Done / Snooze / Skip actions while closed.
5. **Phase 4**: Nested folders, block editor, Android share intent filter, and Windows/macOS global capture hotkey.
6. **Phase 5**: Supabase Auth, Postgres migrations, Row-Level Security (`user_id = auth.uid()`), Storage bucket (`25 MB` cap), and outbox push/pull sync.
7. **Phase 6**: Global search, settings, JSON export, and release packaging (APK, Windows MSIX/installer, macOS DMG).
