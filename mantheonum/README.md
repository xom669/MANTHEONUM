# MANTHEONUM — Native Flutter App (`mantheonum/`)

Offline-first cross-platform implementation matching [IMPLEMENTATION_PLAN.md](../IMPLEMENTATION_PLAN.md) for **Windows**, **macOS**, and **Android**.

## What Is Implemented
- **Drift SQLite Local Database** (`lib/data/local/`): All 7 synced tables (`tasks`, `task_logs`, `folders`, `items`, `blocks`, `tags`, `item_tags`) + local-only `outbox` and `sync_state`, atomic `runWithOutbox()` transactions.
- **Connectivity-Aware Cloud Sync Engine** (`lib/data/sync/` & `lib/data/remote/`):
  - `ConnectivityMonitor` triggers immediate push/pull on offline → online reconnect.
  - Serialized ordered `outbox` push with exponential backoff retry.
  - Supabase Realtime signal triggers debounced `server_seq > last_server_seq` pull (also on launch & resume).
  - Conflict resolution: deterministic UUIDv5 `task_logs`, keep-both copies for `blocks`, stale `version` rejection + client rebase for other tables.
- **Supabase Migration** (`supabase/migrations/0001_initial_schema.sql`): Full schema, monotonic `server_seq` trigger, single-pass `apply_sync_mutation` RPC, indexes, strict RLS (`user_id = auth.uid()`), 25 MB private Storage bucket (`{user_id}/{item_id}/{filename}`), and Realtime publication.
- **Adaptive Dark Bento UI** (`lib/app/`, `lib/features/`, `lib/shared/`): Today routine & streaks, due reminders (`Done`/`Snooze +15m`/`Skip`), collapsible `Favorites`/`Private` folder tree with cycle-safe drag-and-drop & protected `Inbox`, block editor (`text`/`checklist`/`code`), Quick Capture (`Ctrl/Cmd+Shift+S`), Global Search (`Ctrl/Cmd+K`), Settings + JSON export.
- **Tests & Packaging Templates** (`test/`, `packaging/`): Unit tests for dates/UUIDv5/URL metadata/cycles/protected Inbox/daily stop/`blocks` conflicts, plus Windows WiX `.wxs`, macOS `build_dmg.sh`, and Android signing example.

## Setup Steps (After Installing Flutter SDK)
1. Download the `.ttf` fonts listed in `assets/fonts/README.md`.
2. Generate platform runner folders and Drift code:
   ```bash
   cd mantheonum
   flutter create . --platforms=windows,macos,android
   flutter pub get
   dart run build_runner build --delete-conflicting-outputs
   ```
3. Run analyzer and tests:
   ```bash
   flutter analyze
   flutter test
   ```
4. Apply the Supabase migration (`supabase/migrations/0001_initial_schema.sql`) in your Supabase project, then launch with public env vars only:
   ```bash
   cp .env.example .env.local
   flutter run --dart-define-from-file=.env.local
   ```

> **Note:** On this development machine, `flutter`, `dart`, `pod`, Android SDK, and `supabase` CLI are not yet installed, so `build_runner`, `flutter analyze`, and `flutter test` have not been executed yet.
