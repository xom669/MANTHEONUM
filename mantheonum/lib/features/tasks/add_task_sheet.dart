import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/local_date.dart';

Future<void> showAddTaskSheet(BuildContext context, WidgetRef ref, {String? initialDate}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: MantheonumColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (ctx) => _AddTaskForm(initialDate: initialDate ?? ref.read(selectedDateProvider)),
  );
}

class _AddTaskForm extends ConsumerStatefulWidget {
  const _AddTaskForm({required this.initialDate});
  final String initialDate;

  @override
  ConsumerState<_AddTaskForm> createState() => _AddTaskFormState();
}

class _AddTaskFormState extends ConsumerState<_AddTaskForm> {
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();
  String _kind = 'once';
  int _rangeDays = 7;
  TimeOfDay? _remindTime;

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    final remindStr = _remindTime == null
        ? null
        : '${_remindTime!.hour.toString().padLeft(2, '0')}:${_remindTime!.minute.toString().padLeft(2, '0')}';

    await ref.read(taskRepositoryProvider).createTask(
          title: title,
          notes: _notesController.text,
          kind: _kind,
          startDate: widget.initialDate,
          rangeDays: _rangeDays,
          remindTime: remindStr,
        );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('ADD TASK', style: MantheonumTheme.displayTitle(20)),
          const SizedBox(height: 14),
          TextField(
            controller: _titleController,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'What needs to happen?'),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _notesController,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'Notes (optional)'),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in const {
                'once': 'Today only',
                'range': 'For N days',
                'daily': 'Daily',
              }.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: _kind == entry.key,
                  selectedColor: MantheonumColors.coral.withValues(alpha: 0.25),
                  onSelected: (_) => setState(() => _kind = entry.key),
                ),
            ],
          ),
          if (_kind == 'range') ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Text('Days:', style: MantheonumTheme.monoMetric(12)),
                const SizedBox(width: 8),
                DropdownButton<int>(
                  value: _rangeDays,
                  items: [3, 5, 7, 14, 21, 30]
                      .map((d) => DropdownMenuItem(value: d, child: Text('$d days')))
                      .toList(),
                  onChanged: (v) => setState(() => _rangeDays = v ?? 7),
                ),
                const Spacer(),
                Text(
                  'Until ${LocalDate.rangeEndDate(widget.initialDate, _rangeDays)}',
                  style: MantheonumTheme.monoMetric(11, MantheonumColors.textSecondary),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: _remindTime ?? const TimeOfDay(hour: 9, minute: 0),
                  );
                  if (picked != null) setState(() => _remindTime = picked);
                },
                icon: const Icon(Icons.alarm, size: 16, color: MantheonumColors.yellow),
                label: Text(
                  _remindTime == null ? 'Set reminder' : _remindTime!.format(context),
                ),
              ),
              if (_remindTime != null)
                IconButton(
                  onPressed: () => setState(() => _remindTime = null),
                  icon: const Icon(Icons.close, size: 16),
                ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: MantheonumColors.coral),
                onPressed: _submit,
                child: const Text('Save Task'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
