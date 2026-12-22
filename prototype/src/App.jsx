import { useCallback, useEffect, useMemo, useState } from 'react';
import {
  Bell,
  BellOff,
  FolderOpen,
  Home,
  Monitor,
  Plus,
  Search,
  Settings,
  Smartphone,
} from 'lucide-react';
import {
  STORAGE_KEY,
  addBlock,
  addCapturedItem,
  addFolder,
  addTask,
  createEmptyWorkspace,
  createSeededWorkspace,
  deleteBlock,
  duplicateItem,
  loadWorkspace,
  moveFolder,
  moveItemToFolder,
  mutateWorkspace,
  runSyncPush,
  saveWorkspace,
  softDeleteItem,
  softDeleteTask,
  stopDailyTask,
  updateBlock,
  updateFolderMeta,
  updateItemMeta,
  upsertTaskLog,
} from './core/store.js';
import { formatTimeHHMM, toLocalDateStr } from './core/dates.js';
import { getDueReminders } from './core/taskEngine.js';
import { SyncBadge } from './components/SyncBadge.jsx';
import { TodayView } from './components/TodayView.jsx';
import { FoldersView } from './components/FoldersView.jsx';
import { SettingsView } from './components/SettingsView.jsx';
import { AddTaskModal } from './components/AddTaskModal.jsx';
import { CaptureModal } from './components/CaptureModal.jsx';
import { SearchModal } from './components/SearchModal.jsx';

export default function App() {
  const [db, setDb] = useState(() => loadWorkspace());
  const [activeTab, setActiveTab] = useState('today'); // 'today' | 'folders' | 'settings'
  const [selectedDate, setSelectedDate] = useState(() => toLocalDateStr());
  const [selectedFolderId, setSelectedFolderId] = useState(() => {
    const initial = loadWorkspace();
    return initial.folders.find((f) => !f.deleted_at && !f.is_inbox)?.id || initial.folders[0]?.id || null;
  });
  const [selectedItemId, setSelectedItemId] = useState(null);

  const [addTaskOpen, setAddTaskOpen] = useState(false);
  const [captureOpen, setCaptureOpen] = useState(false);
  const [captureMode, setCaptureMode] = useState('link');
  const [captureDefaultFolder, setCaptureDefaultFolder] = useState(null);
  const [searchOpen, setSearchOpen] = useState(false);
  const [mobileAddMenu, setMobileAddMenu] = useState(false);
  const [simulatedNow, setSimulatedNow] = useState(() => new Date());
  const [toastMsg, setToastMsg] = useState('');
  const [windowWidth, setWindowWidth] = useState(() =>
    typeof window !== 'undefined' ? window.innerWidth : 1280,
  );

  const isMobile = db.settings.previewMode === 'mobile' || windowWidth < 720;

  useEffect(() => {
    const onResize = () => setWindowWidth(window.innerWidth);
    window.addEventListener('resize', onResize);
    return () => window.removeEventListener('resize', onResize);
  }, []);

  const showToast = useCallback((msg) => {
    setToastMsg(msg);
  }, []);

  useEffect(() => {
    if (!toastMsg) return;
    const t = setTimeout(() => setToastMsg(''), 3200);
    return () => clearTimeout(t);
  }, [toastMsg]);

  const applyMutation = useCallback((mutator, { autoSync = true } = {}) => {
    setDb((prev) => {
      let next = mutateWorkspace(prev, mutator);
      if (autoSync && !next.settings.offline) {
        next = mutateWorkspace(next, (draft) => {
          runSyncPush(draft);
        });
      }
      return next;
    });
  }, []);

  const handleSyncNow = useCallback(() => {
    setDb((prev) => {
      const syncing = {
        ...prev,
        sync_state: { ...prev.sync_state, status: 'syncing' },
      };
      return syncing;
    });
    setTimeout(() => {
      setDb((prev) => {
        const next = mutateWorkspace(prev, (draft) => {
          runSyncPush(draft);
        });
        return next;
      });
    }, 240);
  }, []);

  // Keyboard shortcuts: Ctrl+K (Search), Ctrl+Shift+S (Capture), Esc (Close modals)
  useEffect(() => {
    const onKeyDown = (e) => {
      const mod = e.ctrlKey || e.metaKey;
      if (mod && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        setSearchOpen((v) => !v);
      } else if (mod && e.shiftKey && e.key.toLowerCase() === 's') {
        e.preventDefault();
        setCaptureDefaultFolder(null);
        setCaptureMode('link');
        setCaptureOpen(true);
      } else if (e.key === 'Escape') {
        setSearchOpen(false);
        setCaptureOpen(false);
        setAddTaskOpen(false);
        setMobileAddMenu(false);
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, []);

  const todayStr = toLocalDateStr();
  const dueReminders = useMemo(
    () => getDueReminders(db.tasks, db.task_logs, todayStr, simulatedNow),
    [db.tasks, db.task_logs, todayStr, simulatedNow],
  );

  const handleTaskAction = (taskId, logDate, action) => {
    if (action === 'snooze') {
      const snoozeUntil = new Date(simulatedNow.getTime() + 15 * 60 * 1000).toISOString();
      applyMutation((draft) => {
        upsertTaskLog(draft, {
          taskId,
          logDate,
          status: 'pending',
          snoozedUntil: snoozeUntil,
        });
      });
      showToast('Reminder snoozed +15m');
      return;
    }
    applyMutation((draft) => {
      upsertTaskLog(draft, { taskId, logDate, status: action });
    });
    if (action === 'done') showToast('Marked done');
    if (action === 'skipped') showToast('Skipped for today');
  };

  const handleSimulateReminder = () => {
    const nowTime = formatTimeHHMM(new Date());
    const pendingWithoutTime = db.tasks.find((t) => {
      if (t.deleted_at) return false;
      const log = db.task_logs.find((l) => l.task_id === t.id && l.log_date === todayStr);
      return !log || log.status === 'pending';
    });

    if (pendingWithoutTime) {
      applyMutation((draft) => {
        const target = draft.tasks.find((t) => t.id === pendingWithoutTime.id);
        if (target) {
          target.remind_time = nowTime;
          target.start_date = target.start_date > todayStr ? todayStr : target.start_date;
        }
        const existingLog = draft.task_logs.find(
          (l) => l.task_id === pendingWithoutTime.id && l.log_date === todayStr,
        );
        if (existingLog) existingLog.snoozed_until = null;
      });
      setSimulatedNow(new Date());
      if (typeof Notification !== 'undefined' && Notification.permission === 'granted') {
        new Notification('MANTHEONUM — Did you do this?', {
          body: `${nowTime} • ${pendingWithoutTime.title}`,
        });
      }
      showToast(`Reminder active: ${pendingWithoutTime.title}`);
    } else {
      applyMutation((draft) => {
        addTask(draft, {
          title: 'Check saved links in Inbox',
          kind: 'once',
          startDate: todayStr,
          remindTime: nowTime,
        });
      });
      setSimulatedNow(new Date());
      showToast('Created & triggered test reminder');
    }
  };

  const handleRequestNotifications = async () => {
    if (typeof Notification === 'undefined') {
      showToast('Browser notifications API not available here');
      return;
    }
    const res = await Notification.requestPermission();
    applyMutation((draft) => {
      draft.settings.notificationsStatus = res;
    });
    showToast(`Notification permission: ${res}`);
  };

  const handleSaveQuickNote = (noteItem, noteBlock, text) => {
    applyMutation((draft) => {
      if (noteItem && noteBlock) {
        updateBlock(draft, noteBlock.id, { text });
      } else if (noteItem) {
        addBlock(draft, { itemId: noteItem.id, type: 'text', content: { text } });
      } else {
        addCapturedItem(draft, {
          type: 'note',
          title: 'Quick Note',
          noteText: text,
        });
      }
    });
    showToast('Quick note saved locally');
  };

  const handleExportJson = () => {
    const blob = new Blob([JSON.stringify(db, null, 2)], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `mantheonum-export-${toLocalDateStr()}.json`;
    a.click();
    URL.revokeObjectURL(url);
    showToast('Workspace exported as JSON');
  };

  const initials = (db.settings.userName || 'U').trim().slice(0, 2).toUpperCase();

  const notificationsBanner = db.settings.notificationsStatus === 'denied' && (
    <div
      className="nested-box"
      style={{
        background: 'var(--raised)',
        border: '1px solid var(--yellow)',
        display: 'flex',
        alignItems: 'center',
        justifyContent: 'space-between',
        gap: 10,
        flexWrap: 'wrap',
      }}
    >
      <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
        <BellOff size={18} style={{ color: 'var(--yellow)', flexShrink: 0 }} />
        <div>
          <strong style={{ fontSize: 13 }}>Notifications are blocked</strong>
          <div style={{ fontSize: 12, color: 'var(--muted)' }}>
            Reminders won&apos;t ring when the app is closed until notifications are allowed.
          </div>
        </div>
      </div>
      <button
        type="button"
        onClick={() => {
          applyMutation((draft) => {
            draft.settings.notificationsStatus = 'granted';
          });
          handleRequestNotifications();
        }}
        className="pill pill-yellow"
      >
        Fix / Enable
      </button>
    </div>
  );

  const pageContent = (
    <>
      {notificationsBanner}

      {activeTab === 'today' && (
        <TodayView
          db={db}
          selectedDate={selectedDate}
          onChangeDate={setSelectedDate}
          isMobile={isMobile}
          simulatedNow={simulatedNow}
          onSimulateReminder={handleSimulateReminder}
          onTaskAction={handleTaskAction}
          onStopDaily={(taskId, endDate) => {
            applyMutation((draft) => stopDailyTask(draft, taskId, endDate));
            showToast('Daily task stopped (history kept)');
          }}
          onDeleteTask={(taskId) => {
            applyMutation((draft) => softDeleteTask(draft, taskId));
            showToast('Task deleted');
          }}
          onOpenAddTask={() => setAddTaskOpen(true)}
          onOpenCapture={() => {
            setCaptureDefaultFolder(null);
            setCaptureMode('link');
            setCaptureOpen(true);
          }}
          onOpenNewNote={() => {
            setCaptureDefaultFolder(null);
            setCaptureMode('note');
            setCaptureOpen(true);
          }}
          onOpenFolders={(folderId) => {
            if (folderId) setSelectedFolderId(folderId);
            setActiveTab('folders');
          }}
          onOpenItem={(item) => {
            setSelectedFolderId(item.folder_id);
            setSelectedItemId(item.id);
            setActiveTab('folders');
          }}
          onSaveQuickNote={handleSaveQuickNote}
          onSyncNow={handleSyncNow}
        />
      )}

      {activeTab === 'folders' && (
        <FoldersView
          db={db}
          isMobile={isMobile}
          selectedFolderId={selectedFolderId}
          selectedItemId={selectedItemId}
          onSelectFolder={(fid) => {
            setSelectedFolderId(fid);
            setSelectedItemId(null);
          }}
          onSelectItem={(iid) => setSelectedItemId(iid)}
          onCreateFolder={(payload) => {
            let createdId = null;
            applyMutation((draft) => {
              const f = addFolder(draft, payload);
              createdId = f.id;
            });
            if (createdId) {
              setSelectedFolderId(createdId);
              setSelectedItemId(null);
            }
          }}
          onUpdateFolderMeta={(fid, patch) => {
            applyMutation((draft) => updateFolderMeta(draft, fid, patch));
          }}
          onMoveFolder={(fid, newParentId, newSortKey) => {
            let ok = true;
            applyMutation((draft) => {
              ok = moveFolder(draft, fid, newParentId, newSortKey);
            });
            if (!ok) {
              showToast("A folder can't be moved inside itself");
            } else {
              showToast('Folder moved');
            }
          }}
          onDeleteFolder={(fid) => {
            applyMutation((draft) => {
              const f = draft.folders.find((x) => x.id === fid);
              if (f && !f.is_inbox) {
                f.deleted_at = new Date().toISOString();
                f.version += 1;
              }
            });
            const inbox = db.folders.find((f) => f.is_inbox);
            setSelectedFolderId(inbox?.id || null);
            setSelectedItemId(null);
            showToast('Folder deleted');
          }}
          onOpenCapture={(fid) => {
            setCaptureDefaultFolder(fid || null);
            setCaptureMode('link');
            setCaptureOpen(true);
          }}
          onCreateNote={(fid) => {
            let created = null;
            applyMutation((draft) => {
              created = addCapturedItem(draft, {
                folderId: fid,
                type: 'note',
                title: 'Untitled Note',
                noteText: 'Write here or add checklist/code blocks below...',
              });
            });
            if (created) {
              setSelectedFolderId(created.folder_id);
              setSelectedItemId(created.id);
            }
          }}
          onAttachFile={({ folderId, title, fileMeta }) => {
            let created = null;
            applyMutation((draft) => {
              created = addCapturedItem(draft, {
                folderId,
                type: 'file',
                title,
                source: 'File',
                fileMeta,
              });
            });
            if (created) setSelectedItemId(created.id);
            showToast(`Attached ${title}`);
          }}
          onUpdateItemMeta={(iid, patch) => {
            applyMutation((draft) => updateItemMeta(draft, iid, patch));
          }}
          onDuplicateItem={(iid) => {
            let copy = null;
            applyMutation((draft) => {
              copy = duplicateItem(draft, iid);
            });
            if (copy) {
              setSelectedFolderId(copy.folder_id);
              setSelectedItemId(copy.id);
              showToast(`Duplicated "${copy.title}"`);
            }
          }}
          onMoveItem={(itemId, folderId) => {
            applyMutation((draft) => moveItemToFolder(draft, itemId, folderId));
            setSelectedFolderId(folderId);
            showToast('Item moved');
          }}
          onDeleteItem={(itemId) => {
            applyMutation((draft) => softDeleteItem(draft, itemId));
            setSelectedItemId(null);
            showToast('Item deleted');
          }}
          onAddBlock={(itemId, type, content) => {
            applyMutation((draft) => addBlock(draft, { itemId, type, content }));
          }}
          onUpdateBlock={(blockId, content, moveDir = 0) => {
            applyMutation((draft) => {
              if (moveDir !== 0) {
                const target = draft.blocks.find((b) => b.id === blockId);
                if (!target) return;
                const siblings = draft.blocks
                  .filter((b) => b.item_id === target.item_id && !b.deleted_at)
                  .sort((a, b) => (a.sort_key ?? 0) - (b.sort_key ?? 0));
                const idx = siblings.findIndex((b) => b.id === blockId);
                const swapIdx = idx + moveDir;
                if (swapIdx >= 0 && swapIdx < siblings.length) {
                  const other = siblings[swapIdx];
                  const tmp = target.sort_key;
                  target.sort_key = other.sort_key;
                  other.sort_key = tmp;
                }
              } else {
                updateBlock(draft, blockId, content);
              }
            });
          }}
          onDeleteBlock={(blockId) => {
            applyMutation((draft) => deleteBlock(draft, blockId));
          }}
          onAddTagToItem={(itemId, tagName) => {
            applyMutation((draft) => {
              const clean = tagName.replace(/^#/, '').trim().toLowerCase();
              if (!clean) return;
              let tag = draft.tags.find((t) => !t.deleted_at && t.name === clean);
              if (!tag) {
                tag = {
                  id: crypto.randomUUID(),
                  user_id: draft.folders[0]?.user_id,
                  created_at: new Date().toISOString(),
                  updated_at: new Date().toISOString(),
                  deleted_at: null,
                  version: 1,
                  server_seq: 0,
                  name: clean,
                };
                draft.tags.push(tag);
              }
              draft.item_tags.push({
                id: crypto.randomUUID(),
                user_id: draft.folders[0]?.user_id,
                created_at: new Date().toISOString(),
                updated_at: new Date().toISOString(),
                deleted_at: null,
                version: 1,
                server_seq: 0,
                item_id: itemId,
                tag_id: tag.id,
              });
            });
          }}
        />
      )}

      {activeTab === 'settings' && (
        <SettingsView
          db={db}
          onUpdateSettings={(patch) => {
            applyMutation((draft) => {
              Object.assign(draft.settings, patch);
              if (patch.offline === false) {
                runSyncPush(draft);
              }
            }, { autoSync: false });
          }}
          onSyncNow={handleSyncNow}
          onRequestNotifications={handleRequestNotifications}
          onSimulateReminder={handleSimulateReminder}
          onExportJson={handleExportJson}
          onResetSample={() => {
            const seeded = createSeededWorkspace(db.settings.userName);
            saveWorkspace(seeded);
            setDb(seeded);
            setSelectedFolderId(seeded.folders[1]?.id || seeded.folders[0]?.id);
            setSelectedItemId(null);
            showToast('Reset to sample workspace');
          }}
          onClearAll={() => {
            const empty = createEmptyWorkspace(db.settings.userName);
            localStorage.removeItem(STORAGE_KEY);
            saveWorkspace(empty);
            setDb(empty);
            setSelectedFolderId(empty.folders[0]?.id || null);
            setSelectedItemId(null);
            showToast('Cleared all data — first-run empty state');
          }}
        />
      )}
    </>
  );

  const modals = (
    <>
      <AddTaskModal
        isOpen={addTaskOpen}
        isMobile={isMobile}
        defaultDate={selectedDate}
        onClose={() => setAddTaskOpen(false)}
        onSave={(payload) => {
          applyMutation((draft) => addTask(draft, payload));
          showToast(`Added "${payload.title}"`);
        }}
      />

      <CaptureModal
        isOpen={captureOpen}
        isMobile={isMobile}
        folders={db.folders}
        defaultFolderId={captureDefaultFolder}
        initialMode={captureMode}
        onClose={() => setCaptureOpen(false)}
        onSave={(payload) => {
          let created = null;
          applyMutation((draft) => {
            created = addCapturedItem(draft, payload);
          });
          if (created) {
            setSelectedFolderId(created.folder_id);
            setSelectedItemId(created.id);
          }
          showToast(`Saved "${payload.title}"`);
        }}
      />

      <SearchModal
        isOpen={searchOpen}
        db={db}
        onClose={() => setSearchOpen(false)}
        onPickTask={(t) => {
          setSelectedDate(t.start_date > todayStr ? t.start_date : todayStr);
          setActiveTab('today');
        }}
        onPickFolder={(fid) => {
          setSelectedFolderId(fid);
          setSelectedItemId(null);
          setActiveTab('folders');
        }}
        onPickItem={(item) => {
          setSelectedFolderId(item.folder_id);
          setSelectedItemId(item.id);
          setActiveTab('folders');
        }}
      />

      {mobileAddMenu && (
        <div className="sheet-backdrop" onClick={() => setMobileAddMenu(false)}>
          <div className="bottom-sheet" onClick={(e) => e.stopPropagation()} style={{ gap: 10 }}>
            <h2 className="title-md">QUICK ADD</h2>
            <button
              type="button"
              onClick={() => {
                setMobileAddMenu(false);
                setAddTaskOpen(true);
              }}
              className="pill pill-coral"
              style={{ justifyContent: 'center', minHeight: 48, fontSize: 14 }}
            >
              <Plus size={16} /> New Task (Today / Daily / N days)
            </button>
            <button
              type="button"
              onClick={() => {
                setMobileAddMenu(false);
                setCaptureMode('note');
                setCaptureOpen(true);
              }}
              className="pill pill-sage"
              style={{ justifyContent: 'center', minHeight: 48, fontSize: 14 }}
            >
              <Plus size={16} /> New Note
            </button>
            <button
              type="button"
              onClick={() => {
                setMobileAddMenu(false);
                setCaptureMode('link');
                setCaptureOpen(true);
              }}
              className="pill pill-purple"
              style={{ justifyContent: 'center', minHeight: 48, fontSize: 14 }}
            >
              <Plus size={16} /> Share-to-Folder Link
            </button>
          </div>
        </div>
      )}

      {toastMsg && (
        <div
          role="status"
          className="pill pill-light mono-sm"
          style={{
            position: 'fixed',
            bottom: isMobile ? 84 : 24,
            right: 24,
            zIndex: 80,
            padding: '10px 16px',
            boxShadow: '0 10px 30px rgba(0,0,0,0.45)',
          }}
        >
          {toastMsg}
        </div>
      )}
    </>
  );

  const rootClass = db.settings.reducedMotion ? 'reduced-motion' : '';

  if (db.settings.previewMode === 'mobile' && windowWidth >= 720) {
    return (
      <div className={`mobile-frame-outer ${rootClass}`}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
          <span className="mono-sm" style={{ color: 'var(--muted)' }}>
            MANTHEONUM • Android Layout Preview
          </span>
          <button
            type="button"
            onClick={() =>
              applyMutation((draft) => {
                draft.settings.previewMode = 'desktop';
              }, { autoSync: false })
            }
            className="pill pill-sky"
          >
            <Monitor size={14} /> Switch to Desktop
          </button>
        </div>

        <div className="mobile-device">
          {/* Mobile Header */}
          <header style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
            <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
              <span className="avatar-pill">{initials}</span>
              <div>
                <div style={{ fontWeight: 600, fontSize: 15 }}>Hi, {db.settings.userName}!</div>
                <SyncBadge
                  syncState={db.sync_state}
                  outboxCount={db.outbox.length}
                  offline={db.settings.offline}
                  onSyncNow={handleSyncNow}
                  onRetry={handleSyncNow}
                />
              </div>
            </div>
            <div style={{ display: 'flex', gap: 6 }}>
              <button
                type="button"
                aria-label="Search workspace"
                onClick={() => setSearchOpen(true)}
                className="icon-circle"
                style={{ background: 'var(--pill-light)', color: 'var(--on-pill-light)' }}
              >
                <Search size={16} />
              </button>
              <button
                type="button"
                aria-label="Test reminder"
                onClick={handleSimulateReminder}
                className="icon-circle"
                style={{ background: 'var(--pill-light)', color: 'var(--on-pill-light)', position: 'relative' }}
              >
                <Bell size={16} />
                {dueReminders.length > 0 && (
                  <span
                    style={{
                      position: 'absolute',
                      top: 6,
                      right: 6,
                      width: 8,
                      height: 8,
                      borderRadius: 9999,
                      background: 'var(--coral)',
                    }}
                  />
                )}
              </button>
            </div>
          </header>

          <main style={{ flex: 1, minWidth: 0, overflowY: 'auto', overflowX: 'hidden' }}>{pageContent}</main>

          {/* Mobile Bottom Bar: Today, Folders, Add, Settings */}
          <nav aria-label="Mobile navigation" className="mobile-bottom-nav">
            <button
              type="button"
              onClick={() => setActiveTab('today')}
              className={`mobile-nav-btn ${activeTab === 'today' ? 'active' : ''}`}
            >
              <Home size={18} />
              Today
            </button>
            <button
              type="button"
              onClick={() => setActiveTab('folders')}
              className={`mobile-nav-btn ${activeTab === 'folders' ? 'active' : ''}`}
            >
              <FolderOpen size={18} />
              Folders
            </button>
            <button
              type="button"
              onClick={() => setMobileAddMenu(true)}
              className="mobile-nav-btn"
            >
              <Plus size={18} />
              Add
            </button>
            <button
              type="button"
              onClick={() => setActiveTab('settings')}
              className={`mobile-nav-btn ${activeTab === 'settings' ? 'active' : ''}`}
            >
              <Settings size={18} />
              Settings
            </button>
          </nav>
        </div>

        {modals}
      </div>
    );
  }

  return (
    <div className={`app-shell ${rootClass}`}>
      {/* Desktop Left Icon Rail */}
      <aside className="left-rail">
        <div className="rail-stack">
          <div className="brand-mark" title="MANTHEONUM">
            MN
          </div>

          <nav aria-label="Primary navigation" className="rail-nav">
            <button
              type="button"
              aria-label="Today"
              onClick={() => setActiveTab('today')}
              className={`rail-btn ${activeTab === 'today' ? 'active' : ''}`}
            >
              <Home size={19} />
            </button>
            <button
              type="button"
              aria-label="Folders"
              onClick={() => setActiveTab('folders')}
              className={`rail-btn ${activeTab === 'folders' ? 'active' : ''}`}
            >
              <FolderOpen size={19} />
            </button>
            <button
              type="button"
              aria-label="Search (Ctrl+K)"
              onClick={() => setSearchOpen(true)}
              className="rail-btn"
            >
              <Search size={19} />
            </button>
            <button
              type="button"
              aria-label="Settings"
              onClick={() => setActiveTab('settings')}
              className={`rail-btn ${activeTab === 'settings' ? 'active' : ''}`}
            >
              <Settings size={19} />
            </button>
          </nav>
        </div>

        <div className="rail-stack" style={{ gap: 12 }}>
          <button
            type="button"
            aria-label="Quick capture (Ctrl+Shift+S)"
            onClick={() => {
              setCaptureDefaultFolder(null);
              setCaptureMode('link');
              setCaptureOpen(true);
            }}
            className="rail-add-btn"
            title="Capture link or note (Ctrl+Shift+S)"
          >
            <Plus size={20} />
          </button>
          <button
            type="button"
            onClick={() => setActiveTab('settings')}
            className="avatar-pill"
            title={`Signed in as ${db.settings.userName}`}
          >
            {initials}
          </button>
        </div>
      </aside>

      {/* Main Content */}
      <div className="main-area">
        <header className="topbar">
          <div className="topbar-left">
            <span style={{ color: 'var(--muted)' }}>MANTHEONUM</span>
            <span style={{ color: 'var(--muted)' }}>/</span>
            <span style={{ fontWeight: 600, fontSize: 16 }}>
              {activeTab === 'today'
                ? `Hi, ${db.settings.userName} • Today`
                : activeTab === 'folders'
                ? 'Folders & Notes'
                : 'Settings & Sync'}
            </span>
            <SyncBadge
              syncState={db.sync_state}
              outboxCount={db.outbox.length}
              offline={db.settings.offline}
              onSyncNow={handleSyncNow}
              onRetry={handleSyncNow}
            />
          </div>

          <div className="topbar-right">
            <button
              type="button"
              onClick={() => setSearchOpen(true)}
              className="pill pill-light"
              style={{ minHeight: 38 }}
            >
              <Search size={14} />
              Search
              <span className="pill pill-dark mono-sm" style={{ padding: '2px 7px' }}>
                Ctrl+K
              </span>
            </button>

            <button
              type="button"
              onClick={() => {
                setCaptureDefaultFolder(null);
                setCaptureMode('link');
                setCaptureOpen(true);
              }}
              className="pill pill-purple"
              style={{ minHeight: 38 }}
            >
              <Plus size={14} />
              Capture
              <span className="pill pill-dark mono-sm" style={{ padding: '2px 7px' }}>
                Ctrl+Shift+S
              </span>
            </button>

            {windowWidth >= 720 && (
              <button
                type="button"
                onClick={() =>
                  applyMutation((draft) => {
                    draft.settings.previewMode = 'mobile';
                  }, { autoSync: false })
                }
                className="pill pill-raised"
                style={{ minHeight: 38 }}
                title="Preview Android Mobile Layout & Share Sheet"
              >
                <Smartphone size={14} />
                Mobile Preview
              </button>
            )}

            <button
              type="button"
              aria-label="Test reminder notification"
              onClick={handleSimulateReminder}
              className="icon-circle"
              style={{
                background: 'var(--pill-light)',
                color: 'var(--on-pill-light)',
                position: 'relative',
              }}
              title="Trigger reminder check"
            >
              <Bell size={16} />
              {dueReminders.length > 0 && (
                <span
                  style={{
                    position: 'absolute',
                    top: 6,
                    right: 6,
                    width: 8,
                    height: 8,
                    borderRadius: 9999,
                    background: 'var(--coral)',
                  }}
                />
              )}
            </button>
          </div>
        </header>

        <main>{pageContent}</main>
      </div>

      {/* Responsive bottom nav when viewport itself < 720px */}
      {windowWidth < 720 && (
        <nav aria-label="Mobile navigation" className="mobile-bottom-nav" style={{ position: 'fixed' }}>
          <button
            type="button"
            onClick={() => setActiveTab('today')}
            className={`mobile-nav-btn ${activeTab === 'today' ? 'active' : ''}`}
          >
            <Home size={18} />
            Today
          </button>
          <button
            type="button"
            onClick={() => setActiveTab('folders')}
            className={`mobile-nav-btn ${activeTab === 'folders' ? 'active' : ''}`}
          >
            <FolderOpen size={18} />
            Folders
          </button>
          <button
            type="button"
            onClick={() => setMobileAddMenu(true)}
            className="mobile-nav-btn"
          >
            <Plus size={18} />
            Add
          </button>
          <button
            type="button"
            onClick={() => setActiveTab('settings')}
            className={`mobile-nav-btn ${activeTab === 'settings' ? 'active' : ''}`}
          >
            <Settings size={18} />
            Settings
          </button>
        </nav>
      )}

      {modals}
    </div>
  );
}
