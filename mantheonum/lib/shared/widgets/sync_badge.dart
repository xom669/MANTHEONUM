import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/sync/sync_status.dart';

/// Honest sync status pill showing real queue counts and retry affordance.
class SyncBadge extends ConsumerWidget {
  const SyncBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncStatus = ref.watch(syncStatusProvider);
    final engine = ref.watch(syncEngineProvider);
    final status = asyncStatus.valueOrNull ?? engine.status;

    final Color color = switch (status.phase) {
      SyncPhase.synced => MantheonumColors.sage,
      SyncPhase.syncing => MantheonumColors.sky,
      SyncPhase.offline => MantheonumColors.yellow,
      SyncPhase.error => MantheonumColors.error,
      SyncPhase.localOnly => MantheonumColors.textSecondary,
    };

    return InkWell(
      onTap: status.phase == SyncPhase.error || status.phase == SyncPhase.offline
          ? () => engine.retryNow()
          : null,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: MantheonumColors.raised,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 7),
            Text(
              status.badgeLabel,
              style: MantheonumTheme.monoMetric(11, color),
            ),
          ],
        ),
      ),
    );
  }
}
