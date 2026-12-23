import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/local_date.dart';
import '../../data/repositories/task_repository.dart';
import '../../platform/reminder_service.dart';
import '../../shared/widgets/bento_card.dart';
import '../../shared/widgets/sync_badge.dart';
import '../capture/capture_sheet.dart';
import '../tasks/add_task_sheet.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key, required this.onOpenFolders});

  final VoidCallback onOpenFolders;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final tasksAsync = ref.watch(tasksForSelectedDateProvider);
    final streakAsync = ref.watch(streakSummaryProvider);
    final itemsAsync = ref.watch(allItemsProvider);
    final reminderPerm = ref.watch(reminderServiceProvider).permissionState;
    final tasks = tasksAsync.valueOrNull ?? const <TaskWithLog>[];
    final items = itemsAsync.valueOrNull ?? const [];
    final isWide = MediaQuery.of(context).size.width >= 900;

    final dueReminders = tasks
        .where((t) => t.task.remindTime != null && !t.isDone && !t.isSkipped)
        .toList();

    final routineCard = BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text("TODAY'S ROUTINE", style: MantheonumTheme.displayTitle(18)),
              const Spacer(),
              IconButton(
                tooltip: 'Previous day',
                onPressed: () => ref.read(selectedDateProvider.notifier).state =
                    LocalDate.addDays(selectedDate, -1),
                icon: const Icon(Icons.chevron_left, size: 18),
              ),
              TextButton(
                onPressed: () => ref.read(selectedDateProvider.notifier).state = LocalDate.today(),
                child: Text(LocalDate.shortLabel(selectedDate), style: MantheonumTheme.monoMetric(12)),
              ),
              IconButton(
                tooltip: 'Next day',
                onPressed: () => ref.read(selectedDateProvider.notifier).state =
                    LocalDate.addDays(selectedDate, 1),
                icon: const Icon(Icons.chevron_right, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (tasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Column(
                  children: [
                    const Text(
                      'No tasks scheduled for this day.',
                      style: TextStyle(color: MantheonumColors.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: MantheonumColors.coral),
                      onPressed: () => showAddTaskSheet(context, ref, initialDate: selectedDate),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add First Task'),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final twl in tasks)
              _TaskRow(
                item: twl,
                logDate: selectedDate,
              ),
        ],
      ),
    );

    final momentumCard = BentoCard(
      child: streakAsync.when(
        loading: () => const SizedBox(height: 90, child: Center(child: CircularProgressIndicator())),
        error: (e, _) => Text('Error: $e'),
        data: (s) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('WEEKLY MOMENTUM', style: MantheonumTheme.displayTitle(16)),
                const Spacer(),
                Text(
                  '${s.currentStreak}d streak',
                  style: MantheonumTheme.monoMetric(13, MantheonumColors.coral),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '${s.weeklyMomentumPercent}%',
              style: MantheonumTheme.monoMetric(30, MantheonumColors.purple),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final entry in s.dailyPercentages.entries)
                  Column(
                    children: [
                      Container(
                        width: 18,
                        height: ((entry.value ?? 0) * 0.55).clamp(4.0, 56.0),
                        decoration: BoxDecoration(
                          color: entry.value == null
                              ? MantheonumColors.raised
                              : MantheonumColors.purple,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        LocalDate.weekdayInitial(entry.key),
                        style: MantheonumTheme.monoMetric(10, MantheonumColors.textSecondary),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );

    final remindersCard = BentoCard(
      borderColor: dueReminders.isNotEmpty
          ? MantheonumColors.yellow.withValues(alpha: 0.55)
          : MantheonumColors.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('DID YOU DO THIS?', style: MantheonumTheme.displayTitle(16)),
          const SizedBox(height: 8),
          if (dueReminders.isEmpty)
            const Text(
              'No pending timed reminders.',
              style: TextStyle(color: MantheonumColors.textSecondary),
            )
          else
            for (final twl in dueReminders)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${twl.task.remindTime} — ${twl.task.title}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      children: [
                        ActionChip(
                          label: const Text('Done'),
                          onPressed: () => ref.read(taskRepositoryProvider).setTaskLogStatus(
                                taskId: twl.task.id,
                                logDate: selectedDate,
                                status: 'done',
                              ),
                        ),
                        ActionChip(
                          label: const Text('Snooze +15m'),
                          onPressed: () => ref.read(taskRepositoryProvider).snoozeTask(
                                taskId: twl.task.id,
                                logDate: selectedDate,
                              ),
                        ),
                        ActionChip(
                          label: const Text('Skip'),
                          onPressed: () => ref.read(taskRepositoryProvider).setTaskLogStatus(
                                taskId: twl.task.id,
                                logDate: selectedDate,
                                status: 'skipped',
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
        ],
      ),
    );

    final capturesCard = BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('SAVED CAPTURES', style: MantheonumTheme.displayTitle(16)),
              const Spacer(),
              TextButton(onPressed: onOpenFolders, child: const Text('Open Folders')),
            ],
          ),
          const SizedBox(height: 6),
          if (items.isEmpty)
            const Text(
              'Save links, notes, or files (<= 25 MB) into your Inbox.',
              style: TextStyle(color: MantheonumColors.textSecondary),
            )
          else
            for (final item in items.take(4))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Text(item.icon ?? (item.type == 'link' ? '🔗' : '📝')),
                title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                  item.type == 'link'
                      ? (item.previewStatus == 'unavailable'
                          ? '${item.domain ?? 'Link'} • Preview unavailable'
                          : (item.domain ?? item.url ?? 'Link'))
                      : item.type.toUpperCase(),
                  maxLines: 1,
                ),
              ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => showCaptureSheet(context, ref, initialMode: 'link'),
                icon: const Icon(Icons.link, size: 16, color: MantheonumColors.sky),
                label: const Text('Capture Link'),
              ),
              OutlinedButton.icon(
                onPressed: () => showCaptureSheet(context, ref, initialMode: 'note'),
                icon: const Icon(Icons.note_add_outlined, size: 16, color: MantheonumColors.sage),
                label: const Text('Add Note'),
              ),
            ],
          ),
        ],
      ),
    );

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            Text('TODAY', style: MantheonumTheme.displayTitle(26)),
            const SizedBox(width: 12),
            const SyncBadge(),
            const Spacer(),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: MantheonumColors.coral),
              onPressed: () => showAddTaskSheet(context, ref, initialDate: selectedDate),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('New Task'),
            ),
          ],
        ),
        if (reminderPerm == ReminderPermissionState.denied) ...[
          const SizedBox(height: 12),
          BentoCard(
            borderColor: MantheonumColors.yellow,
            child: Row(
              children: [
                const Icon(Icons.notifications_off, color: MantheonumColors.yellow),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('Notifications are blocked. Enable them to receive timed reminders.'),
                ),
                TextButton(
                  onPressed: () => ref.read(reminderServiceProvider).requestPermission(),
                  child: const Text('Enable'),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: routineCard),
              const SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    momentumCard,
                    const SizedBox(height: 16),
                    remindersCard,
                    const SizedBox(height: 16),
                    capturesCard,
                  ],
                ),
              ),
            ],
          )
        else ...[
          routineCard,
          const SizedBox(height: 14),
          remindersCard,
          const SizedBox(height: 14),
          momentumCard,
          const SizedBox(height: 14),
          capturesCard,
        ],
      ],
    );
  }
}

class _TaskRow extends ConsumerWidget {
  const _TaskRow({required this.item, required this.logDate});

  final TaskWithLog item;
  final String logDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(taskRepositoryProvider);
    final task = item.task;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Checkbox(
        value: item.isDone,
        activeColor: MantheonumColors.coral,
        onChanged: (checked) => repo.setTaskLogStatus(
          taskId: task.id,
          logDate: logDate,
          status: (checked ?? false) ? 'done' : 'pending',
        ),
      ),
      title: Text(
        task.title,
        style: TextStyle(
          decoration: item.isDone ? TextDecoration.lineThrough : null,
          color: item.isSkipped ? MantheonumColors.textMuted : MantheonumColors.textPrimary,
        ),
      ),
      subtitle: Text(
        [
          task.kind.toUpperCase(),
          if (task.remindTime != null) task.remindTime!,
          if (item.isSnoozed) 'Snoozed',
          if (item.isSkipped) 'Skipped',
        ].join(' • '),
        style: MantheonumTheme.monoMetric(11, MantheonumColors.textSecondary),
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (action) {
          switch (action) {
            case 'skip':
              repo.setTaskLogStatus(taskId: task.id, logDate: logDate, status: 'skipped');
            case 'snooze':
              repo.snoozeTask(taskId: task.id, logDate: logDate);
            case 'stop':
              repo.stopDailyTask(task.id);
            case 'delete':
              repo.softDeleteTask(task.id);
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'skip', child: Text('Skip today')),
          const PopupMenuItem(value: 'snooze', child: Text('Snooze +15m')),
          if (task.kind == 'daily' && task.endDate == null)
            const PopupMenuItem(value: 'stop', child: Text('Stop daily task (keep history)')),
          const PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ),
    );
  }
}
