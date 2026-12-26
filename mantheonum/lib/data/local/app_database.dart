import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'app_database.g.dart';

/// Local-first Drift SQLite database.
/// Run `dart run build_runner build --delete-conflicting-outputs` after
/// installing Flutter/Dart SDK to generate `app_database.g.dart`.
@DriftDatabase(tables: [
  Tasks,
  TaskLogs,
  Folders,
  Items,
  Blocks,
  Tags,
  ItemTags,
  OutboxEntries,
  SyncStateRows,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openDefaultConnection());

  static const int maxAttachmentBytes = 25 * 1024 * 1024; // 25 MB
  static const String localFallbackUserId = '00000000-0000-0000-0000-000000000000';

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await into(syncStateRows).insertOnConflictUpdate(
            SyncStateRowsCompanion.insert(id: 'primary'),
          );
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON;');
          await customStatement('PRAGMA journal_mode = WAL;');
        },
      );

  /// Atomically runs a local DB write AND appends an ordered outbox entry
  /// inside ONE SQLite transaction so the local DB and outbox never diverge.
  Future<T> runWithOutbox<T>({
    required String targetTable,
    required String rowId,
    required String operation,
    required int baseVersion,
    required Map<String, dynamic> payload,
    required Future<T> Function() writeLocal,
  }) {
    return transaction(() async {
      final result = await writeLocal();
      await into(outboxEntries).insert(
        OutboxEntriesCompanion.insert(
          targetTable: targetTable,
          rowId: rowId,
          operation: operation,
          baseVersion: Value(baseVersion),
          payload: jsonEncode(payload),
          createdAt: DateTime.now().toUtc(),
        ),
      );
      return result;
    });
  }

  /// Watches queued outbox count for honest `"Offline — N queued"` badges.
  Stream<int> watchOutboxCount() {
    final countExp = outboxEntries.seq.count();
    final query = selectOnly(outboxEntries)..addColumns([countExp]);
    return query.map((row) => row.read(countExp) ?? 0).watchSingle();
  }

  Future<List<OutboxEntry>> fetchPendingOutbox({int limit = 50}) {
    return (select(outboxEntries)
          ..orderBy([(t) => OrderingTerm.asc(t.seq)])
          ..limit(limit))
        .get();
  }

  Future<void> deleteOutboxEntry(int seq) {
    return (delete(outboxEntries)..where((t) => t.seq.equals(seq))).go();
  }

  Future<void> recordOutboxAttempt(int seq, String error) async {
    final existing = await (select(outboxEntries)..where((t) => t.seq.equals(seq))).getSingleOrNull();
    if (existing == null) return;
    await (update(outboxEntries)..where((t) => t.seq.equals(seq))).write(
      OutboxEntriesCompanion(
        attempts: Value(existing.attempts + 1),
        lastError: Value(error),
      ),
    );
  }

  Future<SyncStateRow> getSyncState() async {
    final row = await (select(syncStateRows)..where((t) => t.id.equals('primary'))).getSingleOrNull();
    if (row != null) return row;
    await into(syncStateRows).insertOnConflictUpdate(SyncStateRowsCompanion.insert(id: 'primary'));
    return (select(syncStateRows)..where((t) => t.id.equals('primary'))).getSingle();
  }

  Future<void> updateSyncCursor({
    int? lastServerSeq,
    DateTime? lastSyncedAt,
    String? lastError,
    bool clearError = false,
  }) async {
    final current = await getSyncState();
    await (update(syncStateRows)..where((t) => t.id.equals('primary'))).write(
      SyncStateRowsCompanion(
        lastServerSeq: Value(lastServerSeq ?? current.lastServerSeq),
        lastSyncedAt: Value(lastSyncedAt ?? current.lastSyncedAt),
        lastError: clearError ? const Value(null) : Value(lastError ?? current.lastError),
      ),
    );
  }

  /// Wipes every synced table, the outbox, and resets the sync cursor to 0.
  /// Used on sign-out so cached data never leaks between users on a shared
  /// device; the next sign-in pulls fresh from `server_seq = 0`.
  Future<void> clearAllSyncedData() async {
    await transaction(() async {
      await delete(itemTags).go();
      await delete(blocks).go();
      await delete(items).go();
      await delete(taskLogs).go();
      await delete(tags).go();
      await delete(folders).go();
      await delete(tasks).go();
      await delete(outboxEntries).go();
      await update(syncStateRows).write(const SyncStateRowsCompanion(
        id: Value('primary'),
        lastServerSeq: Value(0),
        lastSyncedAt: Value(null),
        lastError: Value(null),
      ));
    });
  }

  /// Applies a remote row from Supabase pull or RPC response without enqueuing
  /// back into the outbox (prevents infinite echo loops).
  Future<void> upsertRemoteRow(String tableName, Map<String, dynamic> row) async {
    DateTime parseDt(dynamic v) => v == null ? DateTime.now().toUtc() : DateTime.parse(v as String).toUtc();
    DateTime? parseOptDt(dynamic v) => v == null ? null : DateTime.parse(v as String).toUtc();

    switch (tableName) {
      case 'tasks':
        await into(tasks).insertOnConflictUpdate(
          TasksCompanion(
            id: Value(row['id'] as String),
            userId: Value(row['user_id'] as String),
            title: Value(row['title'] as String? ?? ''),
            notes: Value(row['notes'] as String? ?? ''),
            kind: Value(row['kind'] as String? ?? 'once'),
            startDate: Value(row['start_date'] as String),
            endDate: Value(row['end_date'] as String?),
            remindTime: Value(row['remind_time'] as String?),
            sortKey: Value(row['sort_key'] as String? ?? '0000'),
            createdAt: Value(parseDt(row['created_at'])),
            updatedAt: Value(parseDt(row['updated_at'])),
            deletedAt: Value(parseOptDt(row['deleted_at'])),
            version: Value((row['version'] as num?)?.toInt() ?? 1),
            serverSeq: Value((row['server_seq'] as num?)?.toInt() ?? 0),
          ),
        );
      case 'task_logs':
        await into(taskLogs).insertOnConflictUpdate(
          TaskLogsCompanion(
            id: Value(row['id'] as String),
            userId: Value(row['user_id'] as String),
            taskId: Value(row['task_id'] as String),
            logDate: Value(row['log_date'] as String),
            status: Value(row['status'] as String? ?? 'pending'),
            snoozedUntil: Value(parseOptDt(row['snoozed_until'])),
            completedAt: Value(parseOptDt(row['completed_at'])),
            createdAt: Value(parseDt(row['created_at'])),
            updatedAt: Value(parseDt(row['updated_at'])),
            deletedAt: Value(parseOptDt(row['deleted_at'])),
            version: Value((row['version'] as num?)?.toInt() ?? 1),
            serverSeq: Value((row['server_seq'] as num?)?.toInt() ?? 0),
          ),
        );
      case 'folders':
        await into(folders).insertOnConflictUpdate(
          FoldersCompanion(
            id: Value(row['id'] as String),
            userId: Value(row['user_id'] as String),
            parentId: Value(row['parent_id'] as String?),
            name: Value(row['name'] as String? ?? 'Untitled'),
            color: Value(row['color'] as String? ?? '#6F63F6'),
            icon: Value(row['icon'] as String? ?? 'folder'),
            favorite: Value(row['favorite'] as bool? ?? false),
            isInbox: Value(row['is_inbox'] as bool? ?? false),
            sortKey: Value(row['sort_key'] as String? ?? '0000'),
            createdAt: Value(parseDt(row['created_at'])),
            updatedAt: Value(parseDt(row['updated_at'])),
            deletedAt: Value(parseOptDt(row['deleted_at'])),
            version: Value((row['version'] as num?)?.toInt() ?? 1),
            serverSeq: Value((row['server_seq'] as num?)?.toInt() ?? 0),
          ),
        );
      case 'items':
        await into(items).insertOnConflictUpdate(
          ItemsCompanion(
            id: Value(row['id'] as String),
            userId: Value(row['user_id'] as String),
            folderId: Value(row['folder_id'] as String),
            type: Value(row['type'] as String? ?? 'note'),
            title: Value(row['title'] as String? ?? ''),
            url: Value(row['url'] as String?),
            source: Value(row['source'] as String?),
            domain: Value(row['domain'] as String?),
            previewStatus: Value(row['preview_status'] as String? ?? 'none'),
            thumbnailUrl: Value(row['thumbnail_url'] as String?),
            filePath: Value(row['file_path'] as String?),
            mimeType: Value(row['mime_type'] as String?),
            sizeBytes: Value((row['size_bytes'] as num?)?.toInt()),
            icon: Value(row['icon'] as String?),
            favorite: Value(row['favorite'] as bool? ?? false),
            sortKey: Value(row['sort_key'] as String? ?? '0000'),
            createdAt: Value(parseDt(row['created_at'])),
            updatedAt: Value(parseDt(row['updated_at'])),
            deletedAt: Value(parseOptDt(row['deleted_at'])),
            version: Value((row['version'] as num?)?.toInt() ?? 1),
            serverSeq: Value((row['server_seq'] as num?)?.toInt() ?? 0),
          ),
        );
      case 'blocks':
        final rawContent = row['content'];
        final contentStr = rawContent is String ? rawContent : jsonEncode(rawContent ?? {});
        await into(blocks).insertOnConflictUpdate(
          BlocksCompanion(
            id: Value(row['id'] as String),
            userId: Value(row['user_id'] as String),
            itemId: Value(row['item_id'] as String),
            type: Value(row['type'] as String? ?? 'text'),
            contentJson: Value(contentStr),
            sortKey: Value(row['sort_key'] as String? ?? '0000'),
            createdAt: Value(parseDt(row['created_at'])),
            updatedAt: Value(parseDt(row['updated_at'])),
            deletedAt: Value(parseOptDt(row['deleted_at'])),
            version: Value((row['version'] as num?)?.toInt() ?? 1),
            serverSeq: Value((row['server_seq'] as num?)?.toInt() ?? 0),
          ),
        );
      case 'tags':
        await into(tags).insertOnConflictUpdate(
          TagsCompanion(
            id: Value(row['id'] as String),
            userId: Value(row['user_id'] as String),
            name: Value(row['name'] as String),
            createdAt: Value(parseDt(row['created_at'])),
            updatedAt: Value(parseDt(row['updated_at'])),
            deletedAt: Value(parseOptDt(row['deleted_at'])),
            version: Value((row['version'] as num?)?.toInt() ?? 1),
            serverSeq: Value((row['server_seq'] as num?)?.toInt() ?? 0),
          ),
        );
      case 'item_tags':
        await into(itemTags).insertOnConflictUpdate(
          ItemTagsCompanion(
            id: Value(row['id'] as String),
            userId: Value(row['user_id'] as String),
            itemId: Value(row['item_id'] as String),
            tagId: Value(row['tag_id'] as String),
            createdAt: Value(parseDt(row['created_at'])),
            updatedAt: Value(parseDt(row['updated_at'])),
            deletedAt: Value(parseOptDt(row['deleted_at'])),
            version: Value((row['version'] as num?)?.toInt() ?? 1),
            serverSeq: Value((row['server_seq'] as num?)?.toInt() ?? 0),
          ),
        );
    }
  }
}

LazyDatabase _openDefaultConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'mantheonum.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
