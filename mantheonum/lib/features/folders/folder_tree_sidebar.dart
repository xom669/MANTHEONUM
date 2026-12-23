import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/errors.dart';
import '../../data/local/app_database.dart';
import '../capture/capture_sheet.dart';

/// Collapsible Notion/Mindstone-style Favorites & Private folder tree sidebar
/// with cycle-safe drag-and-drop nesting, hover `+`, and `...` actions.
class FolderTreeSidebar extends ConsumerStatefulWidget {
  const FolderTreeSidebar({super.key, required this.onSelectFolder});
  final void Function(String folderId) onSelectFolder;

  @override
  ConsumerState<FolderTreeSidebar> createState() => _FolderTreeSidebarState();
}

class _FolderTreeSidebarState extends ConsumerState<FolderTreeSidebar> {
  final Set<String> _expanded = {};
  bool _favoritesOpen = true;
  bool _privateOpen = true;

  @override
  Widget build(BuildContext context) {
    final folders = ref.watch(foldersListProvider).valueOrNull ?? const <Folder>[];
    final selectedId = ref.watch(selectedFolderIdProvider);
    final favorites = folders.where((f) => f.favorite).toList();
    final roots = folders.where((f) => f.parentId == null).toList();

    return Container(
      color: MantheonumColors.rail,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Row(
            children: [
              Text('FOLDERS', style: MantheonumTheme.displayTitle(15)),
              const Spacer(),
              IconButton(
                tooltip: 'New root folder',
                icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                onPressed: () => _promptCreateFolder(null),
              ),
            ],
          ),
          _SectionHeader(
            title: 'FAVORITES',
            open: _favoritesOpen,
            onToggle: () => setState(() => _favoritesOpen = !_favoritesOpen),
          ),
          if (_favoritesOpen)
            for (final f in favorites)
              _buildFolderNode(f, folders, selectedId, 0),
          const SizedBox(height: 8),
          _SectionHeader(
            title: 'PRIVATE',
            open: _privateOpen,
            onToggle: () => setState(() => _privateOpen = !_privateOpen),
          ),
          if (_privateOpen)
            for (final f in roots)
              _buildFolderNode(f, folders, selectedId, 0),
        ],
      ),
    );
  }

  Widget _buildFolderNode(
    Folder folder,
    List<Folder> all,
    String? selectedId,
    int depth,
  ) {
    final children = all.where((f) => f.parentId == folder.id).toList();
    final isExpanded = _expanded.contains(folder.id);
    final isSelected = selectedId == folder.id;

    final row = DragTarget<String>(
      onAcceptWithDetails: (details) async {
        try {
          await ref.read(folderRepositoryProvider).moveFolder(details.data, folder.id);
        } on AppError catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
          }
        }
      },
      builder: (context, candidates, _) {
        final highlight = candidates.isNotEmpty;
        return Container(
          margin: EdgeInsets.only(left: depth * 14.0, top: 2),
          decoration: BoxDecoration(
            color: highlight
                ? MantheonumColors.purple.withValues(alpha: 0.25)
                : (isSelected ? MantheonumColors.raised : Colors.transparent),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  isExpanded ? Icons.expand_more : Icons.chevron_right,
                  size: 16,
                  color: MantheonumColors.textSecondary,
                ),
                onPressed: () => setState(() {
                  if (isExpanded) {
                    _expanded.remove(folder.id);
                  } else {
                    _expanded.add(folder.id);
                  }
                }),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => widget.onSelectFolder(folder.id),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      '${folder.icon} ${folder.name}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.add, size: 16),
                tooltip: 'Add inside folder',
                onSelected: (choice) {
                  if (choice == 'folder') {
                    _promptCreateFolder(folder.id);
                  } else {
                    showCaptureSheet(context, ref, folderId: folder.id, initialMode: choice);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'folder', child: Text('Sub-folder')),
                  PopupMenuItem(value: 'note', child: Text('New note')),
                  PopupMenuItem(value: 'link', child: Text('Save link')),
                ],
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_horiz, size: 16),
                onSelected: (action) => _handleAction(folder, action),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'fav',
                    child: Text(folder.favorite ? 'Remove favorite' : 'Add to favorites'),
                  ),
                  if (!folder.isInbox) const PopupMenuItem(value: 'rename', child: Text('Rename')),
                  if (!folder.isInbox) const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        );
      },
    );

    final draggable = folder.isInbox
        ? row
        : LongPressDraggable<String>(
            data: folder.id,
            feedback: Material(
              color: MantheonumColors.raised,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: Text('${folder.icon} ${folder.name}'),
              ),
            ),
            child: row,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        draggable,
        if (isExpanded)
          for (final child in children)
            _buildFolderNode(child, all, selectedId, depth + 1),
      ],
    );
  }

  Future<void> _promptCreateFolder(String? parentId) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Folder'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Folder name'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name != null && name.trim().isNotEmpty) {
      final created = await ref.read(folderRepositoryProvider).createFolder(
            name: name,
            parentId: parentId,
          );
      if (parentId != null) setState(() => _expanded.add(parentId));
      widget.onSelectFolder(created.id);
    }
  }

  Future<void> _handleAction(Folder folder, String action) async {
    final repo = ref.read(folderRepositoryProvider);
    try {
      switch (action) {
        case 'fav':
          await repo.toggleFolderFavorite(folder.id);
        case 'delete':
          await repo.softDeleteFolder(folder.id);
        case 'rename':
          final controller = TextEditingController(text: folder.name);
          final next = await showDialog<String>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Rename Folder'),
              content: TextField(controller: controller, autofocus: true),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, controller.text),
                  child: const Text('Save'),
                ),
              ],
            ),
          );
          controller.dispose();
          if (next != null && next.trim().isNotEmpty) {
            await repo.renameFolder(folder.id, next);
          }
      }
    } on AppError catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.open,
    required this.onToggle,
  });

  final String title;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              open ? Icons.expand_more : Icons.chevron_right,
              size: 14,
              color: MantheonumColors.textMuted,
            ),
            const SizedBox(width: 4),
            Text(title, style: MantheonumTheme.monoMetric(10, MantheonumColors.textMuted)),
          ],
        ),
      ),
    );
  }
}
