import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/errors.dart';
import '../../core/url_metadata.dart';

Future<void> showCaptureSheet(
  BuildContext context,
  WidgetRef ref, {
  String? folderId,
  String? initialUrl,
  String initialMode = 'link',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: MantheonumColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => _CaptureForm(
      initialFolderId: folderId,
      initialUrl: initialUrl,
      initialMode: initialMode,
    ),
  );
}

class _CaptureForm extends ConsumerStatefulWidget {
  const _CaptureForm({
    this.initialFolderId,
    this.initialUrl,
    required this.initialMode,
  });

  final String? initialFolderId;
  final String? initialUrl;
  final String initialMode;

  @override
  ConsumerState<_CaptureForm> createState() => _CaptureFormState();
}

class _CaptureFormState extends ConsumerState<_CaptureForm> {
  late String _mode = widget.initialMode;
  late final _urlController = TextEditingController(text: widget.initialUrl ?? '');
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  String? _selectedFolderId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedFolderId = widget.initialFolderId;
  }

  @override
  void dispose() {
    _urlController.dispose();
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _error = null);
    final repo = ref.read(folderRepositoryProvider);
    try {
      if (_mode == 'link') {
        if (_urlController.text.trim().isEmpty) {
          setState(() => _error = 'Enter a URL to capture.');
          return;
        }
        await repo.createLinkItem(
          rawUrl: _urlController.text,
          folderId: _selectedFolderId,
          title: _titleController.text,
        );
      } else {
        await repo.createNoteItem(
          title: _titleController.text,
          folderId: _selectedFolderId,
          initialBody: _bodyController.text,
        );
      }
      if (mounted) Navigator.pop(context);
    } on AppError catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _pickAndAttachFile() async {
    setState(() => _error = null);
    final result = await FilePicker.platform.pickFiles();
    final picked = result?.files.single;
    if (picked?.path == null) return;
    try {
      await ref.read(folderRepositoryProvider).attachFile(
            file: File(picked!.path!),
            fileName: picked.name,
            folderId: _selectedFolderId,
          );
      if (mounted) Navigator.pop(context);
    } on AppError catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final folders = ref.watch(foldersListProvider).valueOrNull ?? [];
    final preview = _urlController.text.trim().isNotEmpty
        ? UrlMetadata.inspect(_urlController.text)
        : null;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('QUICK CAPTURE', style: MantheonumTheme.displayTitle(20)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Link'),
                selected: _mode == 'link',
                onSelected: (_) => setState(() => _mode = 'link'),
              ),
              ChoiceChip(
                label: const Text('Note'),
                selected: _mode == 'note',
                onSelected: (_) => setState(() => _mode = 'note'),
              ),
              ActionChip(
                avatar: const Icon(Icons.attach_file, size: 16),
                label: const Text('File (<= 25 MB)'),
                onPressed: _pickAndAttachFile,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_mode == 'link') ...[
            TextField(
              controller: _urlController,
              decoration: const InputDecoration(hintText: 'https://... (YouTube, Instagram, docs)'),
              onChanged: (_) => setState(() {}),
            ),
            if (preview != null && preview.previewStatus == 'unavailable')
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Preview unavailable for ${preview.domain} — URL and domain will still be saved.',
                  style: const TextStyle(color: MantheonumColors.yellow, fontSize: 12),
                ),
              ),
            const SizedBox(height: 10),
          ],
          TextField(
            controller: _titleController,
            decoration: InputDecoration(
              hintText: _mode == 'link' ? 'Title (optional)' : 'Note title',
            ),
          ),
          if (_mode == 'note') ...[
            const SizedBox(height: 10),
            TextField(
              controller: _bodyController,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(hintText: 'Write your note...'),
            ),
          ],
          const SizedBox(height: 10),
          if (folders.isNotEmpty)
            DropdownButtonFormField<String?>(
              initialValue: _selectedFolderId,
              decoration: const InputDecoration(labelText: 'Destination folder'),
              items: [
                const DropdownMenuItem(value: null, child: Text('📥 Inbox (Default)')),
                ...folders.map((f) => DropdownMenuItem(value: f.id, child: Text('${f.icon} ${f.name}'))),
              ],
              onChanged: (v) => setState(() => _selectedFolderId = v),
            ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: MantheonumColors.error, fontSize: 12)),
          ],
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: MantheonumColors.purple),
            onPressed: _save,
            child: Text(_mode == 'link' ? 'Save Link' : 'Save Note'),
          ),
        ],
      ),
    );
  }
}
