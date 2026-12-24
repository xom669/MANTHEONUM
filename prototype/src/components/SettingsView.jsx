import { useState } from 'react';
import { Bell, Cloud, CloudOff, Download, Keyboard, RefreshCw, RotateCcw, Trash2, User } from 'lucide-react';

export function SettingsView({
  db,
  onUpdateSettings,
  onSyncNow,
  onRequestNotifications,
  onSimulateReminder,
  onExportJson,
  onResetSample,
  onClearAll,
}) {
  const [nameDraft, setNameDraft] = useState(db.settings.userName || 'Dipanjan');

  return (
    <div className="bento-grid">
      {/* Account & Display */}
      <section className="bento-card card-dark col-7">
        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <span className="icon-circle" style={{ background: 'var(--sky)', color: 'var(--on-sky)' }}>
            <User size={18} />
          </span>
          <div>
            <h2 className="title-md">ACCOUNT &amp; PREFERENCES</h2>
            <span style={{ fontSize: 13, color: 'var(--muted)' }}>
              Signed-in profile &amp; accessibility
            </span>
          </div>
        </div>

        <form
          onSubmit={(e) => {
            e.preventDefault();
            if (nameDraft.trim()) onUpdateSettings({ userName: nameDraft.trim() });
          }}
          style={{ display: 'flex', gap: 10, alignItems: 'center', flexWrap: 'wrap' }}
        >
          <input
            className="input-dark"
            style={{ flex: 1, minWidth: 200 }}
            value={nameDraft}
            onChange={(e) => setNameDraft(e.target.value)}
            placeholder="Your display name"
          />
          <button type="submit" className="pill pill-sky" style={{ minHeight: 40 }}>
            Save Name
          </button>
        </form>

        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', paddingTop: 6 }}>
          <div>
            <div style={{ fontWeight: 600 }}>Reduced Motion</div>
            <div style={{ fontSize: 12, color: 'var(--muted)' }}>
              Disables modal/sheet animations (also respects OS prefers-reduced-motion).
            </div>
          </div>
          <button
            type="button"
            onClick={() => onUpdateSettings({ reducedMotion: !db.settings.reducedMotion })}
            className={`pill ${db.settings.reducedMotion ? 'pill-sage' : 'pill-raised'}`}
          >
            {db.settings.reducedMotion ? 'Enabled' : 'Off'}
          </button>
        </div>
      </section>

      {/* Notifications */}
      <section className="bento-card card-dark col-5">
        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <span className="icon-circle" style={{ background: 'var(--yellow)', color: 'var(--on-yellow)' }}>
            <Bell size={18} />
          </span>
          <div>
            <h2 className="title-md">REMINDERS</h2>
            <span className="mono-sm" style={{ color: 'var(--muted)' }}>
              Status: {db.settings.notificationsStatus}
            </span>
          </div>
        </div>

        <p style={{ fontSize: 13, color: 'var(--muted)', margin: 0 }}>
          On Android/Desktop, reminders fire as local OS notifications even when closed. Exempt MANTHEONUM from battery optimization on Android so alarms aren&apos;t killed.
        </p>

        <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
          <button type="button" onClick={onRequestNotifications} className="pill pill-yellow">
            Request Browser Permission
          </button>
          <button
            type="button"
            onClick={() =>
              onUpdateSettings({
                notificationsStatus:
                  db.settings.notificationsStatus === 'denied' ? 'granted' : 'denied',
              })
            }
            className="pill pill-raised"
          >
            {db.settings.notificationsStatus === 'denied' ? 'Unblock Banner' : 'Simulate Blocked'}
          </button>
          <button type="button" onClick={onSimulateReminder} className="pill pill-coral">
            Fire Test Nudge
          </button>
        </div>
      </section>

      {/* Offline-First & Outbox Sync Simulator */}
      <section className="bento-card card-dark col-7">
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: 10 }}>
          <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
            <span className="icon-circle" style={{ background: 'var(--sage)', color: 'var(--on-sage)' }}>
              {db.settings.offline ? <CloudOff size={18} /> : <Cloud size={18} />}
            </span>
            <div>
              <h2 className="title-md">OFFLINE-FIRST SYNC &amp; OUTBOX</h2>
              <span className="mono-sm" style={{ color: 'var(--muted)' }}>
                server_seq: #{db.sync_state.last_server_seq} • queued: {db.outbox.length}
              </span>
            </div>
          </div>

          <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
            <button
              type="button"
              onClick={() => onUpdateSettings({ offline: !db.settings.offline })}
              className={`pill ${db.settings.offline ? 'pill-yellow' : 'pill-raised'}`}
            >
              {db.settings.offline ? 'Offline Mode: ON' : 'Go Offline'}
            </button>
            <button
              type="button"
              onClick={() =>
                onUpdateSettings({ simulateSyncError: !db.settings.simulateSyncError })
              }
              className={`pill ${db.settings.simulateSyncError ? 'pill-error' : 'pill-raised'}`}
            >
              {db.settings.simulateSyncError ? 'Sync Error: ON' : 'Simulate Sync Error'}
            </button>
            <button type="button" onClick={onSyncNow} className="pill pill-sage">
              <RefreshCw size={13} /> Sync Now
            </button>
          </div>
        </div>

        <div className="nested-box" style={{ background: 'var(--raised)', maxHeight: 170, overflowY: 'auto' }}>
          {db.outbox.length === 0 ? (
            <div className="mono-sm" style={{ color: 'var(--sage)' }}>
              Outbox empty — all local SQLite/storage mutations have been pushed.
            </div>
          ) : (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
              {db.outbox.map((entry) => (
                <div
                  key={entry.seq}
                  className="mono-sm"
                  style={{ display: 'flex', justifyContent: 'space-between', color: 'var(--text)' }}
                >
                  <span>
                    #{entry.seq} • {entry.operation.toUpperCase()} {entry.table_name}
                  </span>
                  <span style={{ color: 'var(--muted)' }}>
                    {entry.row_id.slice(0, 8)} • attempts: {entry.attempts}
                  </span>
                </div>
              ))}
            </div>
          )}
        </div>
      </section>

      {/* Export & Workspace State Controls */}
      <section className="bento-card card-dark col-5">
        <h2 className="title-md">DATA EXPORT &amp; STATES</h2>
        <p style={{ fontSize: 13, color: 'var(--muted)', margin: 0 }}>
          Export your full local workspace as JSON, or test first-run empty states.
        </p>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
          <button
            type="button"
            onClick={onExportJson}
            className="pill pill-purple"
            style={{ justifyContent: 'center', minHeight: 42 }}
          >
            <Download size={15} /> Export Workspace JSON
          </button>
          <button
            type="button"
            onClick={onResetSample}
            className="pill pill-raised"
            style={{ justifyContent: 'center', minHeight: 42 }}
          >
            <RotateCcw size={15} /> Reset Sample Data
          </button>
          <button
            type="button"
            onClick={onClearAll}
            className="pill pill-error"
            style={{ justifyContent: 'center', minHeight: 42 }}
          >
            <Trash2 size={15} /> Clear All (Test First-Run Empty State)
          </button>
        </div>
      </section>

      {/* Keyboard Shortcuts Reference */}
      <section className="bento-card card-dark col-12">
        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <span className="icon-circle" style={{ background: 'var(--raised)', color: 'var(--sky)' }}>
            <Keyboard size={18} />
          </span>
          <div>
            <h2 className="title-md">KEYBOARD SHORTCUTS</h2>
            <span style={{ fontSize: 13, color: 'var(--muted)' }}>
              Active shortcuts (hidden from main toolbar)
            </span>
          </div>
        </div>
        <div
          style={{
            display: 'grid',
            gridTemplateColumns: 'repeat(auto-fit, minmax(220px, 1fr))',
            gap: 10,
          }}
        >
          {[
            { action: 'Global search', keys: 'Ctrl+K / Cmd+K' },
            { action: 'Quick capture', keys: 'Ctrl+Shift+S / Cmd+Shift+S' },
            { action: 'Close modal', keys: 'Esc' },
          ].map((s) => (
            <div
              key={s.action}
              className="nested-box"
              style={{
                background: 'var(--raised)',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 8,
              }}
            >
              <span style={{ fontSize: 13, fontWeight: 500 }}>{s.action}</span>
              <span className="pill pill-dark mono-sm" style={{ padding: '3px 8px' }}>
                {s.keys}
              </span>
            </div>
          ))}
        </div>
      </section>
    </div>
  );
}
