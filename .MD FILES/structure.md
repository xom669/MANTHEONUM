# MANTHEONUM — Structure

## Stack
| Part | Choice | Why |
|---|---|---|
| App | Flutter (Dart) | One codebase for Windows, macOS, Android |
| State | Riverpod | Testable, simple |
| Local database | SQLite via Drift | Offline-first |
| Backend | Supabase (Auth, Postgres, Storage, Realtime) | Free tier to start, no server to maintain |

## Architecture
UI → repositories → local SQLite → sync engine → Supabase.
The UI reads and writes only the local database. The sync engine runs separately.

## Folders
```
mantheonum/
├── lib/
│   ├── main.dart
│   ├── app/            # router, theme, adaptive shell
│   ├── core/           # dates, ids, errors
│   ├── data/
│   │   ├── local/      # Drift tables and queries
│   │   ├── remote/     # Supabase client
│   │   ├── sync/       # outbox, push, pull
│   │   └── repositories/
│   ├── features/
│   │   ├── auth/  today/  tasks/  folders/
│   │   ├── capture/  search/  settings/
│   ├── platform/       # notifications, share, hotkey, tray
│   └── shared/widgets/
├── assets/fonts/
├── supabase/migrations/
├── test/
├── android/  windows/  macos/
└── docs/               # these files and mockups
```

## Platform work
| Need | Android | Windows | macOS |
|---|---|---|---|
| Capture | Share target (intent filter) | Global hotkey, paste | Global hotkey, paste; share extension later |
| Reminders | Local notifications; ask for notification and exact-alarm permission | Scheduled toast | Local notifications |
| Background | Reschedule after reboot | Tray, optional start at login | Menu bar, optional start at login |
| Package | APK | MSIX or installer | DMG |

## Sync
1. Every change writes the row and an outbox entry in one local transaction.
2. Push sends the outbox in order; retries are safe because IDs are fixed.
3. Pull fetches rows with `server_seq` above the last one seen.
4. Realtime only signals "pull now". Also pull on launch and resume.
5. Conflicts: the server rejects an edit based on an old version. For note blocks, keep both copies. For other rows, the later-arriving edit is reapplied.

## Limits to know
- A task completed on one device can still ring on another that hasn't synced. Instant cancel needs push messaging (later).
- Some phones kill background alarms; Settings should explain how to exempt the app from battery optimization.
- Instagram often blocks link previews, so save the URL even when the preview fails.
- Sharing a macOS app without warnings needs a paid Apple Developer account for signing and notarization.
- Free backend tiers have storage limits and may pause idle projects. Cap files at 25 MB and offer data export.
