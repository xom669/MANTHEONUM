import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/remote/supabase_config.dart';
import '../../shared/widgets/bento_card.dart';
import '../../shared/widgets/sync_badge.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final engine = ref.watch(syncEngineProvider);
    final status = ref.watch(syncStatusProvider).valueOrNull ?? engine.status;
    final outboxCount = ref.watch(outboxCountProvider).valueOrNull ?? 0;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('SETTINGS', style: MantheonumTheme.displayTitle(26)),
        const SizedBox(height: 16),
        BentoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('CLOUD SYNC & CONNECTIVITY', style: MantheonumTheme.displayTitle(16)),
                  const Spacer(),
                  const SyncBadge(),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                SupabaseConfig.isConfigured
                    ? 'Supabase configured (public anon key + RLS).'
                    : 'Running local-only. Pass SUPABASE_URL & SUPABASE_ANON_KEY via --dart-define to enable live sync.',
                style: const TextStyle(color: MantheonumColors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Text('Queued outbox mutations: $outboxCount', style: MantheonumTheme.monoMetric(12)),
              if (status.lastSyncedAt != null)
                Text(
                  'Last synced: ${status.lastSyncedAt!.toIso8601String()}',
                  style: MantheonumTheme.monoMetric(11, MantheonumColors.textSecondary),
                ),
              if (status.lastError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    status.lastError!,
                    style: const TextStyle(color: MantheonumColors.error, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => engine.retryNow(),
                icon: const Icon(Icons.sync, size: 16),
                label: const Text('Sync / Retry Now'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        BentoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('REMINDERS & BATTERY', style: MantheonumTheme.displayTitle(16)),
              const SizedBox(height: 8),
              const Text(
                'On Android phones with aggressive battery savers, exempt MANTHEONUM from battery optimization so exact reminders fire even when closed.',
                style: TextStyle(color: MantheonumColors.textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        BentoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('DATA EXPORT', style: MantheonumTheme.displayTitle(16)),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final json = await ref.read(searchExportRepositoryProvider).exportWorkspaceJson();
                  await Clipboard.setData(ClipboardData(text: json));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Workspace JSON copied to clipboard.')),
                    );
                  }
                },
                icon: const Icon(Icons.download_outlined, size: 16),
                label: const Text('Export Workspace JSON'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        BentoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('KEYBOARD SHORTCUTS', style: MantheonumTheme.displayTitle(16)),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Global search'),
                  Text('Ctrl+K / Cmd+K', style: MantheonumTheme.monoMetric(12, MantheonumColors.sky)),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Quick capture'),
                  Text(
                    'Ctrl+Shift+S / Cmd+Shift+S',
                    style: MantheonumTheme.monoMetric(12, MantheonumColors.purple),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
