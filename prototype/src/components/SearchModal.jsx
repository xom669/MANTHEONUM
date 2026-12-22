import { useMemo, useState } from 'react';
import { CheckCircle, FileText, Folder, Link2, Search } from 'lucide-react';
import { searchWorkspace } from '../core/store.js';

export function SearchModal({ isOpen, db, onClose, onPickTask, onPickFolder, onPickItem }) {
  const [query, setQuery] = useState('');

  const results = useMemo(() => searchWorkspace(db, query), [db, query]);

  if (!isOpen) return null;

  const hasResults =
    results.tasks.length > 0 || results.folders.length > 0 || results.items.length > 0;

  return (
    <div className="backdrop" onClick={onClose} style={{ alignItems: 'flex-start', paddingTop: 64 }}>
      <div className="modal-card" onClick={(e) => e.stopPropagation()} style={{ maxWidth: 560 }}>
        <div
          style={{
            display: 'flex',
            alignItems: 'center',
            gap: 10,
            borderBottom: '1px solid var(--outline-variant)',
            paddingBottom: 10,
          }}
        >
          <Search size={18} style={{ color: 'var(--sky)', flexShrink: 0 }} />
          <input
            autoFocus
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Search tasks, folders, saved links, notes, or #tags..."
            style={{
              flex: 1,
              background: 'transparent',
              border: 'none',
              outline: 'none',
              fontSize: 15,
            }}
          />
          <button type="button" onClick={onClose} className="pill pill-raised mono-sm">
            Esc
          </button>
        </div>

        {!query.trim() ? (
          <div style={{ color: 'var(--muted)', fontSize: 13 }}>
            Type to search across your local database (works 100% offline). Try{' '}
            <span className="mono-sm" style={{ color: 'var(--sky)' }}>python</span>,{' '}
            <span className="mono-sm" style={{ color: 'var(--coral)' }}>read</span>, or{' '}
            <span className="mono-sm" style={{ color: 'var(--sage)' }}>sync</span>.
          </div>
        ) : !hasResults ? (
          <div style={{ color: 'var(--muted)', fontSize: 13 }}>
            No matches for &ldquo;{query}&rdquo;.
          </div>
        ) : (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 8, maxHeight: 380, overflowY: 'auto' }}>
            {results.tasks.map((t) => (
              <button
                key={t.id}
                type="button"
                onClick={() => {
                  onPickTask(t);
                  onClose();
                }}
                className="nested-box"
                style={{
                  background: 'var(--raised)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  textAlign: 'left',
                }}
              >
                <span style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                  <CheckCircle size={15} style={{ color: 'var(--coral)' }} />
                  <span style={{ fontWeight: 600 }}>{t.title}</span>
                </span>
                <span className="mono-sm" style={{ color: 'var(--coral)' }}>Task • {t.kind}</span>
              </button>
            ))}

            {results.folders.map((f) => (
              <button
                key={f.id}
                type="button"
                onClick={() => {
                  onPickFolder(f.id);
                  onClose();
                }}
                className="nested-box"
                style={{
                  background: 'var(--raised)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  textAlign: 'left',
                }}
              >
                <span style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
                  <Folder size={15} style={{ color: 'var(--purple)' }} />
                  <span style={{ fontWeight: 600 }}>/{f.name}</span>
                </span>
                <span className="mono-sm" style={{ color: 'var(--purple)' }}>Folder</span>
              </button>
            ))}

            {results.items.map((item) => (
              <button
                key={item.id}
                type="button"
                onClick={() => {
                  onPickItem(item);
                  onClose();
                }}
                className="nested-box"
                style={{
                  background: 'var(--raised)',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  textAlign: 'left',
                }}
              >
                <span style={{ display: 'flex', alignItems: 'center', gap: 8, minWidth: 0 }}>
                  {item.type === 'link' ? (
                    <Link2 size={15} style={{ color: 'var(--sky)', flexShrink: 0 }} />
                  ) : (
                    <FileText size={15} style={{ color: 'var(--sage)', flexShrink: 0 }} />
                  )}
                  <span style={{ fontWeight: 600, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                    {item.title}
                  </span>
                </span>
                <span className="mono-sm" style={{ color: 'var(--sky)', flexShrink: 0 }}>
                  {item.source || item.type}
                </span>
              </button>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
