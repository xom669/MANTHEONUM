import { addDays, generateUuid, makeDeterministicLogId, toLocalDateStr } from './dates.js';
import { buildTaskDates } from './taskEngine.js';

export const STORAGE_KEY = 'mantheonum_prototype_db_v1';
export const MAX_FILE_BYTES = 25 * 1024 * 1024; // 25 MB limit from structure.md

const DEFAULT_USER_ID = '00000000-0000-4000-8000-000000000001';

function nowIso() {
  return new Date().toISOString();
}

function makeBaseRow(id = generateUuid(), userId = DEFAULT_USER_ID) {
  const ts = nowIso();
  return {
    id,
    user_id: userId,
    created_at: ts,
    updated_at: ts,
    deleted_at: null,
    version: 1,
    server_seq: 0,
  };
}

export function createEmptyWorkspace(userName = 'Dipanjan') {
  const inboxId = generateUuid();
  return {
    settings: {
      userName,
      offline: false,
      simulateSyncError: false,
      reducedMotion: false,
      notificationsStatus: 'default', // 'default' | 'granted' | 'denied'
      previewMode: 'desktop', // 'desktop' | 'mobile'
    },
    sync_state: {
      last_server_seq: 0,
      last_synced_at: null,
      status: 'synced', // 'synced' | 'syncing' | 'offline' | 'error'
      last_error: null,
    },
    outbox: [],
    tasks: [],
    task_logs: [],
    folders: [
      {
        ...makeBaseRow(inboxId),
        parent_id: null,
        name: 'Inbox',
        color: 'sage',
        is_inbox: true,
        sort_key: 0,
      },
    ],
    items: [],
    blocks: [],
    tags: [],
    item_tags: [],
  };
}

export function createSeededWorkspace(userName = 'Dipanjan', todayStr = toLocalDateStr()) {
  const db = createEmptyWorkspace(userName);
  const inboxFolder = db.folders[0];

  const learningId = generateUuid();
  const pythonId = generateUuid();
  const designId = generateUuid();
  const engId = generateUuid();

  db.folders.push(
    { ...makeBaseRow(learningId), parent_id: null, name: 'Learning', color: 'purple', is_inbox: false, sort_key: 1 },
    { ...makeBaseRow(pythonId), parent_id: learningId, name: 'Python-AI', color: 'sky', is_inbox: false, sort_key: 2 },
    { ...makeBaseRow(designId), parent_id: null, name: 'Design', color: 'coral', is_inbox: false, sort_key: 3 },
    { ...makeBaseRow(engId), parent_id: null, name: 'Engineering', color: 'sage', is_inbox: false, sort_key: 4 },
  );

  // Tasks covering all three kinds: daily, range, once
  const t1Id = generateUuid();
  const t2Id = generateUuid();
  const t3Id = generateUuid();
  const t4Id = generateUuid();
  const t5Id = generateUuid();

  const weekStart = addDays(todayStr, -6);

  db.tasks.push(
    {
      ...makeBaseRow(t1Id),
      title: 'Morning Hydration & Stretch',
      notes: '10 minutes mobility before opening messages.',
      kind: 'daily',
      ...buildTaskDates('daily', weekStart),
      remind_time: '07:30',
      sort_key: 1,
    },
    {
      ...makeBaseRow(t2Id),
      title: 'Triage Inbox Captures',
      notes: 'Move saved YouTube videos and reels out of Inbox.',
      kind: 'daily',
      ...buildTaskDates('daily', weekStart),
      remind_time: '09:00',
      sort_key: 2,
    },
    {
      ...makeBaseRow(t3Id),
      title: 'Read 10 pages',
      notes: '7-day reading sprint.',
      kind: 'range',
      ...buildTaskDates('range', addDays(todayStr, -2), 7),
      remind_time: '12:00',
      sort_key: 3,
    },
    {
      ...makeBaseRow(t4Id),
      title: 'Review Sync Architecture Notes',
      notes: 'Check outbox retry and local-first constraints.',
      kind: 'once',
      ...buildTaskDates('once', todayStr),
      remind_time: '10:30',
      sort_key: 4,
    },
    {
      ...makeBaseRow(t5Id),
      title: 'Evening Shutdown & Export Check',
      notes: 'Confirm all daily logs are marked.',
      kind: 'daily',
      ...buildTaskDates('daily', weekStart),
      remind_time: '21:30',
      sort_key: 5,
    },
  );

  // Seed historical task logs for past 6 days so streak and weekly momentum work immediately
  for (let offset = 6; offset >= 1; offset--) {
    const d = addDays(todayStr, -offset);
    for (const tid of [t1Id, t2Id, t5Id]) {
      db.task_logs.push({
        ...makeBaseRow(makeDeterministicLogId(tid, d)),
        task_id: tid,
        log_date: d,
        status: 'done',
        snoozed_until: null,
        completed_at: nowIso(),
      });
    }
    if (offset <= 2) {
      db.task_logs.push({
        ...makeBaseRow(makeDeterministicLogId(t3Id, d)),
        task_id: t3Id,
        log_date: d,
        status: 'done',
        snoozed_until: null,
        completed_at: nowIso(),
      });
    }
  }

  // Mark morning tasks done today, leave t3/t4/t5 pending so reminders & progress work right away
  for (const tid of [t1Id, t2Id]) {
    db.task_logs.push({
      ...makeBaseRow(makeDeterministicLogId(tid, todayStr)),
      task_id: tid,
      log_date: todayStr,
      status: 'done',
      snoozed_until: null,
      completed_at: nowIso(),
    });
  }

  // Items: Links (YouTube + Instagram with preview unavailable), Notes with blocks, File
  const itemYtId = generateUuid();
  const itemIgId = generateUuid();
  const itemNoteId = generateUuid();
  const itemInboxId = generateUuid();
  const itemDesignId = generateUuid();

  db.items.push(
    {
      ...makeBaseRow(itemYtId),
      folder_id: pythonId,
      type: 'link',
      title: 'Async Python Patterns & Task Queues',
      url: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      source: 'YouTube',
      domain: 'youtube.com',
      preview_status: 'ok',
      thumbnail_url: null,
      file_path: null,
      mime_type: null,
      size_bytes: null,
    },
    {
      ...makeBaseRow(itemIgId),
      folder_id: inboxFolder.id,
      type: 'link',
      title: 'Saved Reel from instagram.com',
      url: 'https://www.instagram.com/reel/C8xDemoReel/',
      source: 'Instagram',
      domain: 'instagram.com',
      preview_status: 'unavailable',
      thumbnail_url: null,
      file_path: null,
      mime_type: null,
      size_bytes: null,
    },
    {
      ...makeBaseRow(itemNoteId),
      folder_id: engId,
      type: 'note',
      title: 'Offline-First Sync Notes',
      url: null,
      source: 'Note',
      domain: null,
      preview_status: 'ok',
      thumbnail_url: null,
      file_path: null,
      mime_type: null,
      size_bytes: null,
    },
    {
      ...makeBaseRow(itemInboxId),
      folder_id: inboxFolder.id,
      type: 'note',
      title: 'Quick Capture Scratchpad',
      url: null,
      source: 'Note',
      domain: null,
      preview_status: 'ok',
      thumbnail_url: null,
      file_path: null,
      mime_type: null,
      size_bytes: null,
    },
    {
      ...makeBaseRow(itemDesignId),
      folder_id: designId,
      type: 'link',
      title: 'Bento Grid Layout Tokens Reference',
      url: 'https://m3.material.io/styles/color/system/overview',
      source: 'Web',
      domain: 'm3.material.io',
      preview_status: 'ok',
      thumbnail_url: null,
      file_path: null,
      mime_type: null,
      size_bytes: null,
    },
  );

  // Blocks for notes (text, checklist, code)
  db.blocks.push(
    {
      ...makeBaseRow(),
      item_id: itemNoteId,
      type: 'text',
      content: { text: 'Every change writes the row and an outbox entry in one local transaction.' },
      sort_key: 1,
    },
    {
      ...makeBaseRow(),
      item_id: itemNoteId,
      type: 'checklist',
      content: { text: 'Deterministic UUIDv5 log IDs per task + date', checked: true },
      sort_key: 2,
    },
    {
      ...makeBaseRow(),
      item_id: itemNoteId,
      type: 'checklist',
      content: { text: 'Keep both copies on note block version conflict', checked: false },
      sort_key: 3,
    },
    {
      ...makeBaseRow(),
      item_id: itemNoteId,
      type: 'code',
      content: { code: 'SELECT * FROM tasks WHERE start_date <= :d AND (end_date IS NULL OR :d <= end_date);' },
      sort_key: 4,
    },
    {
      ...makeBaseRow(),
      item_id: itemInboxId,
      type: 'text',
      content: { text: 'Drop quick links, thoughts, or files here before filing into folders.' },
      sort_key: 1,
    },
  );

  // Tags
  const tagSyncId = generateUuid();
  const tagPyId = generateUuid();
  const tagReelId = generateUuid();
  db.tags.push(
    { ...makeBaseRow(tagSyncId), name: 'sync' },
    { ...makeBaseRow(tagPyId), name: 'python' },
    { ...makeBaseRow(tagReelId), name: 'reel' },
  );
  db.item_tags.push(
    { ...makeBaseRow(), item_id: itemYtId, tag_id: tagPyId },
    { ...makeBaseRow(), item_id: itemIgId, tag_id: tagReelId },
    { ...makeBaseRow(), item_id: itemNoteId, tag_id: tagSyncId },
  );

  db.sync_state = {
    last_server_seq: 18,
    last_synced_at: nowIso(),
    status: 'synced',
    last_error: null,
  };

  return db;
}

export function loadWorkspace(storage = typeof localStorage !== 'undefined' ? localStorage : null) {
  if (!storage) return createSeededWorkspace();
  try {
    const raw = storage.getItem(STORAGE_KEY);
    if (!raw) {
      const seeded = createSeededWorkspace();
      storage.setItem(STORAGE_KEY, JSON.stringify(seeded));
      return seeded;
    }
    return JSON.parse(raw);
  } catch {
    return createSeededWorkspace();
  }
}

export function saveWorkspace(db, storage = typeof localStorage !== 'undefined' ? localStorage : null) {
  if (!storage) return;
  storage.setItem(STORAGE_KEY, JSON.stringify(db));
}

export function appendOutbox(db, tableName, rowId, operation, payload) {
  const nextSeq = (db.outbox.at(-1)?.seq ?? 0) + 1;
  db.outbox.push({
    seq: nextSeq,
    table_name: tableName,
    row_id: rowId,
    operation,
    payload,
    attempts: 0,
    created_at: nowIso(),
  });
}

export function mutateWorkspace(db, mutator, storage) {
  const next = structuredClone(db);
  mutator(next);
  if (next.settings.offline) {
    next.sync_state.status = 'offline';
  }
  saveWorkspace(next, storage);
  return next;
}

export function upsertTaskLog(db, { taskId, logDate, status, snoozedUntil = null }) {
  const logId = makeDeterministicLogId(taskId, logDate);
  const existing = db.task_logs.find((l) => l.id === logId);
  const ts = nowIso();
  if (existing) {
    existing.status = status;
    existing.snoozed_until = snoozedUntil;
    existing.completed_at = status === 'done' ? ts : null;
    existing.updated_at = ts;
    existing.deleted_at = null;
    existing.version += 1;
    appendOutbox(db, 'task_logs', existing.id, 'upsert', { ...existing });
    return existing;
  }
  const row = {
    ...makeBaseRow(logId),
    task_id: taskId,
    log_date: logDate,
    status,
    snoozed_until: snoozedUntil,
    completed_at: status === 'done' ? ts : null,
  };
  db.task_logs.push(row);
  appendOutbox(db, 'task_logs', row.id, 'upsert', { ...row });
  return row;
}

export function addTask(db, { title, notes = '', kind = 'once', startDate, daysCount = 3, remindTime = null }) {
  const dates = buildTaskDates(kind, startDate, daysCount);
  const row = {
    ...makeBaseRow(),
    title: title.trim(),
    notes: notes.trim(),
    kind,
    ...dates,
    remind_time: remindTime || null,
    sort_key: db.tasks.length + 1,
  };
  db.tasks.push(row);
  appendOutbox(db, 'tasks', row.id, 'insert', { ...row });
  return row;
}

export function stopDailyTask(db, taskId, endDateStr) {
  const task = db.tasks.find((t) => t.id === taskId);
  if (!task) return;
  task.end_date = endDateStr;
  task.updated_at = nowIso();
  task.version += 1;
  appendOutbox(db, 'tasks', task.id, 'update', { ...task });
}

export function softDeleteTask(db, taskId) {
  const task = db.tasks.find((t) => t.id === taskId);
  if (!task) return;
  task.deleted_at = nowIso();
  task.updated_at = nowIso();
  task.version += 1;
  appendOutbox(db, 'tasks', task.id, 'delete', { id: task.id, deleted_at: task.deleted_at });
}

export function addFolder(db, { name, parentId = null, color = 'purple', icon = null }) {
  const siblings = db.folders.filter((f) => !f.deleted_at && (f.parent_id || null) === (parentId || null));
  const maxKey = siblings.reduce((m, f) => Math.max(m, f.sort_key ?? 0), 0);
  const row = {
    ...makeBaseRow(),
    parent_id: parentId || null,
    name: name.trim() || 'Untitled folder',
    color,
    icon,
    favorite: false,
    is_inbox: false,
    sort_key: maxKey + 1000,
  };
  db.folders.push(row);
  appendOutbox(db, 'folders', row.id, 'insert', { ...row });
  return row;
}

export function updateFolderMeta(db, folderId, patch) {
  const folder = db.folders.find((f) => f.id === folderId && !f.deleted_at);
  if (!folder) return null;
  if (patch.name !== undefined && !folder.is_inbox) {
    folder.name = patch.name.trim() || folder.name;
  }
  if (patch.favorite !== undefined) folder.favorite = Boolean(patch.favorite);
  if (patch.icon !== undefined) folder.icon = patch.icon;
  if (patch.color !== undefined) folder.color = patch.color;
  folder.updated_at = nowIso();
  folder.version += 1;
  appendOutbox(db, 'folders', folder.id, 'update', { ...folder });
  return folder;
}

function isFolderDescendant(folders, candidateParentId, folderId) {
  let cursor = candidateParentId;
  const seen = new Set();
  while (cursor) {
    if (cursor === folderId) return true;
    if (seen.has(cursor)) break;
    seen.add(cursor);
    const node = folders.find((f) => f.id === cursor && !f.deleted_at);
    cursor = node?.parent_id || null;
  }
  return false;
}

export function moveFolder(db, folderId, newParentId = null, newSortKey = null) {
  const folder = db.folders.find((f) => f.id === folderId && !f.deleted_at);
  if (!folder || folder.is_inbox) return false;
  const targetParent = newParentId || null;
  if (targetParent && isFolderDescendant(db.folders, targetParent, folderId)) {
    return false;
  }
  folder.parent_id = targetParent;
  if (newSortKey !== null && Number.isFinite(newSortKey)) {
    folder.sort_key = newSortKey;
  }
  folder.updated_at = nowIso();
  folder.version += 1;
  appendOutbox(db, 'folders', folder.id, 'update', { ...folder });
  return true;
}

export function parseCapturedUrl(rawUrl) {
  const trimmed = rawUrl.trim();
  const normalized = /^https?:\/\//i.test(trimmed) ? trimmed : `https://${trimmed}`;
  let domain = 'web.link';
  let pathname = '';
  try {
    const u = new URL(normalized);
    domain = u.hostname.replace(/^www\./, '');
    pathname = u.pathname;
  } catch {
    return {
      url: trimmed,
      domain: trimmed,
      source: 'Web',
      suggestedTitle: trimmed,
      previewStatus: 'unavailable',
    };
  }

  if (domain.includes('youtube.com') || domain === 'youtu.be') {
    return {
      url: normalized,
      domain: 'youtube.com',
      source: 'YouTube',
      suggestedTitle: `YouTube Video (${pathname && pathname !== '/' ? pathname.slice(1, 24) : 'Saved Clip'})`,
      previewStatus: 'ok',
    };
  }
  if (domain.includes('instagram.com')) {
    // Per structure.md: Instagram often blocks link previews, so save the URL even when preview fails.
    return {
      url: normalized,
      domain: 'instagram.com',
      source: 'Instagram',
      suggestedTitle: `Instagram Post (${domain})`,
      previewStatus: 'unavailable',
    };
  }
  return {
    url: normalized,
    domain,
    source: 'Web',
    suggestedTitle: `Saved from ${domain}`,
    previewStatus: 'ok',
  };
}

export function addCapturedItem(
  db,
  {
    folderId,
    type = 'link',
    title,
    url = null,
    source = 'Web',
    domain = null,
    previewStatus = 'ok',
    noteText = '',
    tagNames = [],
    fileMeta = null,
  },
) {
  const inbox = db.folders.find((f) => f.is_inbox && !f.deleted_at) ?? db.folders[0];
  const targetFolderId = folderId || inbox?.id || null;
  const item = {
    ...makeBaseRow(),
    folder_id: targetFolderId,
    type,
    title: title.trim(),
    url,
    source,
    domain,
    preview_status: previewStatus,
    thumbnail_url: null,
    file_path: fileMeta?.file_path ?? null,
    mime_type: fileMeta?.mime_type ?? null,
    size_bytes: fileMeta?.size_bytes ?? null,
  };
  db.items.unshift(item);
  appendOutbox(db, 'items', item.id, 'insert', { ...item });

  if (noteText.trim() || type === 'note') {
    const block = {
      ...makeBaseRow(),
      item_id: item.id,
      type: 'text',
      content: { text: noteText.trim() || 'Start typing here...' },
      sort_key: 1,
    };
    db.blocks.push(block);
    appendOutbox(db, 'blocks', block.id, 'insert', { ...block });
  }

  for (const rawTag of tagNames) {
    const clean = rawTag.replace(/^#/, '').trim().toLowerCase();
    if (!clean) continue;
    let tag = db.tags.find((t) => !t.deleted_at && t.name.toLowerCase() === clean);
    if (!tag) {
      tag = { ...makeBaseRow(), name: clean };
      db.tags.push(tag);
      appendOutbox(db, 'tags', tag.id, 'insert', { ...tag });
    }
    const link = { ...makeBaseRow(), item_id: item.id, tag_id: tag.id };
    db.item_tags.push(link);
    appendOutbox(db, 'item_tags', link.id, 'insert', { ...link });
  }

  return item;
}

export function addBlock(db, { itemId, type = 'text', content }) {
  const existing = db.blocks.filter((b) => b.item_id === itemId && !b.deleted_at);
  const maxKey = existing.reduce((m, b) => Math.max(m, b.sort_key || 0), 0);
  const block = {
    ...makeBaseRow(),
    item_id: itemId,
    type,
    content,
    sort_key: maxKey + 1,
  };
  db.blocks.push(block);
  appendOutbox(db, 'blocks', block.id, 'insert', { ...block });
  return block;
}

export function updateBlock(db, blockId, content) {
  const block = db.blocks.find((b) => b.id === blockId);
  if (!block) return;
  block.content = content;
  block.updated_at = nowIso();
  block.version += 1;
  appendOutbox(db, 'blocks', block.id, 'update', { ...block });
}

export function deleteBlock(db, blockId) {
  const block = db.blocks.find((b) => b.id === blockId);
  if (!block) return;
  block.deleted_at = nowIso();
  block.updated_at = nowIso();
  block.version += 1;
  appendOutbox(db, 'blocks', block.id, 'delete', { id: block.id });
}

export function moveItemToFolder(db, itemId, folderId, newSortKey = null) {
  const item = db.items.find((i) => i.id === itemId && !i.deleted_at);
  if (!item) return;
  item.folder_id = folderId;
  if (newSortKey !== null && Number.isFinite(newSortKey)) {
    item.sort_key = newSortKey;
  }
  item.updated_at = nowIso();
  item.version += 1;
  appendOutbox(db, 'items', item.id, 'update', { ...item });
}

export function updateItemMeta(db, itemId, patch) {
  const item = db.items.find((i) => i.id === itemId && !i.deleted_at);
  if (!item) return null;
  if (patch.title !== undefined) item.title = patch.title.trim() || item.title;
  if (patch.favorite !== undefined) item.favorite = Boolean(patch.favorite);
  if (patch.icon !== undefined) item.icon = patch.icon;
  item.updated_at = nowIso();
  item.version += 1;
  appendOutbox(db, 'items', item.id, 'update', { ...item });
  return item;
}

export function duplicateItem(db, itemId) {
  const src = db.items.find((i) => i.id === itemId && !i.deleted_at);
  if (!src) return null;
  const copy = {
    ...makeBaseRow(),
    folder_id: src.folder_id,
    type: src.type,
    title: `${src.title} (Copy)`,
    url: src.url,
    source: src.source,
    domain: src.domain,
    preview_status: src.preview_status,
    thumbnail_url: src.thumbnail_url,
    file_path: src.file_path,
    mime_type: src.mime_type,
    size_bytes: src.size_bytes,
    icon: src.icon ?? null,
    favorite: false,
    sort_key: (src.sort_key ?? 0) + 500,
  };
  db.items.unshift(copy);
  appendOutbox(db, 'items', copy.id, 'insert', { ...copy });

  const srcBlocks = db.blocks.filter((b) => b.item_id === src.id && !b.deleted_at);
  for (const b of srcBlocks) {
    const bCopy = {
      ...makeBaseRow(),
      item_id: copy.id,
      type: b.type,
      content: structuredClone(b.content),
      sort_key: b.sort_key,
    };
    db.blocks.push(bCopy);
    appendOutbox(db, 'blocks', bCopy.id, 'insert', { ...bCopy });
  }
  return copy;
}

export function softDeleteItem(db, itemId) {
  const item = db.items.find((i) => i.id === itemId);
  if (!item) return;
  item.deleted_at = nowIso();
  item.updated_at = nowIso();
  item.version += 1;
  appendOutbox(db, 'items', item.id, 'delete', { id: item.id });
}

/**
 * Simulates pushing the ordered local outbox to Supabase Postgres.
 */
export function runSyncPush(db) {
  if (db.settings.offline) {
    db.sync_state.status = 'offline';
    return db;
  }
  if (db.settings.simulateSyncError) {
    for (const entry of db.outbox) {
      entry.attempts += 1;
    }
    db.sync_state.status = 'error';
    db.sync_state.last_error = 'Network timeout reaching Supabase sync endpoint.';
    return db;
  }
  const pushedCount = db.outbox.length;
  db.sync_state.last_server_seq += pushedCount;
  db.outbox = [];
  db.sync_state.status = 'synced';
  db.sync_state.last_error = null;
  db.sync_state.last_synced_at = nowIso();
  return db;
}

export function searchWorkspace(db, query) {
  const q = query.trim().toLowerCase();
  if (!q) return { tasks: [], folders: [], items: [] };

  const tasks = db.tasks.filter(
    (t) => !t.deleted_at && (t.title.toLowerCase().includes(q) || (t.notes || '').toLowerCase().includes(q)),
  );
  const folders = db.folders.filter((f) => !f.deleted_at && f.name.toLowerCase().includes(q));

  const tagMap = new Map(db.tags.filter((t) => !t.deleted_at).map((t) => [t.id, t.name]));
  const items = db.items.filter((item) => {
    if (item.deleted_at) return false;
    if (item.title.toLowerCase().includes(q)) return true;
    if ((item.url || '').toLowerCase().includes(q)) return true;
    if ((item.domain || '').toLowerCase().includes(q)) return true;
    const itemBlocks = db.blocks.filter((b) => b.item_id === item.id && !b.deleted_at);
    if (
      itemBlocks.some((b) =>
        JSON.stringify(b.content).toLowerCase().includes(q),
      )
    ) {
      return true;
    }
    const itemTags = db.item_tags
      .filter((it) => it.item_id === item.id && !it.deleted_at)
      .map((it) => tagMap.get(it.tag_id) || '');
    return itemTags.some((name) => name.toLowerCase().includes(q));
  });

  return { tasks, folders, items };
}
