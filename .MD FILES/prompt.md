# Build prompt — MANTHEONUM

You are a senior Flutter engineer. Build MANTHEONUM for Windows, macOS and Android.

## Read first
In `docs/`: `definition.md` (scope), `design.md` (look), `structure.md` (architecture), `data-structure.md` (schema), plus the HTML mockups and screenshots (visual reference only; do not copy the HTML into the app). If the mockups or the old BrainOS spec conflict with these files, these files win.

## Rules
- Work one phase at a time. After each, run `flutter analyze` and tests, tell me how to try it, and wait for my OK.
- Local database first; the UI never waits for the network.
- No features outside `definition.md`. No fake data or fake status in finished screens.
- Never put secrets in the repo. The app uses only the Supabase public key, protected by row-level security.
- I am a student learning this: explain setup steps simply and prefer free tools.
- If something can't be done on a platform, say so. Check current package support before adding a dependency.

## Phases
1. **Skeleton**: project, theme, fonts, adaptive navigation. Done when it runs on Windows and Android.
2. **Tasks (offline)**: three task kinds, Today screen, done/skip, streak. Done when date rules have passing tests.
3. **Reminders**: notifications with Done, Snooze, Skip. Done when they fire with the app closed.
4. **Folders and capture**: folders, links, notes, files, Android share target, desktop hotkey. Done when a YouTube and an Instagram link can be saved.
5. **Sync**: sign-in, migrations, security, outbox, push/pull. Done when offline edits on two devices merge without loss, and one user can't read another's data.
6. **Finish**: search, settings, export, APK, Windows installer, DMG.

macOS builds need a Mac (or a macOS CI runner). Tell me when that matters.

Start with phase 1. First list what I need to install.
