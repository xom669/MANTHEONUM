import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/capture/capture_sheet.dart';
import '../features/folders/folders_screen.dart';
import '../features/search/search_modal.dart';
import '../features/settings/settings_screen.dart';
import '../features/today/today_screen.dart';
import 'providers.dart';
import 'theme.dart';

class AdaptiveShell extends ConsumerStatefulWidget {
  const AdaptiveShell({super.key});

  @override
  ConsumerState<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends ConsumerState<AdaptiveShell> with WidgetsBindingObserver {
  int _tabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() async {
      await ref.read(folderRepositoryProvider).ensureInboxFolder();
      await ref.read(syncEngineProvider).start();
      await ref.read(reminderServiceProvider).init();

      final reminders = ref.read(reminderServiceProvider);
      reminders.onNotificationAction = (taskId, logDate, action) async {
        final repo = ref.read(taskRepositoryProvider);
        switch (action) {
          case 'action_done':
            await repo.setTaskLogStatus(taskId: taskId, logDate: logDate, status: 'done');
          case 'action_skip':
            await repo.setTaskLogStatus(taskId: taskId, logDate: logDate, status: 'skipped');
          case 'action_snooze_15':
            await repo.snoozeTask(taskId: taskId, logDate: logDate);
        }
      };
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(syncEngineProvider).onAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _openSearch() {
    showGlobalSearchModal(
      context,
      ref,
      onSelectHit: (hit) {
        if (hit.kind == 'task') {
          setState(() => _tabIndex = 0);
        } else {
          if (hit.folderId != null) {
            ref.read(selectedFolderIdProvider.notifier).state = hit.folderId;
          }
          if (hit.itemId != null) {
            ref.read(selectedItemIdProvider.notifier).state = hit.itemId;
          }
          setState(() => _tabIndex = 1);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 768;
    final pages = [
      TodayScreen(onOpenFolders: () => setState(() => _tabIndex = 1)),
      const FoldersScreen(),
      const SettingsScreen(),
    ];

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): _openSearch,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _openSearch,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true, shift: true): () =>
            showCaptureSheet(context, ref),
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true, shift: true): () =>
            showCaptureSheet(context, ref),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: SafeArea(
            child: isDesktop
                ? Row(
                    children: [
                      NavigationRail(
                        backgroundColor: MantheonumColors.rail,
                        selectedIndex: _tabIndex,
                        onDestinationSelected: (i) => setState(() => _tabIndex = i),
                        labelType: NavigationRailLabelType.all,
                        indicatorColor: MantheonumColors.sky.withValues(alpha: 0.18),
                        leading: Padding(
                          padding: const EdgeInsets.only(top: 12, bottom: 16),
                          child: IconButton(
                            tooltip: 'Quick Capture',
                            icon: const Icon(Icons.add_circle, color: MantheonumColors.purple),
                            onPressed: () => showCaptureSheet(context, ref),
                          ),
                        ),
                        destinations: const [
                          NavigationRailDestination(
                            icon: Icon(Icons.today_outlined),
                            selectedIcon: Icon(Icons.today, color: MantheonumColors.sky),
                            label: Text('Today'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.folder_outlined),
                            selectedIcon: Icon(Icons.folder, color: MantheonumColors.sky),
                            label: Text('Folders'),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.settings_outlined),
                            selectedIcon: Icon(Icons.settings, color: MantheonumColors.sky),
                            label: Text('Settings'),
                          ),
                        ],
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: Column(
                          children: [
                            Container(
                              height: 48,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              decoration: const BoxDecoration(
                                color: MantheonumColors.surface,
                                border: Border(
                                  bottom: BorderSide(color: MantheonumColors.border),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Spacer(),
                                  IconButton(
                                    tooltip: 'Search',
                                    icon: const Icon(Icons.search, color: MantheonumColors.sky),
                                    onPressed: _openSearch,
                                  ),
                                ],
                              ),
                            ),
                            Expanded(child: pages[_tabIndex]),
                          ],
                        ),
                      ),
                    ],
                  )
                : Stack(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 74),
                        child: pages[_tabIndex],
                      ),
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 12,
                        child: Container(
                          height: 58,
                          decoration: BoxDecoration(
                            color: MantheonumColors.rail,
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(color: MantheonumColors.border),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              IconButton(
                                tooltip: 'Today',
                                icon: Icon(
                                  Icons.today,
                                  color: _tabIndex == 0
                                      ? MantheonumColors.sky
                                      : MantheonumColors.textSecondary,
                                ),
                                onPressed: () => setState(() => _tabIndex = 0),
                              ),
                              IconButton(
                                tooltip: 'Folders',
                                icon: Icon(
                                  Icons.folder,
                                  color: _tabIndex == 1
                                      ? MantheonumColors.sky
                                      : MantheonumColors.textSecondary,
                                ),
                                onPressed: () => setState(() => _tabIndex = 1),
                              ),
                              IconButton(
                                tooltip: 'Add / Capture',
                                icon: const Icon(Icons.add_circle, color: MantheonumColors.coral),
                                onPressed: () => showCaptureSheet(context, ref),
                              ),
                              IconButton(
                                tooltip: 'Settings',
                                icon: Icon(
                                  Icons.settings,
                                  color: _tabIndex == 2
                                      ? MantheonumColors.sky
                                      : MantheonumColors.textSecondary,
                                ),
                                onPressed: () => setState(() => _tabIndex = 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
