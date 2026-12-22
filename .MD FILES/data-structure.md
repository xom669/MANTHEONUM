# MANTHEONUM — Data Structure

The same tables exist locally (SQLite) and on the server (Postgres).

## Common columns (every table)
`id uuid` (made on the device), `user_id uuid`, `created_at`, `updated_at`, `deleted_at` (soft delete), `version int`, `server_seq bigint` (set by the server).

## Tables
| Table | Columns |
|---|---|
| tasks | title, notes, kind (`once`, `range`, `daily`), start_date, end_date (null for daily), remind_time (null = none), sort_key |
| task_logs | task_id, log_date, status (`pending`, `done`, `skipped`), snoozed_until, completed_at |
| folders | parent_id (null = root), name, color, is_inbox, sort_key |
| items | folder_id, type (`link`, `note`, `file`), title, url, source, thumbnail_url, file_path, mime_type, size_bytes |
| blocks | item_id, type (`text`, `checklist`, `code`), content (JSON), sort_key |
| tags | name |
| item_tags | item_id, tag_id |

Local only: `outbox` (seq, table_name, row_id, operation, payload, attempts) and `sync_state` (last_server_seq).

## Task rules
| Kind | start_date | end_date |
|---|---|---|
| once | that day | same day |
| range (N days) | first day | start + N − 1 |
| daily | first day | null |

- A task appears on date D if `start_date <= D` and (`end_date` is null or `D <= end_date`).
- Occurrences are calculated, not stored. A log row is created only on an action.
- The log `id` is a UUIDv5 of task_id + log_date, so two offline devices can't create duplicates.
- `log_date` and `remind_time` are local calendar values, not UTC. Timestamps are UTC.
- "Stop" a daily task by setting end_date to yesterday or today. History stays.
- Snooze sets `snoozed_until` and keeps status `pending`.

## Example
```json
{ "title": "Read 10 pages", "kind": "range",
  "start_date": "2026-12-22", "end_date": "2026-12-28",
  "remind_time": "21:00" }
```

## Indexes and security
- Index `(user_id, server_seq)` on every synced table, `(task_id, log_date)` unique on logs, `folder_id` on items.
- Row-level security on every table: `user_id = auth.uid()`.
- Storage bucket is private, with paths `{user_id}/{item_id}/{filename}`.
- Private means only your account can read it through the app. It is not end-to-end encrypted.
