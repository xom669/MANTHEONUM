# MANTHEONUM — Definition

## What it is
A personal app for daily tasks, reminders and saved things (links, notes, files), synced across my devices.

## Platforms
Windows, macOS and Android, from one codebase. iOS and web are out of scope for v1.

## The problem
Tasks are forgotten, and reels and videos saved on the phone are hard to find later on the computer.

## Core features (v1)
1. **Tasks** of three kinds:
   - **Daily**: repeats every day until I stop it.
   - **Today only**: added at any time, for that day.
   - **For N days**: repeats from a start date for a number of days I choose.
2. **Reminders** at a set time, asking "Did you do this?" with Done, Snooze and Skip.
3. **Folders**, private to my account, nestable, holding links, notes and files.
4. **Share to save**: Share in YouTube, Instagram or a browser → Mantheonum → pick a folder. Pasting a link also works.
5. **Sync** across all signed-in devices. Everything except fetching and syncing works offline.

## Later (not v1)
AI assistant (folder suggestions, summaries, evening plan), board/table/calendar views, weekly review, folder PIN lock.

## Terms
| Term | Meaning |
|---|---|
| Task | The thing to do, plus its schedule |
| Occurrence | A task on one particular date |
| Log | What happened to an occurrence: done, skipped or snoozed |
| Item | Anything inside a folder: link, note or file |
| Block | One piece of a note: text, checklist row or code |
| Inbox | Default folder for unsorted captures |
| Streak | Consecutive days with every task done or skipped, and at least one done. Days with no tasks don't break it |

## Success criteria
- A link shared from the phone appears on the computer within 10 seconds when both are online.
- Saving a shared link takes two taps or fewer after choosing Mantheonum.
- A reminder fires with the app closed.
- Nothing created offline is lost.
