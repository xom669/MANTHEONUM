import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mantheonum/core/errors.dart';
import 'package:mantheonum/data/local/app_database.dart';
import 'package:mantheonum/data/remote/supabase_remote_source.dart';
import 'package:mantheonum/data/repositories/folder_repository.dart';
import 'package:mantheonum/data/repositories/task_repository.dart';
import 'package:mantheonum/data/sync/sync_engine.dart';
import 'package:mantheonum/data/sync/sync_status.dart';

class _FakeRemote implements RemoteSyncDataSource {
  _FakeRemote({this.onPush});

  final Future<RemoteMutationResult> Function(String table, String id, String op, int baseVersion, Map<String, dynamic> payload)? onPush;
  final List<String> pushedOrder = [];

  @override
  bool get isConfigured => true;

  @override
  String? get currentUserId => 'user-1';

  @override
  Future<RemoteMutationResult> pushMutation({
    required String tableName,
    required String rowId,
    required String operation,
    required int baseVersion,
    required Map<String, dynamic> payload,
  }) async {
    pushedOrder.add('$tableName:$rowId:$operation');
    if (onPush != null) {
      return onPush!(tableName, rowId, operation, baseVersion, payload);
    }
    return RemoteMutationResult(
      status: 'applied',
      row: {
        ...payload,
        'id': rowId,
        'user_id': currentUserId,
        'version': baseVersion + 1,
        'server_seq': pushedOrder.length,
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
    );
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> pullSince(int lastServerSeq) async {
    return {};
  }

  @override
  Stream<String> watchChangeSignals() => const Stream.empty();

  @override
  Future<String> uploadAttachment({required String itemId, required String fileName, required File file}) async {
    throw UnimplementedError();
  }
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('folder move prevents self and descendant cycles', () async {
    final engine = SyncEngine(db: db);
    final folders = FolderRepository(
      db: db,
      syncEngine: engine,
      userIdProvider: () => 'user-1',
    );
    final parent = await folders.createFolder(name: 'Parent');
    final child = await folders.createFolder(name: 'Child', parentId: parent.id);

    await expectLater(
      () => folders.moveFolder(parent.id, parent.id),
      throwsA(isA<FolderCycleError>()),
    );
    await expectLater(
      () => folders.moveFolder(parent.id, child.id),
      throwsA(isA<FolderCycleError>()),
    );
    await engine.dispose();
  });

  test('protected Inbox cannot be renamed or deleted', () async {
    final engine = SyncEngine(db: db);
    final folders = FolderRepository(
      db: db,
      syncEngine: engine,
      userIdProvider: () => 'user-1',
    );
    final inbox = await folders.ensureInboxFolder();
    await expectLater(() => folders.renameFolder(inbox.id, 'Other'), throwsA(isA<ProtectedInboxError>()));
    await expectLater(() => folders.softDeleteFolder(inbox.id), throwsA(isA<ProtectedInboxError>()));
    await engine.dispose();
  });

  test('stopDailyTask preserves past logs while ending future occurrences', () async {
    final engine = SyncEngine(db: db);
    final tasks = TaskRepository(
      db: db,
      syncEngine: engine,
      userIdProvider: () => 'user-1',
    );
    final daily = await tasks.createTask(
      title: 'Read 10 pages',
      kind: 'daily',
      startDate: '2026-12-20',
    );
    await tasks.setTaskLogStatus(taskId: daily.id, logDate: '2026-12-21', status: 'done');
    await tasks.stopDailyTask(daily.id, endDate: '2026-12-22');

    final past = await tasks.getTasksForDate('2026-12-21');
    final future = await tasks.getTasksForDate('2026-12-23');
    expect(past.single.isDone, isTrue);
    expect(future, isEmpty);
    await engine.dispose();
  });

  test('blocks conflict keeps both server row and conflict copy locally', () async {
    final remote = _FakeRemote(
      onPush: (table, id, op, baseVersion, payload) async {
        final now = DateTime.now().toUtc().toIso8601String();
        if (table != 'blocks') {
          return RemoteMutationResult(
            status: 'applied',
            row: {
              ...payload,
              'id': id,
              'user_id': 'user-1',
              'version': baseVersion + 1,
              'server_seq': 1,
              'created_at': now,
              'updated_at': now,
            },
          );
        }
        return RemoteMutationResult(
          status: 'conflict_forked',
          serverRow: {
            ...payload,
            'id': id,
            'user_id': 'user-1',
            'content': {'text': 'Server edit'},
            'version': 3,
            'server_seq': 10,
            'created_at': now,
            'updated_at': now,
          },
          forkedRow: {
            ...payload,
            'id': 'forked-block-id',
            'user_id': 'user-1',
            'content': {'text': 'Local edit', 'conflictCopyOf': id},
            'version': 1,
            'server_seq': 11,
            'created_at': now,
            'updated_at': now,
          },
        );
      },
    );
    final engine = SyncEngine(db: db, remote: remote);
    final folders = FolderRepository(
      db: db,
      syncEngine: engine,
      userIdProvider: () => 'user-1',
    );
    final note = await folders.createNoteItem(title: 'Sync Note', initialBody: 'Local edit');
    await engine.syncNow();

    final storedBlocks = await (db.select(db.blocks)..where((b) => b.itemId.equals(note.id))).get();
    expect(storedBlocks.any((b) => b.id == 'forked-block-id'), isTrue);
    expect(engine.status.phase, SyncPhase.synced);
    await engine.dispose();
  });
}
