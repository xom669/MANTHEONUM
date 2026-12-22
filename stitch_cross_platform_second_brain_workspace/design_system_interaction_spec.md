# BrainOS — Design System & Interaction Spec

## 1. Design System Summary

- **Theme & Surfaces:** Near-black canvas (`#121212`), recessed rail (`#181818`), charcoal modules (`#1E1E1E`), and elevated inner bubbles (`#2A2A2A`).
- **Feature-Coded Accent Cards:**
  - **Coral (`#F26B57`):** Daily Routine, Today's To-Dos, Streaks, Primary CTAs.
  - **Periwinkle Purple (`#6F63F6`):** Folders, Weekly Momentum, Share-to-Folder Capture.
  - **Soft Yellow (`#FFC857`):** AI Lead Highlights, Overdue Nudges, Auto-Suggest Pills.
  - **Sky Blue (`#A9E4F2`):** Saved Links, Calendar, Active Navigation State.
  - **Sage Green (`#C4D1C3`):** Quick Notes, Notion-Style Blocks, Sync Status.
- **Typography:**
  - `Archivo Narrow` (Bold Uppercase) — Section & card titles (`display-lg`, `headline-lg`, `headline-md`).
  - `Commissioner` (Regular / SemiBold) — Body copy, task rows, AI chat, pill labels.
  - `Red Hat Mono` (Medium / SemiBold, `tabular-nums`) — Timestamps, streaks, percentages, shortcuts (`Ctrl+K`, `Ctrl+Shift+S`).
- **Shapes & Spacing:** 8px base grid (`4px` half-step), `24px` (`xl`) primary bento cards, `16px` (`md`) nested blocks, `9999px` (`full`) pills and circular `↗` open buttons.

---

## 2. Interaction Notes

### A. Real-Time Offline-First Sync & Conflict Handling
1. **Local-First Writes:** Every task toggle, quick note block edit, or captured link writes immediately to the local SQLite/IndexedDB store on Windows or iOS/Android with zero UI blocking.
2. **CRDT Block Merging:** Notion-style note blocks use per-block Lamport timestamps and fractional ordering keys. Editing a checklist on mobile while offline and adding a code block on PC merges cleanly without overwriting either block.
3. **Sync Indicator:** The top bar badge (`Synced • 2ms` / `Offline — Queued (3)`) reflects WebSocket database state. If two edits touch the exact same text span offline, a non-blocking sage banner offers **Keep Both** or **Pick Version**.

### B. Share-to-Folder Capture (`Share Sheet` & `Ctrl+Shift+S`)
1. **Mobile Share Sheet:** BrainOS registers as a native share target on iOS and Android. Sharing any YouTube URL, Instagram Reel, or web article opens the `Save to BrainOS` bottom sheet over the source app.
2. **Desktop Capture:** Pressing `Ctrl+Shift+S` globally (or clicking the browser extension) opens the same compact capture modal on Windows.
3. **AI Lead Auto-Suggest:** Within 300ms, AI Lead inspects the page title and domain to suggest a destination folder (e.g. `/Learning/Python-AI`) and queues an asynchronous summary of the video/article.

### C. "Did you do this?" Timed Notification Flow
1. **Scheduled Trigger:** Any Routine item or date-specific To-Do with a timestamp (e.g. `15:00`) schedules a local OS notification on both desktop and mobile.
2. **Quick Actions (No App Open Required):**
   - **Done:** Marks the task complete, increments the daily percentage and streak counter, and dismisses the notification across all synced devices.
   - **Snooze:** Reschedules the prompt for `+15m` (or custom evening slot) and updates the Overdue Nudge card.
   - **Skip:** Logs the task as intentionally skipped for today (excluded from guilt nudges, preserved in the End-of-Day Recap).
