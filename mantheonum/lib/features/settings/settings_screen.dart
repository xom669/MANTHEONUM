import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
        const _AccountCard(),
        const SizedBox(height: 14),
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

/// Account card: signed-in user email, Sign Out with outbox warning, and an
/// honest privacy/sync note. Signing out clears local Drift SQLite so cached
/// data never leaks between users on a shared device.
class _AccountCard extends ConsumerWidget {
  const _AccountCard();

  Future<void> _signOut(BuildContext context, WidgetRef ref, int outboxCount) async {
    if (outboxCount > 0) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Unsynced changes'),
          content: const Text(
            'You have unsynced changes queued. Signing out will clear all cached '
            'local data on this device. Unsynced changes will be lost.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Sign out anyway'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    await ref.read(appDatabaseProvider).clearAllSyncedData();
    await Supabase.instance.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authStateProvider).valueOrNull?.session;
    final signedIn = session != null;
    final outboxCount = ref.watch(outboxCountProvider).valueOrNull ?? 0;

    return BentoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ACCOUNT', style: MantheonumTheme.displayTitle(16)),
          const SizedBox(height: 8),
          if (signedIn) ...[
            Row(
              children: [
                const Icon(Icons.account_circle, size: 20, color: MantheonumColors.textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(session.user.email ?? 'Signed in',
                      style: const TextStyle(color: MantheonumColors.textPrimary, fontSize: 14)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.cloud_queue, size: 18, color: MantheonumColors.textMuted),
                const SizedBox(width: 10),
                Text('Unsynced changes: $outboxCount',
                    style: MantheonumTheme.monoMetric(12, MantheonumColors.textSecondary)),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: MantheonumColors.error),
              onPressed: outboxCount > 0 ? null : () => _signOut(context, ref, outboxCount),
              icon: const Icon(Icons.logout, size: 16),
              label: const Text('Sign out of this device'),
            ),
            if (outboxCount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Sign out blocked — $outboxCount unsynced changes are queued.',
                  style: const TextStyle(color: MantheonumColors.error, fontSize: 12),
                ),
              ),
          ] else ...[
            const Text('Not signed in.', style: TextStyle(color: MantheonumColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.login, size: 16),
              label: const Text('Sign in'),
            ),
          ],
          const SizedBox(height: 14),
          const Text(
            'Sync is encrypted in transit (HTTPS) and protected by Row-Level '
            'Security (user_id = auth.uid()); it is not end-to-end encrypted. '
            'Cross-device reminder cancellation may arrive with sync latency — a '
            'reminder can still fire on a device until its local data syncs.',
            style: TextStyle(color: MantheonumColors.textSecondary, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
