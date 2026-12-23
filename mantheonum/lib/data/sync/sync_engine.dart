import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../local/app_database.dart';
import '../remote/supabase_remote_source.dart';
import 'connectivity_monitor.dart';
import 'sync_status.dart';

/// Offline-first, connectivity-aware cloud sync engine.
///
/// Flow:
///   1. Local write + outbox entry commit atomically in SQLite (`AppDatabase.runWithOutbox`).
///   2. `onLocalMutation()` pokes this engine to push immediately when online.
///   3. Outbox rows are pushed in strict `seq` order through `apply_sync_mutation`:
///        - `applied`: update local row with server `version` & `server_seq`, drop outbox row.
///        - `conflict_forked` (`blocks`): write both server row AND forked conflict copy locally.
///        - `version_conflict` (other tables): pull latest server row, rebase latest local intent
///          with updated `base_version`, and re-push safely (bounded retries).
///   4. Supabase Realtime emits a lightweight change signal -> debounced `pullChanges()`.
///   5. Also pulls on app launch, app resume, and offline -> online reconnect.
class SyncEngine {
  SyncEngine({
    required AppDatabase db,
    RemoteSyncDataSource? remote,
    ConnectivityMonitor? connectivity,
  })  : _db = db,
        _remote = remote,
        _connectivity = connectivity;

  final AppDatabase _db;
  final RemoteSyncDataSource? _remote;
  final ConnectivityMonitor? _connectivity;

  final _statusController = StreamController<SyncStatus>.broadcast();
  StreamSubscription<int>? _outboxSub;
  StreamSubscription<bool>? _connSub;
  StreamSubscription<String>? _realtimeSub;
  Timer? _retryTimer;
  Timer? _pullDebounce;

  bool _isSyncing = false;
  bool _pendingAnotherPass = false;
  Future<void>? _activeSyncFuture;
  bool _isOnline = true;
  int _consecutiveFailures = 0;
  SyncStatus _currentStatus = const SyncStatus(phase: SyncPhase.localOnly);

  SyncStatus get status => _currentStatus;
  Stream<SyncStatus> get statusStream => _statusController.stream;

  Future<void> start() async {
    if (_connectivity != null) {
      _isOnline = await _connectivity.start();
      _connSub = _connectivity.onStatusChanged.listen((online) {
        _isOnline = online;
        if (online) {
          _consecutiveFailures = 0;
          _retryTimer?.cancel();
          unawaited(syncNow());
        } else {
          _emitPhase(SyncPhase.offline);
        }
      });
    }

    _outboxSub = _db.watchOutboxCount().listen((count) {
      _updateStatus(_currentStatus.copyWith(queuedCount: count));
    });

    final remote = _remote;
    if (remote == null || !remote.isConfigured || remote.currentUserId == null) {
      final state = await _db.getSyncState();
      _updateStatus(
        _currentStatus.copyWith(
          phase: SyncPhase.localOnly,
          lastSyncedAt: state.lastSyncedAt,
          isOnline: _isOnline,
        ),
      );
      return;
    }

    _realtimeSub = remote.watchChangeSignals().listen((_) {
      _pullDebounce?.cancel();
      _pullDebounce = Timer(const Duration(milliseconds: 250), () {
        unawaited(syncNow(pullOnly: false));
      });
    });

    await syncNow();
  }

  /// Called immediately after any repository writes a local change + outbox row.
  void onLocalMutation() {
    if (!_isOnline) {
      _emitPhase(SyncPhase.offline);
      return;
    }
    unawaited(syncNow());
  }

  /// Called when the app returns to the foreground.
  void onAppResumed() {
    unawaited(syncNow());
  }

  /// Manual retry triggered from the `"Sync failed — Retry"` badge or Settings.
  Future<void> retryNow() {
    _consecutiveFailures = 0;
    _retryTimer?.cancel();
    return syncNow();
  }

  Future<void> syncNow({bool pullOnly = false}) {
    final remote = _remote;
    if (remote == null || !remote.isConfigured || remote.currentUserId == null) {
      _emitPhase(SyncPhase.localOnly);
      return Future.value();
    }
    if (!_isOnline) {
      _emitPhase(SyncPhase.offline);
      return Future.value();
    }
    if (_isSyncing && _activeSyncFuture != null) {
      _pendingAnotherPass = true;
      return _activeSyncFuture!;
    }

    final future = _runSyncLoop(remote, pullOnly: pullOnly);
    _activeSyncFuture = future;
    return future;
  }

  Future<void> _runSyncLoop(RemoteSyncDataSource remote, {required bool pullOnly}) async {
    _isSyncing = true;
    _emitPhase(SyncPhase.syncing);
    try {
      do {
        _pendingAnotherPass = false;
        try {
          if (!pullOnly) {
            await _pushOutbox(remote);
          }
          await _pullIncremental(remote);

          _consecutiveFailures = 0;
          final now = DateTime.now().toUtc();
          await _db.updateSyncCursor(lastSyncedAt: now, clearError: true);
          final remaining = (await _db.fetchPendingOutbox(limit: 1)).length;
          _updateStatus(
            SyncStatus(
              phase: SyncPhase.synced,
              queuedCount: remaining,
              lastSyncedAt: now,
              isOnline: _isOnline,
            ),
          );
        } catch (e) {
          _consecutiveFailures++;
          final msg = e.toString();
          await _db.updateSyncCursor(lastError: msg);
          _updateStatus(
            _currentStatus.copyWith(
              phase: _isOnline ? SyncPhase.error : SyncPhase.offline,
              lastError: msg,
              isOnline: _isOnline,
            ),
          );
          _scheduleBackoffRetry();
          _pendingAnotherPass = false;
        }
      } while (_pendingAnotherPass && _isOnline);
    } finally {
      _isSyncing = false;
      _activeSyncFuture = null;
    }
  }

  Future<void> _pushOutbox(RemoteSyncDataSource remote) async {
    while (true) {
      final batch = await _db.fetchPendingOutbox(limit: 50);
      if (batch.isEmpty) return;

      for (final entry in batch) {
        final payload = Map<String, dynamic>.from(jsonDecode(entry.payload) as Map);
        try {
          final res = await remote.pushMutation(
            tableName: entry.targetTable,
            rowId: entry.rowId,
            operation: entry.operation,
            baseVersion: entry.baseVersion,
            payload: payload,
          );

          switch (res.status) {
            case 'applied':
              if (res.row != null) {
                await _db.upsertRemoteRow(entry.targetTable, res.row!);
              }
              await _db.deleteOutboxEntry(entry.seq);

            case 'conflict_forked':
              // Note blocks conflict rule: keep BOTH copies so writing is never lost.
              if (res.serverRow != null) {
                await _db.upsertRemoteRow(entry.targetTable, res.serverRow!);
              }
              if (res.forkedRow != null) {
                await _db.upsertRemoteRow(entry.targetTable, res.forkedRow!);
              }
              await _db.deleteOutboxEntry(entry.seq);

            case 'version_conflict':
              // Other tables: rebase latest local intent on top of current server version.
              final serverRow = res.serverRow;
              if (serverRow == null) {
                await _db.deleteOutboxEntry(entry.seq);
                break;
              }
              await _db.upsertRemoteRow(entry.targetTable, serverRow);
              final serverVersion = (serverRow['version'] as num?)?.toInt() ?? 1;
              final rebasedPayload = Map<String, dynamic>.from(serverRow)
                ..addAll(payload)
                ..['version'] = serverVersion + 1;

              final retryRes = await remote.pushMutation(
                tableName: entry.targetTable,
                rowId: entry.rowId,
                operation: entry.operation,
                baseVersion: serverVersion,
                payload: rebasedPayload,
              );
              if (retryRes.status == 'applied' && retryRes.row != null) {
                await _db.upsertRemoteRow(entry.targetTable, retryRes.row!);
                await _db.deleteOutboxEntry(entry.seq);
              } else {
                await _db.recordOutboxAttempt(
                  entry.seq,
                  'Repeated version conflict on ${entry.targetTable}/${entry.rowId}',
                );
                throw StateError('Conflict persisted for ${entry.targetTable}/${entry.rowId}');
              }
          }
        } catch (e) {
          await _db.recordOutboxAttempt(entry.seq, e.toString());
          rethrow;
        }
      }
    }
  }

  Future<void> _pullIncremental(RemoteSyncDataSource remote) async {
    final state = await _db.getSyncState();
    final changes = await remote.pullSince(state.lastServerSeq);
    var maxSeq = state.lastServerSeq;

    for (final entry in changes.entries) {
      final tableName = entry.key;
      for (final row in entry.value) {
        await _db.upsertRemoteRow(tableName, row);
        final seq = (row['server_seq'] as num?)?.toInt() ?? 0;
        if (seq > maxSeq) maxSeq = seq;
      }
    }

    if (maxSeq > state.lastServerSeq) {
      await _db.updateSyncCursor(lastServerSeq: maxSeq);
    }
  }

  void _scheduleBackoffRetry() {
    _retryTimer?.cancel();
    if (!_isOnline || _consecutiveFailures > 6) return;
    final seconds = min(60, pow(2, _consecutiveFailures).toInt());
    _retryTimer = Timer(Duration(seconds: seconds), () {
      if (_isOnline) unawaited(syncNow());
    });
  }

  void _emitPhase(SyncPhase phase) {
    _updateStatus(_currentStatus.copyWith(phase: phase, isOnline: _isOnline));
  }

  void _updateStatus(SyncStatus next) {
    _currentStatus = next;
    if (!_statusController.isClosed) {
      _statusController.add(next);
    }
  }

  Future<void> dispose() async {
    _retryTimer?.cancel();
    _pullDebounce?.cancel();
    await _outboxSub?.cancel();
    await _connSub?.cancel();
    await _realtimeSub?.cancel();
    await _statusController.close();
  }
}
