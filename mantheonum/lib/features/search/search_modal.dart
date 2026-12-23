import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/repositories/search_export_repository.dart';

Future<void> showGlobalSearchModal(
  BuildContext context,
  WidgetRef ref, {
  required void Function(SearchHit hit) onSelectHit,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _SearchDialog(onSelectHit: onSelectHit),
  );
}

class _SearchDialog extends ConsumerStatefulWidget {
  const _SearchDialog({required this.onSelectHit});
  final void Function(SearchHit hit) onSelectHit;

  @override
  ConsumerState<_SearchDialog> createState() => _SearchDialogState();
}

class _SearchDialogState extends ConsumerState<_SearchDialog> {
  final _controller = TextEditingController();
  List<SearchHit> _hits = const [];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String q) async {
    final hits = await ref.read(searchExportRepositoryProvider).search(q);
    if (mounted) setState(() => _hits = hits);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: MantheonumColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: MantheonumColors.border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 460),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                controller: _controller,
                autofocus: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search tasks, folders, links, notes, blocks, #tags...',
                ),
                onChanged: _runSearch,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: _hits.isEmpty
                    ? Center(
                        child: Text(
                          _controller.text.isEmpty
                              ? 'Instant local search — works fully offline'
                              : 'No matches found.',
                          style: const TextStyle(color: MantheonumColors.textSecondary),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _hits.length,
                        itemBuilder: (_, idx) {
                          final hit = _hits[idx];
                          return ListTile(
                            leading: Icon(_iconFor(hit.kind), color: MantheonumColors.sky, size: 18),
                            title: Text(hit.title),
                            subtitle: Text(hit.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                            onTap: () {
                              Navigator.pop(context);
                              widget.onSelectHit(hit);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconFor(String kind) => switch (kind) {
        'task' => Icons.check_circle_outline,
        'folder' => Icons.folder_outlined,
        'block' => Icons.notes,
        'tag' => Icons.tag,
        _ => Icons.link,
      };
}
