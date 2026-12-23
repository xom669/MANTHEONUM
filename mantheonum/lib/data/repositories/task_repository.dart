import 'package:drift/drift.dart';

import '../../core/deterministic_id.dart';
import '../../core/errors.dart';
import '../../core/local_date.dart';
import '../local/app_database.dart';
import '../sync/sync_engine.dart';

class TaskWithLog {
  const TaskWithLog({
    required this.task,
    this.log,
  });

  final Task task;
  final TaskLog? log;

  String get status => log?.status ?? 'pending';
  bool get isDone => status == 'done';
  bool get isSkipped => status == 'skipped';
  bool get isSnoozed => log?.snoozedUntil != null && log!.snoozedUntil!.isAfter(DateTime.now().toUtc());
}

class StreakSummary {
  const StreakSummary({
    required this.currentStreak,
    required this.weeklyMomentumPercent,
    required this.dailyPercentages,
  });

  final int currentStreak;
  final int weeklyMomentumPercent;
  final Map<String, int?> dailyPercentages; // null = no tasks scheduled
}

/// Offline-first repository for tasks, dynamic occurrences, streaks, and reminders.
/// Every mutation commits locally + appends an ordered outbox row in ONE transaction.
class TaskRepository {
  TaskRepository({
    required AppDatabase db,
    required SyncEngine syncEngine,
    required String Function() userIdProvider,
    void Function(Task task)? onTaskScheduled,
    void Function(String taskId, String logDate)? onTaskCompletedOrSkipped,
  })  : _db = db,
        _sync = syncEngine,
        _userIdProvider = userIdProvider,
        _onTaskScheduled = onTaskScheduled,
        _onTaskCompletedOrSkipped = onTaskCompletedOrSkipped;

  final AppDatabase _db;
  final SyncEngine _sync;
  final String Function() _userIdProvider;
  final void Function(Task task)? _onTaskScheduled;
  final void Function(String taskId, String logDate)? _onTaskCompletedOrSkipped;

  Future<List<TaskWithLog>> getTasksForDate(String date) async {
    final allTasks = await (_db.select(_db.tasks)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.sortKey), (t) => OrderingTerm.asc(t.createdAt)]))
        .get();

    final scheduled = allTasks.where((t) => LocalDate.isInRange(date, t.startDate, t.endDate)).toList();
    if (scheduled.isEmpty) return [];

    final logs = await (_db.select(_db.taskLogs)
          ..where((l) => l.logDate.equals(date) & l.deletedAt.isNull()))
        .get();
    final logByTask = {for (final l in logs) l.taskId: l};

    return scheduled.map((t) => TaskWithLog(task: t, log: logByTask[t.id])).toList();
  }

  Stream<List<TaskWithLog>> watchTasksForDate(String date) {
    final tasksStream = (_db.select(_db.tasks)
          ..where((t) => t.deletedAt.isNull())
          ..orderBy([(t) => OrderingTerm.asc(t.sortKey), (t) => OrderingTerm.asc(t.createdAt)]))
        .watch();
    return tasksStream.asyncMap((_) => getTasksForDate(date));
  }

  Future<Task> createTask({
    required String title,
    String notes = '',
    required String kind, // 'once' | 'range' | 'daily'
    String? startDate,
    int rangeDays = 7,
    String? remindTime,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw const ValidationError('Task title cannot be empty.');
    }
    if (!const {'once', 'range', 'daily'}.contains(kind)) {
      throw ValidationError('Invalid task kind: $kind');
    }

    final start = startDate ?? LocalDate.today();
    final String? end = switch (kind) {
      'once' => start,
      'range' => LocalDate.rangeEndDate(start, rangeDays),
      _ => null,
    };

    final id = DeterministicId.uuidv4();
    final userId = _userIdProvider();
    final now = DateTime.now().toUtc();
    final sortKey = now.millisecondsSinceEpoch.toString();

    final payload = {
      'id': id,
      'user_id': userId,
      'title': cleanTitle,
      'notes': notes.trim(),
      'kind': kind,
      'start_date': start,
      'end_date': end,
      'remind_time': remindTime,
      'sort_key': sortKey,
      'created_at': now.toIso8601String(),
      'updated_at': now.toIso8601String(),
      'deleted_at': null,
      'version': 1,
    };

    final task = await _db.runWithOutbox(
      targetTable: 'tasks',
      rowId: id,
      operation: 'insert',
      baseVersion: 0,
      payload: payload,
      writeLocal: () async {
        await _db.into(_db.tasks).insert(
              TasksCompanion.insert(
                id: id,
                userId: userId,
                title: cleanTitle,
                notes: Value(notes.trim()),
                kind: kind,
                startDate: start,
                endDate: Value(end),
                remindTime: Value(remindTime),
                sortKey: Value(sortKey),
                createdAt: now,
                updatedAt: now,
              ),
            );
        return (_db.select(_db.tasks)..where((t) => t.id.equals(id))).getSingle();
      },
    );

    _onTaskScheduled?.call(task);
    _sync.onLocalMutation();
    return task;
  }

  /// Stops a daily task by setting `end_date` (defaults to yesterday/today),
  /// preserving all past `task_logs` history.
  Future<void> stopDailyTask(String taskId, {String? endDate}) async {
    final existing = await (_db.select(_db.tasks)..where((t) => t.id.equals(taskId))).getSingle();
    final targetEnd = endDate ?? LocalDate.addDays(LocalDate.today(), -1);
    final safeEnd = targetEnd.compareTo(existing.startDate) < 0 ? existing.startDate : targetEnd;
    final now = DateTime.now().toUtc();
    final nextVersion = existing.version + 1;

    await _db.runWithOutbox(
      targetTable: 'tasks',
      rowId: taskId,
      operation: 'update',
      baseVersion: existing.version,
      payload: {
        'id': taskId,
        'end_date': safeEnd,
        'updated_at': now.toIso8601String(),
        'version': nextVersion,
      },
      writeLocal: () => (_db.update(_db.tasks)..where((t) => t.id.equals(taskId))).write(
        TasksCompanion(
          endDate: Value(safeEnd),
          updatedAt: Value(now),
          version: Value(nextVersion),
        ),
      ),
    );
    _sync.onLocalMutation();
  }

  Future<void> softDeleteTask(String taskId) async {
    final existing = await (_db.select(_db.tasks)..where((t) => t.id.equals(taskId))).getSingle();
    final now = DateTime.now().toUtc();
    final nextVersion = existing.version + 1;

    await _db.runWithOutbox(
      targetTable: 'tasks',
      rowId: taskId,
      operation: 'delete',
      baseVersion: existing.version,
      payload: {
        'id': taskId,
        'deleted_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'version': nextVersion,
      },
      writeLocal: () => (_db.update(_db.tasks)..where((t) => t.id.equals(taskId))).write(
        TasksCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          version: Value(nextVersion),
        ),
      ),
    );
    _sync.onLocalMutation();
  }

  /// Records `done`, `skipped`, or `pending` using deterministic UUIDv5 log ID.
  Future<void> setTaskLogStatus({
    required String taskId,
    required String logDate,
    required String status, // 'pending' | 'done' | 'skipped'
  }) async {
    final logId = DeterministicId.taskLogId(taskId, logDate);
    final existing = await (_db.select(_db.taskLogs)..where((l) => l.id.equals(logId))).getSingleOrNull();
    final userId = _userIdProvider();
    final now = DateTime.now().toUtc();
    final completedAt = status == 'done' ? now : null;
    final baseVersion = existing?.version ?? 0;
    final nextVersion = baseVersion + 1;

    final payload = {
      'id': logId,
      'user_id': userId,
      'task_id': taskId,
      'log_date': logDate,
      'status': status,
      'snoozed_until': null,
      'completed_at': completedAt?.toIso8601String(),
      'created_at': (existing?.createdAt ?? now).toIso8601String(),
      'updated_at': now.toIso8601String(),
      'deleted_at': null,
      'version': nextVersion,
    };

    await _db.runWithOutbox(
      targetTable: 'task_logs',
      rowId: logId,
      operation: existing == null ? 'insert' : 'update',
      baseVersion: baseVersion,
      payload: payload,
      writeLocal: () => _db.into(_db.taskLogs).insertOnConflictUpdate(
            TaskLogsCompanion(
              id: Value(logId),
              userId: Value(userId),
              taskId: Value(taskId),
              logDate: Value(logDate),
              status: Value(status),
              snoozedUntil: const Value(null),
              completedAt: Value(completedAt),
              createdAt: Value(existing?.createdAt ?? now),
              updatedAt: Value(now),
              deletedAt: const Value(null),
              version: Value(nextVersion),
            ),
          ),
    );

    if (status == 'done' || status == 'skipped') {
      _onTaskCompletedOrSkipped?.call(taskId, logDate);
    }
    _sync.onLocalMutation();
  }

  /// Snoozes a reminder while keeping status `pending`.
  Future<void> snoozeTask({
    required String taskId,
    required String logDate,
    Duration duration = const Duration(minutes: 15),
  }) async {
    final logId = DeterministicId.taskLogId(taskId, logDate);
    final existing = await (_db.select(_db.taskLogs)..where((l) => l.id.equals(logId))).getSingleOrNull();
    final userId = _userIdProvider();
    final now = DateTime.now().toUtc();
    final until = now.add(duration);
    final baseVersion = existing?.version ?? 0;
    final nextVersion = baseVersion + 1;

    await _db.runWithOutbox(
      targetTable: 'task_logs',
      rowId: logId,
      operation: existing == null ? 'insert' : 'update',
      baseVersion: baseVersion,
      payload: {
        'id': logId,
        'user_id': userId,
        'task_id': taskId,
        'log_date': logDate,
        'status': 'pending',
        'snoozed_until': until.toIso8601String(),
        'completed_at': null,
        'created_at': (existing?.createdAt ?? now).toIso8601String(),
        'updated_at': now.toIso8601String(),
        'version': nextVersion,
      },
      writeLocal: () => _db.into(_db.taskLogs).insertOnConflictUpdate(
            TaskLogsCompanion(
              id: Value(logId),
              userId: Value(userId),
              taskId: Value(taskId),
              logDate: Value(logDate),
              status: const Value('pending'),
              snoozedUntil: Value(until),
              completedAt: const Value(null),
              createdAt: Value(existing?.createdAt ?? now),
              updatedAt: Value(now),
              version: Value(nextVersion),
            ),
          ),
    );
    _sync.onLocalMutation();
  }

  /// Computes current streak and Mon–Sun weekly momentum.
  /// Rule: A day counts if all scheduled tasks are `done` or `skipped` AND at
  /// least one task is `done`. Taskless days do not break the streak.
  Future<StreakSummary> computeStreakAndMomentum({String? today}) async {
    final todayDate = today ?? LocalDate.today();
    final allTasks = await (_db.select(_db.tasks)..where((t) => t.deletedAt.isNull())).get();
    final allLogs = await (_db.select(_db.taskLogs)..where((l) => l.deletedAt.isNull())).get();

    final logsByDateAndTask = <String, Map<String, TaskLog>>{};
    for (final l in allLogs) {
      logsByDateAndTask.putIfAbsent(l.logDate, () => {})[l.taskId] = l;
    }

    int streak = 0;
    for (var offset = 0; offset < 365; offset++) {
      final d = LocalDate.addDays(todayDate, -offset);
      final scheduled = allTasks.where((t) => LocalDate.isInRange(d, t.startDate, t.endDate)).toList();
      if (scheduled.isEmpty) continue; // taskless days do not break the streak

      final dayLogs = logsByDateAndTask[d] ?? const {};
      var doneCount = 0;
      var allResolved = true;
      for (final task in scheduled) {
        final st = dayLogs[task.id]?.status ?? 'pending';
        if (st == 'done') {
          doneCount++;
        } else if (st != 'skipped') {
          allResolved = false;
        }
      }

      if (allResolved && doneCount > 0) {
        streak++;
      } else if (offset > 0) {
        break;
      }
    }

    final week = LocalDate.weekDates(todayDate);
    final dailyPct = <String, int?>{};
    var totalScheduled = 0;
    var totalDone = 0;
    for (final d in week) {
      final scheduled = allTasks.where((t) => LocalDate.isInRange(d, t.startDate, t.endDate)).toList();
      if (scheduled.isEmpty) {
        dailyPct[d] = null;
        continue;
      }
      final dayLogs = logsByDateAndTask[d] ?? const {};
      final done = scheduled.where((t) => dayLogs[t.id]?.status == 'done').length;
      dailyPct[d] = ((done / scheduled.length) * 100).round();
      totalScheduled += scheduled.length;
      totalDone += done;
    }

    final momentum = totalScheduled == 0 ? 0 : ((totalDone / totalScheduled) * 100).round();
    return StreakSummary(
      currentStreak: streak,
      weeklyMomentumPercent: momentum,
      dailyPercentages: dailyPct,
    );
  }
}
