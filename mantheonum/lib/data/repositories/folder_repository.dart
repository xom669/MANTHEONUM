import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';

import '../../core/deterministic_id.dart';
import '../../core/errors.dart';
import '../../core/url_metadata.dart';
import '../local/app_database.dart';
import '../sync/sync_engine.dart';

/// Offline-first repository for hierarchical folders, links, notes, blocks,
/// 25 MB file attachments, and tags.
class FolderRepository {
  FolderRepository({
    required AppDatabase db,
    required SyncEngine syncEngine,
    required String Function() userIdProvider,
  })  : _db = db,
        _sync = syncEngine,
        _userIdProvider = userIdProvider;

  final AppDatabase _db;
  final SyncEngine _sync;
  final String Function() _userIdProvider;

  /// Ensures a protected `Inbox` folder exists locally on first run.
  Future<Folder> ensureInboxFolder() async {
    final existing = await (_db.select(_db.folders)
          ..where((f) => f.isInbox.equals(true) & f.deletedAt.isNull()))
        .getSingleOrNull();
    if (existing != null) return existing;

    return createFolder(
      name: 'Inbox',
      icon: '📥',
      color: '#6F63F6',
      isInbox: true,
    );
  }

  Stream<List<Folder>> watchFolders() {
    return (_db.select(_db.folders)
          ..where((f) => f.deletedAt.isNull())
          ..orderBy([(f) => OrderingTerm.asc(f.sortKey), (f) => OrderingTerm.asc(f.name)]))
        .watch();
  }

  Stream<List<Item>> watchItems({String? folderId}) {
    final query = _db.select(_db.items)..where((i) => i.deletedAt.isNull());
    if (folderId != null) {
      query.where((i) => i.folderId.equals(folderId));
    }
    query.orderBy([(i) => OrderingTerm.asc(i.sortKey), (i) => OrderingTerm.desc(i.updatedAt)]);
    return query.watch();
  }

  Stream<List<Block>> watchBlocksForItem(String itemId) {
    return (_db.select(_db.blocks)
          ..where((b) => b.itemId.equals(itemId) & b.deletedAt.isNull())
          ..orderBy([(b) => OrderingTerm.asc(b.sortKey), (b) => OrderingTerm.asc(b.createdAt)]))
        .watch();
  }

  Future<Folder> createFolder({
    required String name,
    String? parentId,
    String color = '#6F63F6',
    String icon = '📁',
    bool favorite = false,
    bool isInbox = false,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const ValidationError('Folder name cannot be empty.');
    }

    final id = DeterministicId.uuidv4();
    final userId = _userIdProvider();
    final now = DateTime.now().toUtc();
    final sortKey = now.millisecondsSinceEpoch.toString();

    final folder = await _db.runWithOutbox(
      targetTable: 'folders',
      rowId: id,
      operation: 'insert',
      baseVersion: 0,
      payload: {
        'id': id,
        'user_id': userId,
        'parent_id': parentId,
        'name': cleanName,
        'color': color,
        'icon': icon,
        'favorite': favorite,
        'is_inbox': isInbox,
        'sort_key': sortKey,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'version': 1,
      },
      writeLocal: () async {
        await _db.into(_db.folders).insert(
              FoldersCompanion.insert(
                id: id,
                userId: userId,
                parentId: Value(parentId),
                name: cleanName,
                color: Value(color),
                icon: Value(icon),
                favorite: Value(favorite),
                isInbox: Value(isInbox),
                sortKey: Value(sortKey),
                createdAt: now,
                updatedAt: now,
              ),
            );
        return (_db.select(_db.folders)..where((f) => f.id.equals(id))).getSingle();
      },
    );
    _sync.onLocalMutation();
    return folder;
  }

  Future<void> renameFolder(String folderId, String newName) async {
    final existing = await (_db.select(_db.folders)..where((f) => f.id.equals(folderId))).getSingle();
    if (existing.isInbox) throw const ProtectedInboxError();
    final cleanName = newName.trim();
    if (cleanName.isEmpty) throw const ValidationError('Folder name cannot be empty.');

    final now = DateTime.now().toUtc();
    final nextVersion = existing.version + 1;
    await _db.runWithOutbox(
      targetTable: 'folders',
      rowId: folderId,
      operation: 'update',
      baseVersion: existing.version,
      payload: {
        'id': folderId,
        'name': cleanName,
        'updated_at': now.toIso8601String(),
        'version': nextVersion,
      },
      writeLocal: () => (_db.update(_db.folders)..where((f) => f.id.equals(folderId))).write(
        FoldersCompanion(name: Value(cleanName), updatedAt: Value(now), version: Value(nextVersion)),
      ),
    );
    _sync.onLocalMutation();
  }

  Future<void> toggleFolderFavorite(String folderId) async {
    final existing = await (_db.select(_db.folders)..where((f) => f.id.equals(folderId))).getSingle();
    final nextFav = !existing.favorite;
    final now = DateTime.now().toUtc();
    final nextVersion = existing.version + 1;

    await _db.runWithOutbox(
      targetTable: 'folders',
      rowId: folderId,
      operation: 'update',
      baseVersion: existing.version,
      payload: {
        'id': folderId,
        'favorite': nextFav,
        'updated_at': now.toIso8601String(),
        'version': nextVersion,
      },
      writeLocal: () => (_db.update(_db.folders)..where((f) => f.id.equals(folderId))).write(
        FoldersCompanion(favorite: Value(nextFav), updatedAt: Value(now), version: Value(nextVersion)),
      ),
    );
    _sync.onLocalMutation();
  }

  Future<void> setFolderIcon(String folderId, String emoji) async {
    final existing = await (_db.select(_db.folders)..where((f) => f.id.equals(folderId))).getSingle();
    final now = DateTime.now().toUtc();
    final nextVersion = existing.version + 1;
    await _db.runWithOutbox(
      targetTable: 'folders',
      rowId: folderId,
      operation: 'update',
      baseVersion: existing.version,
      payload: {
        'id': folderId,
        'icon': emoji,
        'updated_at': now.toIso8601String(),
        'version': nextVersion,
      },
      writeLocal: () => (_db.update(_db.folders)..where((f) => f.id.equals(folderId))).write(
        FoldersCompanion(icon: Value(emoji), updatedAt: Value(now), version: Value(nextVersion)),
      ),
    );
    _sync.onLocalMutation();
  }

  /// Moves a folder under [newParentId] while preventing self/descendant cycles.
  Future<void> moveFolder(String folderId, String? newParentId) async {
    if (folderId == newParentId) throw const FolderCycleError();
    final allFolders = await (_db.select(_db.folders)..where((f) => f.deletedAt.isNull())).get();
    final byId = {for (final f in allFolders) f.id: f};

    var cursor = newParentId;
    while (cursor != null) {
      if (cursor == folderId) throw const FolderCycleError();
      cursor = byId[cursor]?.parentId;
    }

    final existing = byId[folderId];
    if (existing == null) return;
    final now = DateTime.now().toUtc();
    final nextVersion = existing.version + 1;

    await _db.runWithOutbox(
      targetTable: 'folders',
      rowId: folderId,
      operation: 'update',
      baseVersion: existing.version,
      payload: {
        'id': folderId,
        'parent_id': newParentId,
        'updated_at': now.toIso8601String(),
        'version': nextVersion,
      },
      writeLocal: () => (_db.update(_db.folders)..where((f) => f.id.equals(folderId))).write(
        FoldersCompanion(
          parentId: Value(newParentId),
          updatedAt: Value(now),
          version: Value(nextVersion),
        ),
      ),
    );
    _sync.onLocalMutation();
  }

  Future<void> softDeleteFolder(String folderId) async {
    final existing = await (_db.select(_db.folders)..where((f) => f.id.equals(folderId))).getSingle();
    if (existing.isInbox) throw const ProtectedInboxError();
    final now = DateTime.now().toUtc();
    final nextVersion = existing.version + 1;

    await _db.runWithOutbox(
      targetTable: 'folders',
      rowId: folderId,
      operation: 'delete',
      baseVersion: existing.version,
      payload: {
        'id': folderId,
        'deleted_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'version': nextVersion,
      },
      writeLocal: () => (_db.update(_db.folders)..where((f) => f.id.equals(folderId))).write(
        FoldersCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          version: Value(nextVersion),
        ),
      ),
    );
    _sync.onLocalMutation();
  }

  Future<Item> createLinkItem({
    required String rawUrl,
    String? folderId,
    String? title,
  }) async {
    final targetFolder = folderId ?? (await ensureInboxFolder()).id;
    final meta = UrlMetadata.inspect(rawUrl);
    final id = DeterministicId.uuidv4();
    final userId = _userIdProvider();
    final now = DateTime.now().toUtc();
    final finalTitle = (title != null && title.trim().isNotEmpty) ? title.trim() : meta.suggestedTitle;
    final sortKey = now.millisecondsSinceEpoch.toString();

    final item = await _db.runWithOutbox(
      targetTable: 'items',
      rowId: id,
      operation: 'insert',
      baseVersion: 0,
      payload: {
        'id': id,
        'user_id': userId,
        'folder_id': targetFolder,
        'type': 'link',
        'title': finalTitle,
        'url': meta.normalizedUrl,
        'source': meta.source,
        'domain': meta.domain,
        'preview_status': meta.previewStatus,
        'sort_key': sortKey,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'version': 1,
      },
      writeLocal: () async {
        await _db.into(_db.items).insert(
              ItemsCompanion.insert(
                id: id,
                userId: userId,
                folderId: targetFolder,
                type: 'link',
                title: Value(finalTitle),
                url: Value(meta.normalizedUrl),
                source: Value(meta.source),
                domain: Value(meta.domain),
                previewStatus: Value(meta.previewStatus),
                sortKey: Value(sortKey),
                createdAt: now,
                updatedAt: now,
              ),
            );
        return (_db.select(_db.items)..where((i) => i.id.equals(id))).getSingle();
      },
    );
    _sync.onLocalMutation();
    return item;
  }

  Future<Item> createNoteItem({
    required String title,
    String? folderId,
    String initialBody = '',
  }) async {
    final targetFolder = folderId ?? (await ensureInboxFolder()).id;
    final id = DeterministicId.uuidv4();
    final userId = _userIdProvider();
    final now = DateTime.now().toUtc();
    final cleanTitle = title.trim().isEmpty ? 'Untitled note' : title.trim();
    final sortKey = now.millisecondsSinceEpoch.toString();

    final item = await _db.runWithOutbox(
      targetTable: 'items',
      rowId: id,
      operation: 'insert',
      baseVersion: 0,
      payload: {
        'id': id,
        'user_id': userId,
        'folder_id': targetFolder,
        'type': 'note',
        'title': cleanTitle,
        'preview_status': 'none',
        'icon': '📝',
        'sort_key': sortKey,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'version': 1,
      },
      writeLocal: () async {
        await _db.into(_db.items).insert(
              ItemsCompanion.insert(
                id: id,
                userId: userId,
                folderId: targetFolder,
                type: 'note',
                title: Value(cleanTitle),
                icon: const Value('📝'),
                sortKey: Value(sortKey),
                createdAt: now,
                updatedAt: now,
              ),
            );
        return (_db.select(_db.items)..where((i) => i.id.equals(id))).getSingle();
      },
    );

    await addBlock(
      itemId: id,
      type: 'text',
      content: {'text': initialBody},
    );
    _sync.onLocalMutation();
    return item;
  }

  /// Validates and registers a file attachment up to 25 MB.
  Future<Item> attachFile({
    required File file,
    required String fileName,
    String? folderId,
    String? mimeType,
  }) async {
    final sizeBytes = await file.length();
    if (sizeBytes > AppDatabase.maxAttachmentBytes) {
      throw const FileTooLargeError(AppDatabase.maxAttachmentBytes);
    }

    final targetFolder = folderId ?? (await ensureInboxFolder()).id;
    final id = DeterministicId.uuidv4();
    final userId = _userIdProvider();
    final now = DateTime.now().toUtc();
    final sortKey = now.millisecondsSinceEpoch.toString();

    final item = await _db.runWithOutbox(
      targetTable: 'items',
      rowId: id,
      operation: 'insert',
      baseVersion: 0,
      payload: {
        'id': id,
        'user_id': userId,
        'folder_id': targetFolder,
        'type': 'file',
        'title': fileName,
        'file_path': file.path,
        'mime_type': mimeType,
        'size_bytes': sizeBytes,
        'preview_status': 'none',
        'icon': '📎',
        'sort_key': sortKey,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'version': 1,
      },
      writeLocal: () async {
        await _db.into(_db.items).insert(
              ItemsCompanion.insert(
                id: id,
                userId: userId,
                folderId: targetFolder,
                type: 'file',
                title: Value(fileName),
                filePath: Value(file.path),
                mimeType: Value(mimeType),
                sizeBytes: Value(sizeBytes),
                icon: const Value('📎'),
                sortKey: Value(sortKey),
                createdAt: now,
                updatedAt: now,
              ),
            );
        return (_db.select(_db.items)..where((i) => i.id.equals(id))).getSingle();
      },
    );
    _sync.onLocalMutation();
    return item;
  }

  Future<Block> addBlock({
    required String itemId,
    required String type, // 'text' | 'checklist' | 'code'
    required Map<String, dynamic> content,
    String? sortKey,
  }) async {
    final id = DeterministicId.uuidv4();
    final userId = _userIdProvider();
    final now = DateTime.now().toUtc();
    final key = sortKey ?? now.microsecondsSinceEpoch.toString();
    final contentJson = jsonEncode(content);

    final block = await _db.runWithOutbox(
      targetTable: 'blocks',
      rowId: id,
      operation: 'insert',
      baseVersion: 0,
      payload: {
        'id': id,
        'user_id': userId,
        'item_id': itemId,
        'type': type,
        'content': content,
        'sort_key': key,
        'created_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'version': 1,
      },
      writeLocal: () async {
        await _db.into(_db.blocks).insert(
              BlocksCompanion.insert(
                id: id,
                userId: userId,
                itemId: itemId,
                type: type,
                contentJson: Value(contentJson),
                sortKey: Value(key),
                createdAt: now,
                updatedAt: now,
              ),
            );
        return (_db.select(_db.blocks)..where((b) => b.id.equals(id))).getSingle();
      },
    );
    _sync.onLocalMutation();
    return block;
  }

  Future<void> updateBlock({
    required String blockId,
    required Map<String, dynamic> content,
    String? sortKey,
  }) async {
    final existing = await (_db.select(_db.blocks)..where((b) => b.id.equals(blockId))).getSingle();
    final now = DateTime.now().toUtc();
    final nextVersion = existing.version + 1;
    final contentJson = jsonEncode(content);

    await _db.runWithOutbox(
      targetTable: 'blocks',
      rowId: blockId,
      operation: 'update',
      baseVersion: existing.version,
      payload: {
        'id': blockId,
        'item_id': existing.itemId,
        'type': existing.type,
        'content': content,
        'sort_key': sortKey ?? existing.sortKey,
        'updated_at': now.toIso8601String(),
        'version': nextVersion,
      },
      writeLocal: () => (_db.update(_db.blocks)..where((b) => b.id.equals(blockId))).write(
        BlocksCompanion(
          contentJson: Value(contentJson),
          sortKey: Value(sortKey ?? existing.sortKey),
          updatedAt: Value(now),
          version: Value(nextVersion),
        ),
      ),
    );
    _sync.onLocalMutation();
  }

  Future<void> softDeleteBlock(String blockId) async {
    final existing = await (_db.select(_db.blocks)..where((b) => b.id.equals(blockId))).getSingle();
    final now = DateTime.now().toUtc();
    final nextVersion = existing.version + 1;
    await _db.runWithOutbox(
      targetTable: 'blocks',
      rowId: blockId,
      operation: 'delete',
      baseVersion: existing.version,
      payload: {
        'id': blockId,
        'deleted_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
        'version': nextVersion,
      },
      writeLocal: () => (_db.update(_db.blocks)..where((b) => b.id.equals(blockId))).write(
        BlocksCompanion(
          deletedAt: Value(now),
          updatedAt: Value(now),
          version: Value(nextVersion),
        ),
      ),
    );
    _sync.onLocalMutation();
  }

  /// Duplicates an item together with all active blocks.
  Future<Item> duplicateItem(String itemId) async {
    final original = await (_db.select(_db.items)..where((i) => i.id.equals(itemId))).getSingle();
    final origBlocks = await (_db.select(_db.blocks)
          ..where((b) => b.itemId.equals(itemId) & b.deletedAt.isNull()))
        .get();

    final copy = original.type == 'link' && original.url != null
        ? await createLinkItem(
            rawUrl: original.url!,
            folderId: original.folderId,
            title: '${original.title} (Copy)',
          )
        : await createNoteItem(
            title: '${original.title} (Copy)',
            folderId: original.folderId,
          );

    for (final b in origBlocks) {
      final decoded = Map<String, dynamic>.from(jsonDecode(b.contentJson) as Map);
      await addBlock(
        itemId: copy.id,
        type: b.type,
        content: decoded,
        sortKey: b.sortKey,
      );
    }
    return copy;
  }
}
