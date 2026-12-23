import 'dart:convert';

import '../local/app_database.dart';

class SearchHit {
  const SearchHit({
    required this.kind, // 'task' | 'folder' | 'item' | 'block' | 'tag'
    required this.id,
    required this.title,
    required this.subtitle,
    this.folderId,
    this.itemId,
  });

  final String kind;
  final String id;
  final String title;
  final String subtitle;
  final String? folderId;
  final String? itemId;
}

/// Instant local-only search (`Ctrl+K` / `Cmd+K`) and workspace JSON export.
class SearchExportRepository {
  SearchExportRepository(this._db);

  final AppDatabase _db;

  Future<List<SearchHit>> search(String rawQuery) async {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return [];

    final hits = <SearchHit>[];

    final tasks = await (_db.select(_db.tasks)..where((t) => t.deletedAt.isNull())).get();
    for (final t in tasks) {
      if (t.title.toLowerCase().contains(q) || t.notes.toLowerCase().contains(q)) {
        hits.add(SearchHit(
          kind: 'task',
          id: t.id,
          title: t.title,
          subtitle: '${t.kind.toUpperCase()} • ${t.startDate}',
        ));
      }
    }

    final folders = await (_db.select(_db.folders)..where((f) => f.deletedAt.isNull())).get();
    for (final f in folders) {
      if (f.name.toLowerCase().contains(q)) {
        hits.add(SearchHit(
          kind: 'folder',
          id: f.id,
          title: f.name,
          subtitle: f.isInbox ? 'Protected Inbox' : 'Folder',
          folderId: f.id,
        ));
      }
    }

    final items = await (_db.select(_db.items)..where((i) => i.deletedAt.isNull())).get();
    for (final i in items) {
      final matches = i.title.toLowerCase().contains(q) ||
          (i.url?.toLowerCase().contains(q) ?? false) ||
          (i.domain?.toLowerCase().contains(q) ?? false);
      if (matches) {
        hits.add(SearchHit(
          kind: 'item',
          id: i.id,
          title: i.title,
          subtitle: i.type == 'link' ? (i.domain ?? i.url ?? 'Link') : i.type.toUpperCase(),
          folderId: i.folderId,
          itemId: i.id,
        ));
      }
    }

    final blocks = await (_db.select(_db.blocks)..where((b) => b.deletedAt.isNull())).get();
    for (final b in blocks) {
      if (b.contentJson.toLowerCase().contains(q)) {
        hits.add(SearchHit(
          kind: 'block',
          id: b.id,
          title: 'Note block (${b.type})',
          subtitle: b.contentJson.length > 80 ? '${b.contentJson.substring(0, 80)}…' : b.contentJson,
          itemId: b.itemId,
        ));
      }
    }

    final tags = await (_db.select(_db.tags)..where((t) => t.deletedAt.isNull())).get();
    final cleanTagQuery = q.startsWith('#') ? q.substring(1) : q;
    for (final tag in tags) {
      if (tag.name.toLowerCase().contains(cleanTagQuery)) {
        hits.add(SearchHit(
          kind: 'tag',
          id: tag.id,
          title: '#${tag.name}',
          subtitle: 'Tag',
        ));
      }
    }

    return hits;
  }

  /// Exports all active local entities and sync cursor as formatted JSON.
  Future<String> exportWorkspaceJson() async {
    final tasks = await _db.select(_db.tasks).get();
    final logs = await _db.select(_db.taskLogs).get();
    final folders = await _db.select(_db.folders).get();
    final items = await _db.select(_db.items).get();
    final blocks = await _db.select(_db.blocks).get();
    final tags = await _db.select(_db.tags).get();
    final itemTags = await _db.select(_db.itemTags).get();
    final syncState = await _db.getSyncState();

    final payload = {
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'schema_version': _db.schemaVersion,
      'last_server_seq': syncState.lastServerSeq,
      'tasks': tasks.map((e) => e.toJson()).toList(),
      'task_logs': logs.map((e) => e.toJson()).toList(),
      'folders': folders.map((e) => e.toJson()).toList(),
      'items': items.map((e) => e.toJson()).toList(),
      'blocks': blocks.map((e) => e.toJson()).toList(),
      'tags': tags.map((e) => e.toJson()).toList(),
      'item_tags': itemTags.map((e) => e.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }
}
