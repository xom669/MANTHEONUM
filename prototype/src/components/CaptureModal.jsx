import { useState } from 'react';
import { BookmarkPlus, CheckCircle2, Folder, Inbox, Link2, PlayCircle, X } from 'lucide-react';
import { parseCapturedUrl } from '../core/store.js';

export function CaptureModal({ isOpen, isMobile, folders, defaultFolderId, onClose, onSave }) {
  const activeFolders = folders.filter((f) => !f.deleted_at);
  const inbox = activeFolders.find((f) => f.is_inbox) ?? activeFolders[0];

  const [url, setUrl] = useState('');
  const [title, setTitle] = useState('');
  const [folderId, setFolderId] = useState(defaultFolderId || inbox?.id || '');
  const [noteText, setNoteText] = useState('');
  const [tagsRaw, setTagsRaw] = useState('');

  if (!isOpen) return null;

  const parsed = url.trim() ? parseCapturedUrl(url) : null;
  const resolvedFolderId = folderId || inbox?.id || '';

  const applySample = (sampleUrl, sampleTitle) => {
    setUrl(sampleUrl);
    setTitle(sampleTitle);
  };

  const handleSubmit = (e) => {
    e.preventDefault();
    if (!url.trim() && !title.trim()) return;
    const meta = url.trim() ? parseCapturedUrl(url) : null;
    onSave({
      folderId: resolvedFolderId,
      type: url.trim() ? 'link' : 'note',
      title: title.trim() || meta?.suggestedTitle || 'Untitled Capture',
      url: meta?.url ?? null,
      source: meta?.source ?? 'Note',
      domain: meta?.domain ?? null,
      previewStatus: meta?.previewStatus ?? 'ok',
      noteText,
      tagNames: tagsRaw.split(/[,\s]+/).filter(Boolean),
    });
    setUrl('');
    setTitle('');
    setNoteText('');
    setTagsRaw('');
    onClose();
  };

  const body = (
    <form onSubmit={handleSubmit} style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
      {isMobile && (
        <div style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 8 }}>
          <span style={{ width: 40, height: 4, borderRadius: 9999, background: 'var(--outline)' }} />
          <div style={{ width: '100%', display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <span className="mono-sm" style={{ color: 'var(--coral)', display: 'flex', alignItems: 'center', gap: 6 }}>
              <PlayCircle size={14} /> Android Share Sheet Simulation
            </span>
            <span className="mono-sm" style={{ color: 'var(--muted)' }}>2 taps to save</span>
          </div>
        </div>
      )}

      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <span
            className="icon-circle"
            style={{ background: 'var(--purple)', color: 'var(--on-purple)' }}
          >
            <BookmarkPlus size={18} />
          </span>
          <h2 className="title-md">SAVE TO MANTHEONUM</h2>
        </div>
        <button
          type="button"
          onClick={onClose}
          aria-label="Close capture sheet"
          className="icon-circle"
          style={{ background: 'var(--raised)', color: 'var(--muted)' }}
        >
          <X size={16} />
        </button>
      </div>

      {/* Quick Test Samples for YouTube & Instagram */}
      <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap', alignItems: 'center' }}>
        <span className="mono-sm" style={{ color: 'var(--muted)' }}>Try sample:</span>
        <button
          type="button"
          onClick={() => applySample('https://www.youtube.com/watch?v=kqtD5dpn9C8', 'Python for Beginners — Full Course')}
          className="pill pill-raised mono-sm"
        >
          YouTube video
        </button>
        <button
          type="button"
          onClick={() => applySample('https://www.instagram.com/reel/DemoDesignTip/', 'Minimal Desk Setup Reel')}
          className="pill pill-raised mono-sm"
        >
          Instagram Reel
        </button>
      </div>

      <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
        <label className="mono-sm" style={{ color: 'var(--muted)' }} htmlFor="capture-url-input">
          PASTE LINK (YOUTUBE, INSTAGRAM, WEB)
        </label>
        <input
          id="capture-url-input"
          autoFocus
          className="input-dark"
          placeholder="https://youtube.com/watch?v=... or https://instagram.com/reel/..."
          value={url}
          onChange={(e) => setUrl(e.target.value)}
        />
      </div>

      {parsed && (
        <div
          className="nested-box"
          style={{
            background: parsed.previewStatus === 'unavailable' ? 'var(--raised)' : 'var(--sky)',
            color: parsed.previewStatus === 'unavailable' ? 'var(--text)' : 'var(--on-sky)',
            border: parsed.previewStatus === 'unavailable' ? '1px solid var(--yellow)' : 'none',
            display: 'flex',
            alignItems: 'center',
            gap: 10,
          }}
        >
          <Link2 size={18} style={{ flexShrink: 0 }} />
          <div style={{ minWidth: 0 }}>
            <div className="mono-sm" style={{ fontWeight: 600 }}>
              {parsed.domain} • {parsed.source}
              {parsed.previewStatus === 'unavailable' ? ' (Preview blocked — URL will still be saved)' : ''}
            </div>
            <div style={{ fontWeight: 600, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
              {title.trim() || parsed.suggestedTitle}
            </div>
          </div>
        </div>
      )}

      <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
        <label className="mono-sm" style={{ color: 'var(--muted)' }} htmlFor="capture-title-input">
          TITLE (OPTIONAL)
        </label>
        <input
          id="capture-title-input"
          className="input-dark"
          placeholder={parsed?.suggestedTitle || 'Title for link or quick note...'}
          value={title}
          onChange={(e) => setTitle(e.target.value)}
        />
      </div>

      <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
        <span className="mono-sm" style={{ color: 'var(--muted)' }}>DESTINATION FOLDER</span>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 6, maxHeight: 168, overflowY: 'auto' }}>
          {activeFolders.map((f) => {
            const active = resolvedFolderId === f.id;
            return (
              <button
                key={f.id}
                type="button"
                onClick={() => setFolderId(f.id)}
                style={{
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  padding: '8px 12px',
                  borderRadius: 12,
                  background: active ? 'var(--purple)' : 'var(--raised)',
                  color: active ? 'var(--on-purple)' : 'var(--text)',
                  minHeight: 42,
                }}
              >
                <span style={{ display: 'flex', alignItems: 'center', gap: 8, fontWeight: 600 }}>
                  {f.is_inbox ? <Inbox size={15} /> : <Folder size={15} />}
                  /{f.name}
                </span>
                {active && <CheckCircle2 size={16} />}
              </button>
            );
          })}
        </div>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 8 }}>
        <input
          className="input-dark"
          placeholder="Optional note..."
          value={noteText}
          onChange={(e) => setNoteText(e.target.value)}
        />
        <input
          className="input-dark mono-sm"
          placeholder="#tags (comma or space)"
          value={tagsRaw}
          onChange={(e) => setTagsRaw(e.target.value)}
        />
      </div>

      <button
        type="submit"
        className="pill pill-coral"
        style={{ justifyContent: 'center', padding: '12px 16px', fontSize: 14, minHeight: 48 }}
      >
        Save to Folder
      </button>
    </form>
  );

  if (isMobile) {
    return (
      <div className="sheet-backdrop" onClick={onClose}>
        <div className="bottom-sheet" onClick={(e) => e.stopPropagation()}>
          {body}
        </div>
      </div>
    );
  }

  return (
    <div className="backdrop" onClick={onClose}>
      <div className="modal-card" onClick={(e) => e.stopPropagation()}>
        {body}
      </div>
    </div>
  );
}
