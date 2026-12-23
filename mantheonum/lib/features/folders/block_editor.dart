import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/local/app_database.dart';

/// Inline Notion-style block editor supporting `text`, `checklist`, and `code`
/// blocks, `/` insert menu, reorder, delete, and conflict-copy visibility.
class BlockEditor extends ConsumerWidget {
  const BlockEditor({super.key, required this.item});

  final Item item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocksStream = ref.watch(folderRepositoryProvider).watchBlocksForItem(item.id);
    return StreamBuilder<List<Block>>(
      stream: blocksStream,
      builder: (context, snapshot) {
        final blocks = snapshot.data ?? const [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(item.icon ?? '📝', style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(item.title, style: MantheonumTheme.displayTitle(22)),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Add block (/)',
                  icon: const Icon(Icons.add_box_outlined, color: MantheonumColors.sage),
                  onSelected: (type) {
                    final content = switch (type) {
                      'checklist' => {'text': '', 'checked': false},
                      'code' => {'code': '', 'language': 'dart'},
                      _ => {'text': ''},
                    };
                    ref.read(folderRepositoryProvider).addBlock(
                          itemId: item.id,
                          type: type,
                          content: content,
                        );
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'text', child: Text('/ Text block')),
                    PopupMenuItem(value: 'checklist', child: Text('/ Checklist item')),
                    PopupMenuItem(value: 'code', child: Text('/ Code block')),
                  ],
                ),
              ],
            ),
            if (item.type == 'link' && item.url != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: MantheonumColors.raised,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: MantheonumColors.sky.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.domain ?? 'Link',
                      style: MantheonumTheme.monoMetric(12, MantheonumColors.sky),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(item.url!, style: const TextStyle(fontSize: 13)),
                    if (item.previewStatus == 'unavailable')
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'Preview unavailable — domain and URL preserved safely.',
                          style: TextStyle(color: MantheonumColors.yellow, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Expanded(
              child: ListView.separated(
                itemCount: blocks.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, idx) => _BlockTile(block: blocks[idx]),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BlockTile extends ConsumerWidget {
  const _BlockTile({required this.block});
  final Block block;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final content = Map<String, dynamic>.from(jsonDecode(block.contentJson) as Map);
    final isConflictCopy = content.containsKey('conflictCopyOf');
    final repo = ref.read(folderRepositoryProvider);

    Widget editor;
    if (block.type == 'checklist') {
      final checked = content['checked'] == true;
      editor = Row(
        children: [
          Checkbox(
            value: checked,
            activeColor: MantheonumColors.sage,
            onChanged: (v) => repo.updateBlock(
              blockId: block.id,
              content: {...content, 'checked': v ?? false},
            ),
          ),
          Expanded(
            child: TextFormField(
              key: ValueKey('${block.id}-${block.version}'),
              initialValue: content['text'] as String? ?? '',
              decoration: const InputDecoration(
                hintText: 'Checklist item...',
                border: InputBorder.none,
              ),
              onFieldSubmitted: (text) => repo.updateBlock(
                blockId: block.id,
                content: {...content, 'text': text},
              ),
            ),
          ),
        ],
      );
    } else if (block.type == 'code') {
      editor = Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: MantheonumColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: MantheonumColors.border),
        ),
        child: TextFormField(
          key: ValueKey('${block.id}-${block.version}'),
          initialValue: content['code'] as String? ?? '',
          minLines: 2,
          maxLines: 12,
          style: MantheonumTheme.monoMetric(12, MantheonumColors.sage),
          decoration: const InputDecoration(
            hintText: '// Code...',
            border: InputBorder.none,
            filled: false,
          ),
          onFieldSubmitted: (code) => repo.updateBlock(
            blockId: block.id,
            content: {...content, 'code': code},
          ),
        ),
      );
    } else {
      editor = TextFormField(
        key: ValueKey('${block.id}-${block.version}'),
        initialValue: content['text'] as String? ?? '',
        minLines: 1,
        maxLines: 10,
        decoration: const InputDecoration(hintText: 'Type text...'),
        onFieldSubmitted: (text) => repo.updateBlock(
          blockId: block.id,
          content: {...content, 'text': text},
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isConflictCopy)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'Conflict copy kept so no edits were lost',
              style: MantheonumTheme.monoMetric(10, MantheonumColors.yellow),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: editor),
            IconButton(
              tooltip: 'Delete block',
              icon: const Icon(Icons.delete_outline, size: 16, color: MantheonumColors.textMuted),
              onPressed: () => repo.softDeleteBlock(block.id),
            ),
          ],
        ),
      ],
    );
  }
}
