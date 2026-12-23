import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/local/app_database.dart';
import '../capture/capture_sheet.dart';
import 'block_editor.dart';
import 'folder_tree_sidebar.dart';

class FoldersScreen extends ConsumerWidget {
  const FoldersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isWide = MediaQuery.of(context).size.width >= 900;
    final selectedFolderId = ref.watch(selectedFolderIdProvider);
    final selectedItemId = ref.watch(selectedItemIdProvider);
    final items = ref.watch(allItemsProvider).valueOrNull ?? const <Item>[];

    final filteredItems = selectedFolderId == null
        ? items
        : items.where((i) => i.folderId == selectedFolderId).toList();
    final activeItem = selectedItemId == null
        ? null
        : items.cast<Item?>().firstWhere((i) => i?.id == selectedItemId, orElse: () => null);

    final listPane = Container(
      color: MantheonumColors.surface,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('ITEMS', style: MantheonumTheme.displayTitle(15)),
              const Spacer(),
              IconButton(
                tooltip: 'Add note',
                icon: const Icon(Icons.note_add_outlined, size: 18),
                onPressed: () => showCaptureSheet(
                  context,
                  ref,
                  folderId: selectedFolderId,
                  initialMode: 'note',
                ),
              ),
              IconButton(
                tooltip: 'Save link',
                icon: const Icon(Icons.add_link, size: 18),
                onPressed: () => showCaptureSheet(
                  context,
                  ref,
                  folderId: selectedFolderId,
                  initialMode: 'link',
                ),
              ),
            ],
          ),
          Expanded(
            child: filteredItems.isEmpty
                ? const Center(
                    child: Text(
                      'This folder is empty.',
                      style: TextStyle(color: MantheonumColors.textSecondary),
                    ),
                  )
                : ListView.builder(
                    itemCount: filteredItems.length,
                    itemBuilder: (_, idx) {
                      final item = filteredItems[idx];
                      final selected = item.id == selectedItemId;
                      return ListTile(
                        selected: selected,
                        selectedTileColor: MantheonumColors.raised,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        leading: Text(item.icon ?? (item.type == 'link' ? '🔗' : '📝')),
                        title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(
                          item.type == 'link' ? (item.domain ?? 'Link') : item.type.toUpperCase(),
                          style: MantheonumTheme.monoMetric(10, MantheonumColors.textSecondary),
                        ),
                        onTap: () => ref.read(selectedItemIdProvider.notifier).state = item.id,
                      );
                    },
                  ),
          ),
        ],
      ),
    );

    final detailPane = Container(
      padding: const EdgeInsets.all(20),
      color: MantheonumColors.card,
      child: activeItem == null
          ? const Center(
              child: Text(
                'Select a note, link, or file to view and edit blocks.',
                style: TextStyle(color: MantheonumColors.textSecondary),
              ),
            )
          : BlockEditor(item: activeItem),
    );

    if (isWide) {
      return Row(
        children: [
          SizedBox(
            width: 260,
            child: FolderTreeSidebar(
              onSelectFolder: (id) {
                ref.read(selectedFolderIdProvider.notifier).state = id;
                ref.read(selectedItemIdProvider.notifier).state = null;
              },
            ),
          ),
          const VerticalDivider(width: 1),
          SizedBox(width: 280, child: listPane),
          const VerticalDivider(width: 1),
          Expanded(child: detailPane),
        ],
      );
    }

    // Mobile 2-step view
    if (activeItem != null) {
      return Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => ref.read(selectedItemIdProvider.notifier).state = null,
              icon: const Icon(Icons.arrow_back, size: 16),
              label: const Text('Back to folder'),
            ),
          ),
          Expanded(child: detailPane),
        ],
      );
    }

    return Column(
      children: [
        Expanded(
          child: FolderTreeSidebar(
            onSelectFolder: (id) => ref.read(selectedFolderIdProvider.notifier).state = id,
          ),
        ),
        const Divider(height: 1),
        Expanded(child: listPane),
      ],
    );
  }
}
