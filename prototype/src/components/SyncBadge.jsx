import { AlertTriangle, Cloud, CloudOff, RefreshCw } from 'lucide-react';
import { formatSyncTime } from '../core/dates.js';

export function SyncBadge({ syncState, outboxCount, offline, onSyncNow, onRetry }) {
  if (offline || syncState.status === 'offline') {
    return (
      <span className="pill pill-yellow mono-sm" title="Local changes are queued and will sync when back online">
        <CloudOff size={13} />
        Offline — {outboxCount} queued
      </span>
    );
  }

  if (syncState.status === 'error') {
    return (
      <button
        type="button"
        onClick={onRetry}
        className="pill pill-error mono-sm"
        title={syncState.last_error || 'Sync failed — click to retry'}
      >
        <AlertTriangle size={13} />
        Sync failed — Retry ({outboxCount})
      </button>
    );
  }

  if (syncState.status === 'syncing') {
    return (
      <span className="pill pill-sky mono-sm">
        <RefreshCw size={13} />
        Syncing {outboxCount > 0 ? `(${outboxCount})` : '...'}
      </span>
    );
  }

  return (
    <button
      type="button"
      onClick={onSyncNow}
      className="pill pill-raised mono-sm"
      style={{ color: 'var(--sage)' }}
      title="Local-first store synced. Click to run sync check."
    >
      <span
        style={{
          width: 8,
          height: 8,
          borderRadius: '9999px',
          background: 'var(--sage)',
          display: 'inline-block',
        }}
      />
      <Cloud size={13} />
      Synced • {formatSyncTime(syncState.last_synced_at)}
    </button>
  );
}
