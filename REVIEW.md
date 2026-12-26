# MANTHEONUM — Review & Impressions

**Date:** 2026-12-26
**Repo:** `/Users/dipanjanbaidya/d/MANTHEONUM` (branch `main`, GitHub: `xom669/MANTHEONUM`)

## TL;DR

MANTHEONUM is a well-scoped, thoughtfully designed personal productivity workspace ("second brain") built with a clear dual-track strategy: a validated React/Vite web prototype plus a scaffolded native Flutter + Supabase app targeting Windows, macOS, and Android. The implementation is unusually honest about its own limitations (fake sync claims removed, unbuilt AI excluded from v1, link-preview fallbacks shown), has solid test coverage (9/9 + 9/9), and a concrete phased roadmap. It is in good shape to move into native build and polish.

---

## What it is

A personal, offline-first app for three things:

1. **Daily tasks** — three schedule kinds (`once` / today-only, `range` / N days, `daily`), with streaks and weekly momentum.
2. **Timed reminders** — "Did you do this?" nudges with Done / Snooze / Skip actions, firing even when closed (post-v1 native).
3. **Saved knowledge** — hierarchical folders (Favorites / Private, Notion/Mindstone-style tree) holding links, block-based notes (text/checklist/code), and files (≤25 MB), synced across signed-in devices via Supabase.

Platforms: Windows, macOS, Android from one Flutter codebase. iOS and web are explicitly out of scope for v1 (the `prototype/` is a validation tool, not the shipping product).

---

## What stands out (strengths)

| Area | Observation |
|---|---|
| **Architecture** | Clean local-first layering: UI → repositories → local SQLite → sync engine → Supabase. UI never blocks on the network; every mutation commits locally first and queues in an outbox. |
| **Data model** | Deterministic UUIDv5 log IDs (`task_id + log_date`) prevent duplicate task logs across offline devices. Soft deletes, monotonic `server_seq`, per-table RLS (`user_id = auth.uid()`), single-pass `apply_sync_mutation` RPC — solid for a solo/small-team sync engine. |
| **Honest UI** | Follows its own "Honesty in UI" rule: real sync timestamps instead of fake "Synced • 2ms", unbuilt AI hidden until it exists, `"Preview unavailable"` with domain + URL for blocked link previews (e.g. Instagram), explicit `Offline — N queued` / `Sync failed — Retry` states. |
| **Prototype quality** | React 19 + Vite, 9/9 unit tests, 0 lint warnings, production build verified live in browser at `http://127.0.0.1:5173/` with 0 console errors. Adaptive desktop/mobile layout, keyboard shortcuts (`Ctrl+K`, `Ctrl+Shift+S`), global capture modal, block editor, drag-and-drop folder tree with cycle prevention. |
| **Flutter scaffolding** | Drift SQLite with generated `app_database.g.dart`, `runWithOutbox()` atomic transactions, Riverpod, connectivity-aware `SyncEngine`, Supabase migration + RLS, bundled Google fonts, packaging templates (WiX `.msi`, macOS `.dmg`, Android APK), 9/9 Flutter tests. |
| **Roadmap discipline** | Clear 6-phase plan with exit criteria. AI assistant, kanban/calendar views, team collaboration, and folder PIN lock are all explicitly deferred post-v1 — good scope control. |

---

## Gaps, risks, and open questions

1. **No native builds yet.** The Flutter app is scaffolded and tested, but native desktop/mobile releases still require Flutter SDK + Xcode (macOS) or VS C++ (Windows) or Android SDK, plus code-signing/notarization for public macOS/Windows distribution. The web prototype cannot be shipped as-is (web is out of scope).

2. **Sync is honest but not end-to-end encrypted.** Storage is private per user (`{user_id}/{item_id}/{filename}`) with RLS, but the docs note plainly: *"It is not end-to-end encrypted."* If saved links/notes contain personal data, that's a known trade-off worth documenting in user-facing copy.

3. **Cancellation latency.** A task completed on one device can still ring on another that hasn't synced yet; instant cancel would need push messaging (deferred). Acceptable for v1, but worth a "known limitation" note in Settings.

4. **Single-user model.** No shared workspaces or collaboration (deferred post-v1). Fine for a personal app, but the data model (`user_id` on every table) makes adding collaborators later non-trivial.

5. **Mobile share intent is a contract, not implemented.** `capture_bridge.dart` / `platform_notes.md` document the Android share-target and Win32/macOS hotkey hooks, but the native runner code isn't generated yet (`flutter create . --platforms=...` is pending).

6. **Prototype ≠ production web app.** The `prototype/` is a validation harness; don't ship it as the web product. Keep it as a living spec/reference for the native build.

7. **Path quirk.** The Vite config needed `server.fs.strict: false` because the workspace path contains `::d` — works locally but worth noting if the repo is moved or cloned elsewhere.

---

## Suggested next steps

**Immediate (native track):**
1. Install Flutter SDK and run `flutter create . --platforms=windows,macos,android` inside `mantheonum/`, then `flutter test` and `flutter analyze` to confirm the scaffold compiles.
2. Generate the missing platform runner code (Windows C++ hotkey/tray, macOS Swift notifications/menu bar, Android Kotlin share intent + exact alarms).
3. Build release artifacts: Windows `.msi`/`.msix` (WiX template exists in `packaging/windows/`), macOS `.dmg` (`packaging/macos/build_dmg.sh`), Android `.apk`.

**Polish before release:**
1. Add a user-facing note that sync is encrypted-in-transit / RLS-protected but not end-to-end encrypted.
2. Surface the "cancellation latency" known limitation in Settings or the FAQ.
3. Document the first-run empty state and battery-optimization exemption for Android background alarms (noted in limits).
4. Keep the `prototype/` in sync as a visual spec, but treat `mantheonum/` as the source of truth going forward.

---

## Bottom line

MANTHEONUM is a seriously well-thought-out personal productivity app with disciplined scope, an honest UI philosophy, and a realistic sync architecture. The biggest remaining work is native tooling (SDK install, runner generation, code-signing, release packaging) rather than core logic — the engine, schema, and sync design are already in place and tested. If the goal is a shipping v1 on Windows/macOS/Android, the next phase is native build + platform bridges + installers.
