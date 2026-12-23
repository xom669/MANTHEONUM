enum SyncPhase {
  localOnly,
  synced,
  syncing,
  offline,
  error,
}

class SyncStatus {
  const SyncStatus({
    required this.phase,
    this.queuedCount = 0,
    this.lastSyncedAt,
    this.lastError,
    this.isOnline = true,
  });

  final SyncPhase phase;
  final int queuedCount;
  final DateTime? lastSyncedAt;
  final String? lastError;
  final bool isOnline;

  String get badgeLabel {
    return switch (phase) {
      SyncPhase.localOnly =>
        queuedCount > 0 ? 'Local only — $queuedCount saved' : 'Local only',
      SyncPhase.syncing => 'Syncing...',
      SyncPhase.offline =>
        queuedCount > 0 ? 'Offline — $queuedCount queued' : 'Offline',
      SyncPhase.error => 'Sync failed — Retry',
      SyncPhase.synced =>
        queuedCount > 0 ? 'Pending ($queuedCount)' : 'Synced',
    };
  }

  SyncStatus copyWith({
    SyncPhase? phase,
    int? queuedCount,
    DateTime? lastSyncedAt,
    String? lastError,
    bool clearError = false,
    bool? isOnline,
  }) {
    return SyncStatus(
      phase: phase ?? this.phase,
      queuedCount: queuedCount ?? this.queuedCount,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastError: clearError ? null : (lastError ?? this.lastError),
      isOnline: isOnline ?? this.isOnline,
    );
  }
}
