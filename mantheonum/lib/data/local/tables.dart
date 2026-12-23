import 'package:drift/drift.dart';

/// Shared sync metadata columns on every synced table.
mixin SyncColumns on Table {
  TextColumn get id => text()();
  TextColumn get userId => text().named('user_id')();
  DateTimeColumn get createdAt => dateTime().named('created_at')();
  DateTimeColumn get updatedAt => dateTime().named('updated_at')();
  DateTimeColumn get deletedAt => dateTime().named('deleted_at').nullable()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  IntColumn get serverSeq => integer().named('server_seq').withDefault(const Constant(0))();

  @override
  Set<Column> get primaryKey => {id};
}

class Tasks extends Table with SyncColumns {
  TextColumn get title => text()();
  TextColumn get notes => text().withDefault(const Constant(''))();
  /// 'once' | 'range' | 'daily'
  TextColumn get kind => text()();
  /// Local calendar date YYYY-MM-DD
  TextColumn get startDate => text().named('start_date')();
  /// Null for ongoing daily tasks
  TextColumn get endDate => text().named('end_date').nullable()();
  /// Local wall-clock HH:mm (null = no reminder)
  TextColumn get remindTime => text().named('remind_time').nullable()();
  TextColumn get sortKey => text().named('sort_key').withDefault(const Constant('0000'))();
}

@TableIndex(name: 'idx_task_logs_unique_day', columns: {#taskId, #logDate}, unique: true)
class TaskLogs extends Table with SyncColumns {
  TextColumn get taskId => text().named('task_id')();
  TextColumn get logDate => text().named('log_date')();
  /// 'pending' | 'done' | 'skipped'
  TextColumn get status => text().withDefault(const Constant('pending'))();
  DateTimeColumn get snoozedUntil => dateTime().named('snoozed_until').nullable()();
  DateTimeColumn get completedAt => dateTime().named('completed_at').nullable()();
}

@TableIndex(name: 'idx_folders_parent', columns: {#parentId})
class Folders extends Table with SyncColumns {
  TextColumn get parentId => text().named('parent_id').nullable()();
  TextColumn get name => text()();
  TextColumn get color => text().withDefault(const Constant('#6F63F6'))();
  TextColumn get icon => text().withDefault(const Constant('folder'))();
  BoolColumn get favorite => boolean().withDefault(const Constant(false))();
  BoolColumn get isInbox => boolean().named('is_inbox').withDefault(const Constant(false))();
  TextColumn get sortKey => text().named('sort_key').withDefault(const Constant('0000'))();
}

@TableIndex(name: 'idx_items_folder', columns: {#folderId})
class Items extends Table with SyncColumns {
  TextColumn get folderId => text().named('folder_id')();
  /// 'link' | 'note' | 'file'
  TextColumn get type => text()();
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get url => text().nullable()();
  TextColumn get source => text().nullable()();
  TextColumn get domain => text().nullable()();
  /// 'none' | 'pending' | 'ok' | 'unavailable'
  TextColumn get previewStatus => text().named('preview_status').withDefault(const Constant('none'))();
  TextColumn get thumbnailUrl => text().named('thumbnail_url').nullable()();
  TextColumn get filePath => text().named('file_path').nullable()();
  TextColumn get mimeType => text().named('mime_type').nullable()();
  IntColumn get sizeBytes => integer().named('size_bytes').nullable()();
  TextColumn get icon => text().nullable()();
  BoolColumn get favorite => boolean().withDefault(const Constant(false))();
  TextColumn get sortKey => text().named('sort_key').withDefault(const Constant('0000'))();
}

@TableIndex(name: 'idx_blocks_item', columns: {#itemId})
class Blocks extends Table with SyncColumns {
  TextColumn get itemId => text().named('item_id')();
  /// 'text' | 'checklist' | 'code'
  TextColumn get type => text()();
  /// JSON string: text={text}, checklist={text, checked}, code={code, language}
  TextColumn get contentJson => text().named('content').withDefault(const Constant('{}'))();
  TextColumn get sortKey => text().named('sort_key').withDefault(const Constant('0000'))();
}

class Tags extends Table with SyncColumns {
  TextColumn get name => text()();
}

class ItemTags extends Table with SyncColumns {
  TextColumn get itemId => text().named('item_id')();
  TextColumn get tagId => text().named('tag_id')();
}

/// Local-only ordered outbox queue. Written atomically in the same SQLite
/// transaction as every entity mutation.
class OutboxEntries extends Table {
  @override
  String get tableName => 'outbox';

  IntColumn get seq => integer().autoIncrement()();
  TextColumn get targetTable => text().named('table_name')();
  TextColumn get rowId => text().named('row_id')();
  /// 'insert' | 'update' | 'delete'
  TextColumn get operation => text()();
  IntColumn get baseVersion => integer().named('base_version').withDefault(const Constant(0))();
  TextColumn get payload => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().named('last_error').nullable()();
  DateTimeColumn get createdAt => dateTime().named('created_at')();
}

/// Local-only sync cursor state (`id = 'primary'`).
class SyncStateRows extends Table {
  @override
  String get tableName => 'sync_state';

  TextColumn get id => text()();
  IntColumn get lastServerSeq => integer().named('last_server_seq').withDefault(const Constant(0))();
  DateTimeColumn get lastSyncedAt => dateTime().named('last_synced_at').nullable()();
  TextColumn get lastError => text().named('last_error').nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
