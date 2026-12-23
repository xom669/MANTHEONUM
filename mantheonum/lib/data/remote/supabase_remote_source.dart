import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors.dart';
import '../local/app_database.dart';
import 'supabase_config.dart';

/// Result returned by Postgres RPC `apply_sync_mutation`.
class RemoteMutationResult {
  const RemoteMutationResult({
    required this.status,
    this.row,
    this.serverRow,
    this.forkedRow,
  });

  /// 'applied' | 'conflict_forked' | 'version_conflict'
  final String status;
  final Map<String, dynamic>? row;
  final Map<String, dynamic>? serverRow;
  final Map<String, dynamic>? forkedRow;
}

/// Abstract remote data source so SyncEngine can be unit-tested cleanly without
/// a live network connection.
abstract class RemoteSyncDataSource {
  bool get isConfigured;
  String? get currentUserId;

  Future<RemoteMutationResult> pushMutation({
    required String tableName,
    required String rowId,
    required String operation,
    required int baseVersion,
    required Map<String, dynamic> payload,
  });

  Future<Map<String, List<Map<String, dynamic>>>> pullSince(int lastServerSeq);

  Stream<String> watchChangeSignals();

  Future<String> uploadAttachment({
    required String itemId,
    required String fileName,
    required File file,
  });
}

class SupabaseRemoteDataSource implements RemoteSyncDataSource {
  SupabaseRemoteDataSource(this._client);

  static const List<String> syncedTables = [
    'tasks',
    'task_logs',
    'folders',
    'items',
    'blocks',
    'tags',
    'item_tags',
  ];

  final SupabaseClient _client;

  @override
  bool get isConfigured => SupabaseConfig.isConfigured;

  @override
  String? get currentUserId => _client.auth.currentUser?.id;

  @override
  Future<RemoteMutationResult> pushMutation({
    required String tableName,
    required String rowId,
    required String operation,
    required int baseVersion,
    required Map<String, dynamic> payload,
  }) async {
    try {
      final response = await _client.rpc(
        'apply_sync_mutation',
        params: {
          'p_table_name': tableName,
          'p_row_id': rowId,
          'p_operation': operation,
          'p_base_version': baseVersion,
          'p_payload': payload,
        },
      );
      final map = Map<String, dynamic>.from(response as Map);
      return RemoteMutationResult(
        status: map['status'] as String,
        row: map['row'] == null ? null : Map<String, dynamic>.from(map['row'] as Map),
        serverRow: map['server_row'] == null
            ? null
            : Map<String, dynamic>.from(map['server_row'] as Map),
        forkedRow: map['forked_row'] == null
            ? null
            : Map<String, dynamic>.from(map['forked_row'] as Map),
      );
    } on SocketException catch (e) {
      throw SyncNetworkError('No network connection while pushing $tableName.', e);
    } on PostgrestException catch (e) {
      throw SyncNetworkError('Sync push failed (${e.code}): ${e.message}', e);
    }
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> pullSince(int lastServerSeq) async {
    final uid = currentUserId;
    if (uid == null) {
      return {};
    }

    final result = <String, List<Map<String, dynamic>>>{};
    try {
      for (final table in syncedTables) {
        final rows = await _client
            .from(table)
            .select()
            .eq('user_id', uid)
            .gt('server_seq', lastServerSeq)
            .order('server_seq', ascending: true);
        result[table] = rows.map((r) => Map<String, dynamic>.from(r)).toList();
      }
      return result;
    } on SocketException catch (e) {
      throw SyncNetworkError('No network connection while pulling updates.', e);
    } on PostgrestException catch (e) {
      throw SyncNetworkError('Sync pull failed (${e.code}): ${e.message}', e);
    }
  }

  @override
  Stream<String> watchChangeSignals() {
    final controller = StreamController<String>.broadcast();
    final uid = currentUserId;
    if (uid == null) {
      return controller.stream;
    }

    final channel = _client.channel('mantheonum-sync-$uid');
    for (final table in syncedTables) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: table,
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'user_id',
          value: uid,
        ),
        callback: (_) {
          if (!controller.isClosed) {
            controller.add(table);
          }
        },
      );
    }
    channel.subscribe();

    controller.onCancel = () async {
      await _client.removeChannel(channel);
      await controller.close();
    };
    return controller.stream;
  }

  @override
  Future<String> uploadAttachment({
    required String itemId,
    required String fileName,
    required File file,
  }) async {
    final uid = currentUserId;
    if (uid == null) {
      throw const SyncNetworkError('Sign in to upload file attachments.');
    }
    final size = await file.length();
    if (size > AppDatabase.maxAttachmentBytes) {
      throw const FileTooLargeError(AppDatabase.maxAttachmentBytes);
    }

    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final storagePath = '$uid/$itemId/$safeName';
    await _client.storage.from(SupabaseConfig.storageBucket).upload(
          storagePath,
          file,
          fileOptions: const FileOptions(upsert: true),
        );
    return storagePath;
  }
}
