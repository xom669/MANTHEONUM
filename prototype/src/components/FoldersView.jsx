import { useMemo, useRef, useState } from 'react';
import {
  AlertCircle,
  ArrowLeft,
  CheckSquare,
  Code,
  ExternalLink,
  FileText,
  Link2,
  MoveDown,
  MoveUp,
  Paperclip,
  Plus,
  Slash,
  Square,
  Tag,
  Trash2,
  Type,
} from 'lucide-react';
import { MAX_FILE_BYTES } from '../core/store.js';
import { FolderTreeSidebar } from './FolderTreeSidebar.jsx';

function formatBytes(bytes) {
  if (!bytes) return '0 B';
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}

export function FoldersView({
  db,
  isMobile,
  selectedFolderId,
  selectedItemId,
  onSelectFolder,
  onSelectItem,
  onCreateFolder,
  onUpdateFolderMeta,
  onMoveFolder,
  onDeleteFolder,
  onOpenCapture,
  onCreateNote,
  onAttachFile,
  onUpdateItemMeta,
  onDuplicateItem,
  onMoveItem,
  onDeleteItem,
  onAddBlock,
  onUpdateBlock,
  onDeleteBlock,
  onAddTagToItem,
}) {
  const [filterType, setFilterType] = useState('all');
  const [slashOpen, setSlashOpen] = useState(false);
  const [fileError, setFileError] = useState('');
  const [tagInput, setTagInput] = useState('');
  const fileInputRef = useRef(null);

  const activeFolders = useMemo(
    () => db.folders.filter((f) => !f.deleted_at),
    [db.folders],
  );

  const activeFolder =
    activeFolders.find((f) => f.id === selectedFolderId) ?? activeFolders[0] ?? null;

  const folderItems = useMemo(() => {
    if (!activeFolder) return [];
    return db.items.filter(
      (item) =>
        !item.deleted_at &&
        item.folder_id === activeFolder.id &&
        (filterType === 'all' || item.type === filterType),
    );
  }, [db.items, activeFolder, filterType]);

  const activeItem = useMemo(
    () => db.items.find((i) => !i.deleted_at && i.id === selectedItemId) ?? null,
    [db.items, selectedItemId],
  );

  const itemBlocks = useMemo(() => {
    if (!activeItem) return [];
    return db.blocks
      .filter((b) => b.item_id === activeItem.id && !b.deleted_at)
      .sort((a, b) => (a.sort_key ?? 0) - (b.sort_key ?? 0));
  }, [db.blocks, activeItem]);

  const itemTagNames = useMemo(() => {
    if (!activeItem) return [];
    const tagById = new Map(db.tags.filter((t) => !t.deleted_at).map((t) => [t.id, t.name]));
    return db.item_tags
      .filter((it) => it.item_id === activeItem.id && !it.deleted_at)
      .map((it) => tagById.get(it.tag_id))
      .filter(Boolean);
  }, [db.tags, db.item_tags, activeItem]);

  const handleFilePick = (e) => {
    setFileError('');
    const file = e.target.files?.[0];
    if (!file) return;
    if (file.size > MAX_FILE_BYTES) {
      setFileError(`"${file.name}" is ${formatBytes(file.size)}, which exceeds the 25 MB limit.`);
      e.target.value = '';
      return;
    }
    const reader = new FileReader();
    reader.onload = () => {
      onAttachFile({
        folderId: activeFolder?.id,
        title: file.name,
        fileMeta: {
          file_path: typeof reader.result === 'string' && file.type.startsWith('image/') ? reader.result : null,
          mime_type: file.type || 'application/octet-stream',
          size_bytes: file.size,
        },
      });
    };
    if (file.type.startsWith('image/')) {
      reader.readAsDataURL(file);
    } else {
      onAttachFile({
        folderId: activeFolder?.id,
        title: file.name,
        fileMeta: {
          file_path: null,
          mime_type: file.type || 'application/octet-stream',
          size_bytes: file.size,
        },
      });
    }
    e.target.value = '';
  };

  const treePane = (
    <FolderTreeSidebar
      db={db}
      isMobile={isMobile}
      selectedFolderId={activeFolder?.id}
      selectedItemId={selectedItemId}
      onSelectFolder={onSelectFolder}
      onSelectItem={onSelectItem}
      onCreateFolder={onCreateFolder}
      onUpdateFolderMeta={onUpdateFolderMeta}
      onMoveFolder={onMoveFolder}
      onDeleteFolder={onDeleteFolder}
      onCreateNote={onCreateNote}
      onOpenCapture={onOpenCapture}
      onUpdateItemMeta={onUpdateItemMeta}
      onDuplicateItem={onDuplicateItem}
      onMoveItem={onMoveItem}
      onDeleteItem={onDeleteItem}
    />
  );

  const itemListPane = (
    <section className="bento-card card-dark" style={{ gap: 12 }}>
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8, flexWrap: 'wrap' }}>
        <div>
          <h2 className="title-md">/{activeFolder?.name || 'Inbox'}</h2>
          <span className="mono-sm" style={{ color: 'var(--muted)' }}>
            {folderItems.length} {folderItems.length === 1 ? 'item' : 'items'}
          </span>
        </div>

        <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
          <button
            type="button"
            onClick={() => onOpenCapture(activeFolder?.id)}
            className="pill pill-sky"
          >
            <Link2 size={13} /> Link
          </button>
          <button
            type="button"
            onClick={() => onCreateNote(activeFolder?.id)}
            className="pill pill-sage"
          >
            <Plus size={13} /> Note
          </button>
          <button
            type="button"
            onClick={() => fileInputRef.current?.click()}
            className="pill pill-raised"
          >
            <Paperclip size={13} /> File
          </button>
          <input
            ref={fileInputRef}
            type="file"
            hidden
            onChange={handleFilePick}
          />
        </div>
      </div>

      {fileError && (
        <div className="pill pill-error" style={{ borderRadius: 12, padding: '8px 12px', whiteSpace: 'normal' }}>
          <AlertCircle size={14} style={{ flexShrink: 0 }} />
          {fileError}
        </div>
      )}

      <div style={{ display: 'flex', gap: 6, flexWrap: 'wrap' }}>
        {[
          { id: 'all', label: 'All' },
          { id: 'link', label: 'Links' },
          { id: 'note', label: 'Notes' },
          { id: 'file', label: 'Files' },
        ].map((tab) => (
          <button
            key={tab.id}
            type="button"
            onClick={() => setFilterType(tab.id)}
            className={`pill ${filterType === tab.id ? 'pill-purple' : 'pill-raised'}`}
            style={{ padding: '4px 12px' }}
          >
            {tab.label}
          </button>
        ))}
      </div>

      {folderItems.length === 0 ? (
        <div
          className="nested-box"
          style={{
            background: 'var(--raised)',
            display: 'flex',
            flexDirection: 'column',
            gap: 8,
            alignItems: 'flex-start',
          }}
        >
          <strong>This folder is empty</strong>
          <span style={{ fontSize: 13, color: 'var(--muted)' }}>
            Save a link (Ctrl+Shift+S), write a note with blocks, or attach a file up to 25 MB.
          </span>
        </div>
      ) : (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
          {folderItems.map((item) => {
            const isActive = activeItem?.id === item.id;
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => onSelectItem(item.id)}
                className="nested-box"
                style={{
                  background: isActive ? 'var(--raised)' : '#171717',
                  border: isActive ? '1px solid var(--sky)' : '1px solid var(--outline-variant)',
                  textAlign: 'left',
                  display: 'flex',
                  alignItems: 'center',
                  justifyContent: 'space-between',
                  gap: 10,
                }}
              >
                <div style={{ display: 'flex', alignItems: 'center', gap: 10, minWidth: 0 }}>
                  <span
                    style={{
                      width: 32,
                      height: 32,
                      borderRadius: 10,
                      background:
                        item.type === 'link'
                          ? 'var(--sky)'
                          : item.type === 'note'
                          ? 'var(--sage)'
                          : 'var(--purple)',
                      color: '#121212',
                      display: 'flex',
                      alignItems: 'center',
                      justifyContent: 'center',
                      flexShrink: 0,
                    }}
                  >
                    {item.type === 'link' ? (
                      <Link2 size={15} />
                    ) : item.type === 'note' ? (
                      <FileText size={15} />
                    ) : (
                      <Paperclip size={15} />
                    )}
                  </span>
                  <div style={{ minWidth: 0 }}>
                    <div style={{ fontWeight: 600, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                      {item.title}
                    </div>
                    <div className="mono-sm" style={{ color: 'var(--muted)', fontSize: 11 }}>
                      {item.source || item.type}
                      {item.domain ? ` • ${item.domain}` : ''}
                      {item.size_bytes ? ` • ${formatBytes(item.size_bytes)}` : ''}
                    </div>
                  </div>
                </div>
              </button>
            );
          })}
        </div>
      )}
    </section>
  );

  const detailPane = (
    <section className="bento-card card-dark" style={{ gap: 14 }}>
      {!activeItem ? (
        <div style={{ padding: '24px 8px', color: 'var(--muted)', textAlign: 'center' }}>
          Select a link, note, or file to view details and edit blocks.
        </div>
      ) : (
        <>
          <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between', gap: 10, flexWrap: 'wrap' }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: 8, minWidth: 0 }}>
              {isMobile && (
                <button
                  type="button"
                  aria-label="Back to folder list"
                  onClick={() => onSelectItem(null)}
                  className="icon-circle"
                  style={{ background: 'var(--raised)', color: 'var(--text)' }}
                >
                  <ArrowLeft size={16} />
                </button>
              )}
              <div style={{ minWidth: 0, flex: 1 }}>
                <span className="mono-sm" style={{ color: 'var(--sky)' }}>
                  {activeItem.type.toUpperCase()} • /{activeFolder?.name}
                </span>
                <input
                  aria-label="Item title"
                  value={activeItem.title}
                  onChange={(e) => onUpdateItemMeta(activeItem.id, { title: e.target.value })}
                  className="title-md"
                  style={{
                    marginTop: 2,
                    width: '100%',
                    background: 'transparent',
                    border: 'none',
                    padding: 0,
                    outline: 'none',
                  }}
                />
              </div>
            </div>

            <div style={{ display: 'flex', alignItems: 'center', gap: 8 }}>
              <select
                aria-label="Move item to folder"
                className="input-dark mono-sm"
                style={{ width: 'auto', padding: '6px 10px' }}
                value={activeItem.folder_id || ''}
                onChange={(e) => onMoveItem(activeItem.id, e.target.value)}
              >
                {activeFolders.map((f) => (
                  <option key={f.id} value={f.id}>
                    /{f.name}
                  </option>
                ))}
              </select>
              <button
                type="button"
                aria-label="Delete item"
                onClick={() => onDeleteItem(activeItem.id)}
                className="icon-circle"
                style={{ background: 'var(--raised)', color: 'var(--error)' }}
              >
                <Trash2 size={15} />
              </button>
            </div>
          </div>

          {/* Link Preview or Honest Unavailable Fallback */}
          {activeItem.type === 'link' && (
            <div
              className="nested-box"
              style={{
                background: activeItem.preview_status === 'unavailable' ? 'var(--raised)' : 'var(--sky)',
                color: activeItem.preview_status === 'unavailable' ? 'var(--text)' : 'var(--on-sky)',
                border: activeItem.preview_status === 'unavailable' ? '1px solid var(--yellow)' : 'none',
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'space-between',
                gap: 12,
                flexWrap: 'wrap',
              }}
            >
              <div style={{ minWidth: 0, flex: 1 }}>
                <div className="mono-sm" style={{ fontWeight: 600 }}>
                  {activeItem.domain || 'External link'}
                  {activeItem.preview_status === 'unavailable' ? ' • Preview unavailable' : ` • ${activeItem.source}`}
                </div>
                <div
                  className="mono-sm"
                  style={{
                    opacity: 0.85,
                    overflow: 'hidden',
                    textOverflow: 'ellipsis',
                    whiteSpace: 'nowrap',
                    marginTop: 2,
                  }}
                >
                  {activeItem.url}
                </div>
              </div>
              {activeItem.url && (
                <a
                  href={activeItem.url}
                  target="_blank"
                  rel="noreferrer"
                  className="pill pill-dark"
                  style={{ textDecoration: 'none' }}
                >
                  Open <ExternalLink size={12} />
                </a>
              )}
            </div>
          )}

          {/* File Preview */}
          {activeItem.type === 'file' && (
            <div className="nested-box" style={{ background: 'var(--raised)', display: 'flex', flexDirection: 'column', gap: 10 }}>
              <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
                <span className="mono-sm" style={{ color: 'var(--purple)' }}>
                  {activeItem.mime_type} • {formatBytes(activeItem.size_bytes)}
                </span>
                {activeItem.file_path && (
                  <a
                    href={activeItem.file_path}
                    download={activeItem.title}
                    className="pill pill-light"
                    style={{ textDecoration: 'none' }}
                  >
                    Download
                  </a>
                )}
              </div>
              {activeItem.file_path && activeItem.mime_type?.startsWith('image/') && (
                <img
                  src={activeItem.file_path}
                  alt={activeItem.title}
                  style={{ maxHeight: 220, borderRadius: 12, objectFit: 'contain', background: '#121212' }}
                />
              )}
            </div>
          )}

          {/* Tags */}
          <div style={{ display: 'flex', alignItems: 'center', gap: 6, flexWrap: 'wrap' }}>
            {itemTagNames.map((t) => (
              <span key={t} className="pill pill-raised mono-sm" style={{ color: 'var(--sky)' }}>
                #{t}
              </span>
            ))}
            <form
              onSubmit={(e) => {
                e.preventDefault();
                if (!tagInput.trim()) return;
                onAddTagToItem(activeItem.id, tagInput);
                setTagInput('');
              }}
              style={{ display: 'inline-flex', alignItems: 'center', gap: 4 }}
            >
              <input
                className="input-dark mono-sm"
                placeholder="+ tag"
                value={tagInput}
                onChange={(e) => setTagInput(e.target.value)}
                style={{ width: 92, padding: '4px 10px', borderRadius: 9999 }}
              />
              <button type="submit" className="pill pill-raised" style={{ padding: '4px 10px' }}>
                <Tag size={12} />
              </button>
            </form>
          </div>

          {/* Notion-Style Blocks */}
          <div
            className="bento-card card-sage"
            style={{ padding: 16, borderRadius: 18, gap: 12 }}
          >
            <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', flexWrap: 'wrap', gap: 8 }}>
              <span className="title-md" style={{ fontSize: 18 }}>BLOCKS</span>
              <div style={{ position: 'relative' }}>
                <button
                  type="button"
                  onClick={() => setSlashOpen((v) => !v)}
                  className="pill pill-dark"
                >
                  <Slash size={12} /> Add Block
                </button>
                {slashOpen && (
                  <div
                    style={{
                      position: 'absolute',
                      right: 0,
                      top: '110%',
                      background: 'var(--card)',
                      color: 'var(--text)',
                      border: '1px solid var(--outline)',
                      borderRadius: 14,
                      padding: 6,
                      width: 180,
                      zIndex: 10,
                      display: 'flex',
                      flexDirection: 'column',
                      gap: 4,
                    }}
                  >
                    <button
                      type="button"
                      onClick={() => {
                        onAddBlock(activeItem.id, 'text', { text: 'New note paragraph...' });
                        setSlashOpen(false);
                      }}
                      className="pill pill-raised"
                      style={{ justifyContent: 'flex-start', border: 'none' }}
                    >
                      <Type size={13} /> Text block
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        onAddBlock(activeItem.id, 'checklist', { text: 'Checklist item', checked: false });
                        setSlashOpen(false);
                      }}
                      className="pill pill-raised"
                      style={{ justifyContent: 'flex-start', border: 'none' }}
                    >
                      <CheckSquare size={13} color="var(--coral)" /> Checklist row
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        onAddBlock(activeItem.id, 'code', { code: '// code snippet' });
                        setSlashOpen(false);
                      }}
                      className="pill pill-raised"
                      style={{ justifyContent: 'flex-start', border: 'none' }}
                    >
                      <Code size={13} color="var(--sky)" /> Code block
                    </button>
                  </div>
                )}
              </div>
            </div>

            <div
              className="nested-box"
              style={{
                background: 'var(--card)',
                color: 'var(--text)',
                display: 'flex',
                flexDirection: 'column',
                gap: 8,
              }}
            >
              {itemBlocks.length === 0 ? (
                <div style={{ color: 'var(--muted)', fontSize: 13 }}>
                  No blocks yet. Click &ldquo;/ Add Block&rdquo; to insert text, a checklist, or code.
                </div>
              ) : (
                itemBlocks.map((block, idx) => (
                  <div
                    key={block.id}
                    style={{
                      display: 'flex',
                      alignItems: 'flex-start',
                      gap: 8,
                      padding: '6px 8px',
                      borderRadius: 10,
                      background: 'var(--raised)',
                    }}
                  >
                    {block.type === 'checklist' && (
                      <button
                        type="button"
                        aria-label="Toggle checklist item"
                        onClick={() =>
                          onUpdateBlock(block.id, {
                            ...block.content,
                            checked: !block.content?.checked,
                          })
                        }
                        style={{ marginTop: 4, color: block.content?.checked ? 'var(--coral)' : 'var(--muted)' }}
                      >
                        {block.content?.checked ? <CheckSquare size={16} /> : <Square size={16} />}
                      </button>
                    )}
                    {block.type === 'code' && (
                      <Code size={16} style={{ marginTop: 6, color: 'var(--sky)', flexShrink: 0 }} />
                    )}
                    {block.type === 'text' && (
                      <Type size={15} style={{ marginTop: 6, color: 'var(--sage)', flexShrink: 0 }} />
                    )}

                    {block.type === 'code' ? (
                      <textarea
                        rows={2}
                        className="mono-sm"
                        value={block.content?.code || ''}
                        onChange={(e) => onUpdateBlock(block.id, { code: e.target.value })}
                        style={{
                          flex: 1,
                          background: '#121212',
                          color: 'var(--sky)',
                          border: '1px solid var(--outline-variant)',
                          borderRadius: 8,
                          padding: 8,
                          resize: 'vertical',
                        }}
                      />
                    ) : (
                      <input
                        value={block.content?.text || ''}
                        onChange={(e) =>
                          onUpdateBlock(block.id, {
                            ...block.content,
                            text: e.target.value,
                          })
                        }
                        style={{
                          flex: 1,
                          background: 'transparent',
                          border: 'none',
                          textDecoration:
                            block.type === 'checklist' && block.content?.checked ? 'line-through' : 'none',
                          opacity: block.type === 'checklist' && block.content?.checked ? 0.7 : 1,
                          padding: '4px 0',
                        }}
                      />
                    )}

                    <div style={{ display: 'flex', gap: 2 }}>
                      {idx > 0 && (
                        <button
                          type="button"
                          aria-label="Move block up"
                          onClick={() => onUpdateBlock(block.id, block.content, -1)}
                          style={{ padding: 4, color: 'var(--muted)' }}
                        >
                          <MoveUp size={13} />
                        </button>
                      )}
                      {idx < itemBlocks.length - 1 && (
                        <button
                          type="button"
                          aria-label="Move block down"
                          onClick={() => onUpdateBlock(block.id, block.content, 1)}
                          style={{ padding: 4, color: 'var(--muted)' }}
                        >
                          <MoveDown size={13} />
                        </button>
                      )}
                      <button
                        type="button"
                        aria-label="Delete block"
                        onClick={() => onDeleteBlock(block.id)}
                        style={{ padding: 4, color: 'var(--muted)' }}
                      >
                        <Trash2 size={13} />
                      </button>
                    </div>
                  </div>
                ))
              )}
            </div>
          </div>
        </>
      )}
    </section>
  );

  if (isMobile) {
    if (activeItem) {
      return detailPane;
    }
    return (
      <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
        {treePane}
        {itemListPane}
      </div>
    );
  }

  return (
    <div className="folders-grid">
      {treePane}
      <div className="folders-content-grid">
        {itemListPane}
        {detailPane}
      </div>
    </div>
  );
}
