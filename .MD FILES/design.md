# MANTHEONUM — Design

Minimal, near-black, bento-style cards. The HTML mockups are the visual reference. They say "BrainOS"; use **MANTHEONUM** everywhere and replace the sample user "Alex" with the signed-in name.

## Colors
| Token | Hex | Use |
|---|---|---|
| surface | #121212 | Canvas |
| rail | #181818 | Sidebar |
| card | #1E1E1E | Modules |
| raised | #2A2A2A | Inner elements |
| text / muted | #F4F4F0 / #ADABAA | Text |
| coral | #F26B57 | Tasks, streaks, main buttons |
| purple | #6F63F6 | Folders, momentum, capture |
| yellow | #FFC857 | Overdue, suggestions |
| sky | #A9E4F2 | Links, calendar, active nav |
| sage | #C4D1C3 | Notes, sync status |
| error | #FF5449 | Destructive actions, failures |

Text on colored cards is #121212 (#0A0A0A on purple). Dark theme only in v1.

## Type
- Archivo Narrow Bold, uppercase: titles (40 / 26 / 20; mobile 28 / 22)
- Commissioner 400 and 600: body 14, task titles 16, labels 12
- Red Hat Mono 500 and 600: times, streaks, percentages

Bundle the fonts in the app so they work offline.

## Shape and motion
8px grid. Radius: 24 cards, 16 nested, full for pills. State change 120ms, sheet in 220ms, out 150ms. Respect reduced motion. Touch targets at least 48dp.

## Screens
| Screen | Desktop | Android |
|---|---|---|
| Navigation | Left rail | Bottom bar: Today, Folders, Add, Settings |
| Today | Bento grid: routine, momentum, captures, quick note | Single column: overdue, routine, momentum, quick note |
| Folders | Tree, item list, detail panel | Full-screen list, then detail |
| Add task | Dialog | Bottom sheet: title, Today / Daily / N days, time |
| Capture | Modal (Ctrl+Shift+S, ⌘⇧S on Mac) | Share sheet: preview, folder, note, Save |
| Search | Ctrl+K / ⌘K | Search icon |

## States to design
Empty (first run, empty folder), offline ("Offline — 3 queued"), syncing, sync failed with Retry, link preview unavailable (show domain and URL), notifications blocked (banner with a fix button).

## Honesty in the UI
The mockups show "Synced • 2ms". Show "Synced" with the last sync time only. Hide AI elements until the AI exists.
