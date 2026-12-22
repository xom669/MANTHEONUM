import { useEffect, useMemo, useRef, useState } from 'react';
import {
  ChevronRight,
  Copy,
  FileText,
  Folder,
  FolderPlus,
  Inbox,
  Link2,
  MoreHorizontal,
  Paperclip,
  Pencil,
  Plus,
  Star,
  Trash2,
} from 'lucide-react';

const EXPANDED_STORAGE_KEY = 'mantheonum.tree.expanded';
const WIDTH_STORAGE_KEY = 'mantheonum.tree.width';
const EMOJI_CHOICES = ['📁', '📚', '⚡', '🎨', '💻', '✅', '📌', '👋', '🧠', '🔗'];

function colorVar(colorName) {
  const map = {
    coral: 'var(--coral)',
    purple: 'var(--purple)',
    yellow: 'var(--yellow)',
    sky: 'var(--sky)',
    sage: 'var(--sage)',
  };
  return map[colorName] || 'var(--purple)';
}

function ItemGlyph({ item }) {
  if (item.icon) {
    return <span style={{ fontSize: 14, lineHeight: 1 }}>{item.icon}</span>;
  }
  if (item.type === 'link') return <Link2 size={14} style={{ color: 'var(--sky)' }} />;
  if (item.type === 'file') return <Paperclip size={14} style={{ color: 'var(--purple)' }} />;
  return <FileText size={14} style={{ color: 'var(--muted)' }} />;
}

function FolderGlyph({ folder }) {
  if (folder.icon) {
    return <span style={{ fontSize: 14, lineHeight: 1 }}>{folder.icon}</span>;
  }
  if (folder.is_inbox) return <Inbox size={14} style={{ color: 'var(--sage)' }} />;
  return <Folder size={14} style={{ color: colorVar(folder.color) }} />;
}

export function FolderTreeSidebar({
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
  onCreateNote,
  onOpenCapture,
  onUpdateItemMeta,
  onDuplicateItem,
  onMoveItem,
  onDeleteItem,
}) {
  const [expanded, setExpanded] = useState(() => {
    try {
      const saved = localStorage.getItem(EXPANDED_STORAGE_KEY);
      if (saved) return new Set(JSON.parse(saved));
    } catch {
      // ignore storage errors
    }
    return new Set(db.folders.filter((f) => !f.deleted_at).map((f) => f.id));
  });

  const [privateOpen, setPrivateOpen] = useState(true);
  const [favoritesOpen, setFavoritesOpen] = useState(true);
  const [sidebarWidth, setSidebarWidth] = useState(() => {
    const saved = Number(localStorage.getItem(WIDTH_STORAGE_KEY));
    return Number.isFinite(saved) && saved >= 220 && saved <= 440 ? saved : 268;
  });

  const [menuState, setMenuState] = useState(null); // { kind: 'folder'|'item'|'add', target, x, y }
  const [renamingId, setRenamingId] = useState(null);
  const [renameDraft, setRenameDraft] = useState('');
  const [addingRootFolder, setAddingRootFolder] = useState(false);
  const [newRootName, setNewRootName] = useState('');
  const [dropHint, setDropHint] = useState(null); // { targetId, pos: 'before'|'inside'|'after' }
  const menuRef = useRef(null);

  useEffect(() => {
    if (!menuState) return;
    const onDown = (e) => {
      if (menuRef.current && !menuRef.current.contains(e.target)) {
        setMenuState(null);
      }
    };
    const onKey = (e) => {
      if (e.key === 'Escape') setMenuState(null);
    };
    window.addEventListener('mousedown', onDown);
    window.addEventListener('keydown', onKey);
    return () => {
      window.removeEventListener('mousedown', onDown);
      window.removeEventListener('keydown', onKey);
    };
  }, [menuState]);

  const toggleExpand = (folderId) => {
    setExpanded((prev) => {
      const next = new Set(prev);
      if (next.has(folderId)) next.delete(folderId);
      else next.add(folderId);
      try {
        localStorage.setItem(EXPANDED_STORAGE_KEY, JSON.stringify([...next]));
      } catch {
        // ignore
      }
      return next;
    });
  };

  const ensureExpanded = (folderId) => {
    if (!folderId || expanded.has(folderId)) return;
    toggleExpand(folderId);
  };

  const activeFolders = useMemo(
    () => db.folders.filter((f) => !f.deleted_at),
    [db.folders],
  );
  const activeItems = useMemo(
    () => db.items.filter((i) => !i.deleted_at),
    [db.items],
  );

  const { childrenFolders, itemsByFolder, favorites } = useMemo(() => {
    const fMap = new Map();
    const validIds = new Set(activeFolders.map((f) => f.id));
    for (const f of activeFolders) {
      const pid = f.parent_id && validIds.has(f.parent_id) ? f.parent_id : null;
      if (!fMap.has(pid)) fMap.set(pid, []);
      fMap.get(pid).push(f);
    }
    for (const list of fMap.values()) {
      list.sort((a, b) => {
        if (a.is_inbox && !b.is_inbox) return -1;
        if (!a.is_inbox && b.is_inbox) return 1;
        return (a.sort_key ?? 0) - (b.sort_key ?? 0);
      });
    }

    const iMap = new Map();
    for (const it of activeItems) {
      const fid = it.folder_id && validIds.has(it.folder_id) ? it.folder_id : null;
      if (!iMap.has(fid)) iMap.set(fid, []);
      iMap.get(fid).push(it);
    }
    for (const list of iMap.values()) {
      list.sort((a, b) => (a.sort_key ?? 0) - (b.sort_key ?? 0));
    }

    const favFolders = activeFolders
      .filter((f) => f.favorite)
      .map((f) => ({ kind: 'folder', data: f }));
    const favItems = activeItems
      .filter((i) => i.favorite)
      .map((i) => ({ kind: 'item', data: i }));

    return {
      childrenFolders: fMap,
      itemsByFolder: iMap,
      favorites: [...favFolders, ...favItems],
    };
  }, [activeFolders, activeItems]);

  const openMenuAt = (e, kind, target) => {
    e.stopPropagation();
    const rect = e.currentTarget.getBoundingClientRect();
    const x = Math.min(rect.left, window.innerWidth - 232);
    const y = Math.min(rect.bottom + 4, window.innerHeight - 320);
    setMenuState({ kind, target, x, y });
  };

  const handleFolderDrop = (dragPayload, targetFolder, pos) => {
    if (!dragPayload) return;
    if (dragPayload.kind === 'item') {
      onMoveItem(dragPayload.id, targetFolder.id);
      ensureExpanded(targetFolder.id);
      return;
    }
    if (dragPayload.kind === 'folder') {
      if (dragPayload.id === targetFolder.id) return;
      if (pos === 'inside') {
        onMoveFolder(dragPayload.id, targetFolder.id, Date.now());
        ensureExpanded(targetFolder.id);
      } else {
        const siblings = childrenFolders.get(targetFolder.parent_id || null) ?? [];
        const idx = siblings.findIndex((s) => s.id === targetFolder.id);
        const neighbour = siblings[pos === 'before' ? idx - 1 : idx + 1];
        const tKey = targetFolder.sort_key ?? (idx + 1) * 1000;
        const nKey = neighbour?.sort_key ?? (pos === 'before' ? tKey - 1000 : tKey + 1000);
        const newKey = neighbour ? (tKey + nKey) / 2 : nKey;
        onMoveFolder(dragPayload.id, targetFolder.parent_id || null, newKey);
      }
    }
  };

  const commitRename = (kind, id) => {
    const trimmed = renameDraft.trim();
    setRenamingId(null);
    if (!trimmed) return;
    if (kind === 'folder') onUpdateFolderMeta(id, { name: trimmed });
    else onUpdateItemMeta(id, { title: trimmed });
  };

  const renderFolderNode = (folder, depth) => {
    const childFolders = childrenFolders.get(folder.id) ?? [];
    const childItems = itemsByFolder.get(folder.id) ?? [];
    const hasChildren = childFolders.length > 0 || childItems.length > 0;
    const isOpen = expanded.has(folder.id);
    const isActive = selectedFolderId === folder.id && !selectedItemId;
    const isDropInside = dropHint?.targetId === folder.id && dropHint.pos === 'inside';
    const isDropBefore = dropHint?.targetId === folder.id && dropHint.pos === 'before';
    const isDropAfter = dropHint?.targetId === folder.id && dropHint.pos === 'after';

    return (
      <div key={folder.id} role="treeitem" aria-level={depth + 1} aria-expanded={hasChildren ? isOpen : undefined} aria-selected={isActive}>
        <div
          draggable={!folder.is_inbox && renamingId !== folder.id}
          onDragStart={(e) => {
            e.dataTransfer.setData('application/x-mantheonum-node', JSON.stringify({ kind: 'folder', id: folder.id }));
            e.dataTransfer.effectAllowed = 'move';
          }}
          onDragOver={(e) => {
            if (!e.dataTransfer.types.includes('application/x-mantheonum-node')) return;
            e.preventDefault();
            const r = e.currentTarget.getBoundingClientRect();
            const y = (e.clientY - r.top) / r.height;
            setDropHint({
              targetId: folder.id,
              pos: y < 0.25 ? 'before' : y > 0.75 ? 'after' : 'inside',
            });
          }}
          onDragLeave={() => setDropHint((cur) => (cur?.targetId === folder.id ? null : cur))}
          onDrop={(e) => {
            e.preventDefault();
            const raw = e.dataTransfer.getData('application/x-mantheonum-node');
            const pos = dropHint?.targetId === folder.id ? dropHint.pos : 'inside';
            setDropHint(null);
            if (!raw) return;
            try {
              handleFolderDrop(JSON.parse(raw), folder, pos);
            } catch {
              // ignore invalid drop
            }
          }}
          onClick={() => {
            onSelectFolder(folder.id);
            if (hasChildren && !isOpen) ensureExpanded(folder.id);
          }}
          onDoubleClick={() => {
            if (!folder.is_inbox) {
              setRenamingId(folder.id);
              setRenameDraft(folder.name);
            }
          }}
          onContextMenu={(e) => {
            e.preventDefault();
            openMenuAt(e, 'folder', folder);
          }}
          className={`tree-row ${isActive ? 'active' : ''} ${isDropInside ? 'drop-inside' : ''}`}
          style={{ paddingLeft: 6 + depth * 14 }}
        >
          {isDropBefore && (
            <div style={{ position: 'absolute', left: 6, right: 6, top: 0, height: 2, borderRadius: 9999, background: 'var(--sky)' }} />
          )}
          {isDropAfter && (
            <div style={{ position: 'absolute', left: 6, right: 6, bottom: 0, height: 2, borderRadius: 9999, background: 'var(--sky)' }} />
          )}

          <button
            type="button"
            className="tree-icon-btn"
            aria-label={isOpen ? `Collapse ${folder.name}` : `Expand ${folder.name}`}
            onClick={(e) => {
              e.stopPropagation();
              toggleExpand(folder.id);
            }}
            style={{ width: 20, height: 20 }}
          >
            <ChevronRight
              size={13}
              style={{
                transform: isOpen ? 'rotate(90deg)' : 'rotate(0deg)',
                transition: 'transform 120ms ease-out',
                opacity: hasChildren ? 1 : 0.35,
              }}
            />
          </button>

          <span style={{ width: 18, display: 'inline-flex', justifyContent: 'center', flexShrink: 0 }}>
            <FolderGlyph folder={folder} />
          </span>

          {renamingId === folder.id ? (
            <input
              autoFocus
              value={renameDraft}
              onChange={(e) => setRenameDraft(e.target.value)}
              onClick={(e) => e.stopPropagation()}
              onBlur={() => commitRename('folder', folder.id)}
              onKeyDown={(e) => {
                if (e.key === 'Enter') commitRename('folder', folder.id);
                if (e.key === 'Escape') setRenamingId(null);
              }}
              className="input-dark"
              style={{ padding: '2px 6px', fontSize: 13, height: 24 }}
            />
          ) : (
            <span style={{ flex: 1, minWidth: 0, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
              {folder.name}
            </span>
          )}

          <div className="tree-row-actions">
            <button
              type="button"
              className="tree-icon-btn"
              aria-label={`Actions for ${folder.name}`}
              onClick={(e) => openMenuAt(e, 'folder', folder)}
            >
              <MoreHorizontal size={14} />
            </button>
            <button
              type="button"
              className="tree-icon-btn"
              aria-label={`Add inside ${folder.name}`}
              onClick={(e) => openMenuAt(e, 'add', folder)}
            >
              <Plus size={14} />
            </button>
          </div>
        </div>

        {isOpen && (
          <div>
            {childFolders.map((sub) => renderFolderNode(sub, depth + 1))}
            {childItems.map((item) => renderItemNode(item, depth + 1))}
          </div>
        )}
      </div>
    );
  };

  const renderItemNode = (item, depth) => {
    const isActive = selectedItemId === item.id;
    return (
      <div
        key={item.id}
        role="treeitem"
        aria-level={depth + 1}
        aria-selected={isActive}
        draggable={renamingId !== item.id}
        onDragStart={(e) => {
          e.dataTransfer.setData('application/x-mantheonum-node', JSON.stringify({ kind: 'item', id: item.id }));
          e.dataTransfer.effectAllowed = 'move';
        }}
        onClick={() => {
          onSelectFolder(item.folder_id);
          onSelectItem(item.id);
        }}
        onDoubleClick={() => {
          setRenamingId(item.id);
          setRenameDraft(item.title);
        }}
        onContextMenu={(e) => {
          e.preventDefault();
          openMenuAt(e, 'item', item);
        }}
        className={`tree-row ${isActive ? 'active' : ''}`}
        style={{ paddingLeft: 18 + depth * 14 }}
      >
        <span style={{ width: 18, display: 'inline-flex', justifyContent: 'center', flexShrink: 0 }}>
          <ItemGlyph item={item} />
        </span>

        {renamingId === item.id ? (
          <input
            autoFocus
            value={renameDraft}
            onChange={(e) => setRenameDraft(e.target.value)}
            onClick={(e) => e.stopPropagation()}
            onBlur={() => commitRename('item', item.id)}
            onKeyDown={(e) => {
              if (e.key === 'Enter') commitRename('item', item.id);
              if (e.key === 'Escape') setRenamingId(null);
            }}
            className="input-dark"
            style={{ padding: '2px 6px', fontSize: 13, height: 24 }}
          />
        ) : (
          <span style={{ flex: 1, minWidth: 0, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
            {item.title}
          </span>
        )}

        <div className="tree-row-actions">
          <button
            type="button"
            className="tree-icon-btn"
            aria-label={`Actions for ${item.title}`}
            onClick={(e) => openMenuAt(e, 'item', item)}
          >
            <MoreHorizontal size={14} />
          </button>
        </div>
      </div>
    );
  };

  const rootFolders = childrenFolders.get(null) ?? [];

  return (
    <aside
      className="tree-sidebar"
      style={{ width: isMobile ? '100%' : sidebarWidth }}
      aria-label="Folders tree sidebar"
    >
      {/* Favorites Section */}
      {favorites.length > 0 && (
        <div style={{ marginBottom: 4 }}>
          <button
            type="button"
            className="tree-section-btn"
            aria-expanded={favoritesOpen}
            onClick={() => setFavoritesOpen((v) => !v)}
          >
            <span>Favorites</span>
            <ChevronRight
              size={12}
              style={{
                transform: favoritesOpen ? 'rotate(90deg)' : 'rotate(0deg)',
                transition: 'transform 120ms ease-out',
              }}
            />
          </button>
          {favoritesOpen && (
            <div style={{ display: 'flex', flexDirection: 'column', gap: 2 }}>
              {favorites.map((fav) =>
                fav.kind === 'folder' ? (
                  <button
                    key={`fav-f-${fav.data.id}`}
                    type="button"
                    className={`tree-row ${selectedFolderId === fav.data.id && !selectedItemId ? 'active' : ''}`}
                    style={{ paddingLeft: 10, width: '100%', textAlign: 'left' }}
                    onClick={() => onSelectFolder(fav.data.id)}
                  >
                    <FolderGlyph folder={fav.data} />
                    <span style={{ flex: 1, minWidth: 0, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                      {fav.data.name}
                    </span>
                  </button>
                ) : (
                  <button
                    key={`fav-i-${fav.data.id}`}
                    type="button"
                    className={`tree-row ${selectedItemId === fav.data.id ? 'active' : ''}`}
                    style={{ paddingLeft: 10, width: '100%', textAlign: 'left' }}
                    onClick={() => {
                      onSelectFolder(fav.data.folder_id);
                      onSelectItem(fav.data.id);
                    }}
                  >
                    <ItemGlyph item={fav.data} />
                    <span style={{ flex: 1, minWidth: 0, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                      {fav.data.title}
                    </span>
                  </button>
                ),
              )}
            </div>
          )}
        </div>
      )}

      {/* Private Tree Section */}
      <div
        onDragOver={(e) => {
          if (e.dataTransfer.types.includes('application/x-mantheonum-node')) e.preventDefault();
        }}
        onDrop={(e) => {
          if (e.target !== e.currentTarget) return;
          const raw = e.dataTransfer.getData('application/x-mantheonum-node');
          setDropHint(null);
          if (!raw) return;
          try {
            const payload = JSON.parse(raw);
            if (payload.kind === 'folder') {
              onMoveFolder(payload.id, null, Date.now());
            }
          } catch {
            // ignore
          }
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', paddingRight: 4 }}>
          <button
            type="button"
            className="tree-section-btn"
            aria-expanded={privateOpen}
            onClick={() => setPrivateOpen((v) => !v)}
          >
            <span>Private</span>
            <ChevronRight
              size={12}
              style={{
                transform: privateOpen ? 'rotate(90deg)' : 'rotate(0deg)',
                transition: 'transform 120ms ease-out',
              }}
            />
          </button>
          <button
            type="button"
            className="tree-icon-btn"
            aria-label="New top-level folder"
            title="New folder"
            onClick={() => {
              setPrivateOpen(true);
              setAddingRootFolder(true);
            }}
          >
            <Plus size={14} />
          </button>
        </div>

        {privateOpen && (
          <div role="tree" aria-label="Private folders and items" style={{ display: 'flex', flexDirection: 'column', gap: 1 }}>
            {rootFolders.map((folder) => renderFolderNode(folder, 0))}

            {addingRootFolder ? (
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  if (newRootName.trim()) {
                    onCreateFolder({ name: newRootName.trim(), parentId: null, color: 'purple' });
                  }
                  setNewRootName('');
                  setAddingRootFolder(false);
                }}
                style={{ padding: '4px 6px' }}
              >
                <input
                  autoFocus
                  className="input-dark"
                  placeholder="Folder name + Enter..."
                  value={newRootName}
                  onChange={(e) => setNewRootName(e.target.value)}
                  onBlur={() => {
                    if (newRootName.trim()) {
                      onCreateFolder({ name: newRootName.trim(), parentId: null, color: 'purple' });
                    }
                    setNewRootName('');
                    setAddingRootFolder(false);
                  }}
                  style={{ padding: '5px 8px', fontSize: 13 }}
                />
              </form>
            ) : (
              <button
                type="button"
                className="tree-row"
                style={{ paddingLeft: 10, color: 'var(--muted)', marginTop: 4 }}
                onClick={() => setAddingRootFolder(true)}
              >
                <Plus size={14} />
                <span>New folder</span>
              </button>
            )}
          </div>
        )}
      </div>

      {/* Resizable edge handle on Desktop */}
      {!isMobile && (
        <div
          className="tree-resize-handle"
          role="separator"
          aria-orientation="vertical"
          aria-label="Resize folders sidebar"
          onMouseDown={(e) => {
            const startX = e.clientX;
            const startW = sidebarWidth;
            const onMove = (ev) => {
              const nextW = Math.max(220, Math.min(440, startW + ev.clientX - startX));
              setSidebarWidth(nextW);
              localStorage.setItem(WIDTH_STORAGE_KEY, String(nextW));
            };
            const onUp = () => {
              window.removeEventListener('mousemove', onMove);
              window.removeEventListener('mouseup', onUp);
            };
            window.addEventListener('mousemove', onMove);
            window.addEventListener('mouseup', onUp);
          }}
        />
      )}

      {/* Floating Context / Action Popover Menu */}
      {menuState && (
        <div
          ref={menuRef}
          className="tree-popover"
          style={{ left: menuState.x, top: menuState.y }}
          role="menu"
        >
          {menuState.kind === 'add' && (
            <>
              <div className="mono-sm" style={{ padding: '4px 8px', color: 'var(--muted)', fontSize: 11 }}>
                ADD INSIDE /{menuState.target.name}
              </div>
              <button
                type="button"
                className="tree-menu-item"
                onClick={() => {
                  const fid = menuState.target.id;
                  setMenuState(null);
                  ensureExpanded(fid);
                  onCreateFolder({ name: 'New folder', parentId: fid, color: 'sky' });
                }}
              >
                <FolderPlus size={14} style={{ color: 'var(--purple)' }} />
                New sub-folder
              </button>
              <button
                type="button"
                className="tree-menu-item"
                onClick={() => {
                  const fid = menuState.target.id;
                  setMenuState(null);
                  ensureExpanded(fid);
                  onCreateNote(fid);
                }}
              >
                <FileText size={14} style={{ color: 'var(--sage)' }} />
                New note
              </button>
              <button
                type="button"
                className="tree-menu-item"
                onClick={() => {
                  const fid = menuState.target.id;
                  setMenuState(null);
                  ensureExpanded(fid);
                  onOpenCapture(fid);
                }}
              >
                <Link2 size={14} style={{ color: 'var(--sky)' }} />
                Save link
              </button>
            </>
          )}

          {menuState.kind === 'folder' && (
            <>
              <button
                type="button"
                className="tree-menu-item"
                onClick={() => {
                  onUpdateFolderMeta(menuState.target.id, { favorite: !menuState.target.favorite });
                  setMenuState(null);
                }}
              >
                <Star size={14} style={{ color: menuState.target.favorite ? 'var(--yellow)' : 'var(--muted)' }} />
                {menuState.target.favorite ? 'Remove from favorites' : 'Add to favorites'}
              </button>

              {!menuState.target.is_inbox && (
                <button
                  type="button"
                  className="tree-menu-item"
                  onClick={() => {
                    setRenamingId(menuState.target.id);
                    setRenameDraft(menuState.target.name);
                    setMenuState(null);
                  }}
                >
                  <Pencil size={14} />
                  Rename
                </button>
              )}

              <button
                type="button"
                className="tree-menu-item"
                onClick={() => {
                  const fid = menuState.target.id;
                  setMenuState(null);
                  ensureExpanded(fid);
                  onCreateFolder({ name: 'New folder', parentId: fid, color: 'sky' });
                }}
              >
                <FolderPlus size={14} />
                Add sub-folder
              </button>

              <button
                type="button"
                className="tree-menu-item"
                onClick={() => {
                  const fid = menuState.target.id;
                  setMenuState(null);
                  ensureExpanded(fid);
                  onCreateNote(fid);
                }}
              >
                <FileText size={14} />
                Add note inside
              </button>

              <div style={{ padding: '4px 8px', borderTop: '1px solid var(--outline-variant)', marginTop: 2 }}>
                <div className="mono-sm" style={{ color: 'var(--muted)', fontSize: 10, marginBottom: 4 }}>
                  ICON
                </div>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: 4 }}>
                  {EMOJI_CHOICES.map((em) => (
                    <button
                      key={em}
                      type="button"
                      className="tree-icon-btn"
                      onClick={() => {
                        onUpdateFolderMeta(menuState.target.id, { icon: em });
                        setMenuState(null);
                      }}
                    >
                      {em}
                    </button>
                  ))}
                  {menuState.target.icon && (
                    <button
                      type="button"
                      className="mono-sm"
                      style={{ color: 'var(--muted)', padding: '2px 6px' }}
                      onClick={() => {
                        onUpdateFolderMeta(menuState.target.id, { icon: null });
                        setMenuState(null);
                      }}
                    >
                      Reset
                    </button>
                  )}
                </div>
              </div>

              {!menuState.target.is_inbox && (
                <button
                  type="button"
                  className="tree-menu-item danger"
                  onClick={() => {
                    const fid = menuState.target.id;
                    setMenuState(null);
                    onDeleteFolder(fid);
                  }}
                >
                  <Trash2 size={14} />
                  Delete folder
                </button>
              )}
            </>
          )}

          {menuState.kind === 'item' && (
            <>
              <button
                type="button"
                className="tree-menu-item"
                onClick={() => {
                  onUpdateItemMeta(menuState.target.id, { favorite: !menuState.target.favorite });
                  setMenuState(null);
                }}
              >
                <Star size={14} style={{ color: menuState.target.favorite ? 'var(--yellow)' : 'var(--muted)' }} />
                {menuState.target.favorite ? 'Remove from favorites' : 'Add to favorites'}
              </button>

              <button
                type="button"
                className="tree-menu-item"
                onClick={() => {
                  setRenamingId(menuState.target.id);
                  setRenameDraft(menuState.target.title);
                  setMenuState(null);
                }}
              >
                <Pencil size={14} />
                Rename
              </button>

              <button
                type="button"
                className="tree-menu-item"
                onClick={() => {
                  const iid = menuState.target.id;
                  setMenuState(null);
                  onDuplicateItem(iid);
                }}
              >
                <Copy size={14} />
                Duplicate
              </button>

              <div style={{ padding: '4px 8px', borderTop: '1px solid var(--outline-variant)', marginTop: 2 }}>
                <div className="mono-sm" style={{ color: 'var(--muted)', fontSize: 10, marginBottom: 4 }}>
                  ICON
                </div>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: 4 }}>
                  {EMOJI_CHOICES.map((em) => (
                    <button
                      key={em}
                      type="button"
                      className="tree-icon-btn"
                      onClick={() => {
                        onUpdateItemMeta(menuState.target.id, { icon: em });
                        setMenuState(null);
                      }}
                    >
                      {em}
                    </button>
                  ))}
                  {menuState.target.icon && (
                    <button
                      type="button"
                      className="mono-sm"
                      style={{ color: 'var(--muted)', padding: '2px 6px' }}
                      onClick={() => {
                        onUpdateItemMeta(menuState.target.id, { icon: null });
                        setMenuState(null);
                      }}
                    >
                      Reset
                    </button>
                  )}
                </div>
              </div>

              <button
                type="button"
                className="tree-menu-item danger"
                onClick={() => {
                  const iid = menuState.target.id;
                  setMenuState(null);
                  onDeleteItem(iid);
                }}
              >
                <Trash2 size={14} />
                Delete item
              </button>
            </>
          )}
        </div>
      )}
    </aside>
  );
}
