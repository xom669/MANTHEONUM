import test from 'node:test';
import assert from 'node:assert/strict';
import { makeDeterministicLogId } from '../src/core/dates.js';
import {
  buildTaskDates,
  computeStreak,
  computeWeeklyMomentum,
  getDueReminders,
  getOccurrencesForDate,
  taskAppearsOnDate,
} from '../src/core/taskEngine.js';
import {
  addBlock,
  addCapturedItem,
  addFolder,
  addTask,
  createEmptyWorkspace,
  duplicateItem,
  moveFolder,
  parseCapturedUrl,
  runSyncPush,
  stopDailyTask,
  updateFolderMeta,
  upsertTaskLog,
} from '../src/core/store.js';

test('buildTaskDates implements once, range (N days), and daily rules', () => {
  assert.deepEqual(buildTaskDates('once', '2026-12-22'), {
    start_date: '2026-12-22',
    end_date: '2026-12-22',
  });
  assert.deepEqual(buildTaskDates('range', '2026-12-22', 7), {
    start_date: '2026-12-22',
    end_date: '2026-12-28',
  });
  assert.deepEqual(buildTaskDates('daily', '2026-12-22'), {
    start_date: '2026-12-22',
    end_date: null,
  });
});

test('taskAppearsOnDate checks inclusive bounds and soft deletes', () => {
  const rangeTask = {
    id: 't1',
    start_date: '2026-12-22',
    end_date: '2026-12-24',
    deleted_at: null,
  };
  assert.equal(taskAppearsOnDate(rangeTask, '2026-12-21'), false);
  assert.equal(taskAppearsOnDate(rangeTask, '2026-12-22'), true);
  assert.equal(taskAppearsOnDate(rangeTask, '2026-12-24'), true);
  assert.equal(taskAppearsOnDate(rangeTask, '2026-12-25'), false);

  const deletedTask = { ...rangeTask, deleted_at: '2026-12-22T10:00:00Z' };
  assert.equal(taskAppearsOnDate(deletedTask, '2026-12-22'), false);
});

test('stopDailyTask preserves history before end_date and hides future occurrences', () => {
  const db = createEmptyWorkspace('Dipanjan');
  const task = addTask(db, {
    title: 'Meditate',
    kind: 'daily',
    startDate: '2026-12-18',
  });
  upsertTaskLog(db, { taskId: task.id, logDate: '2026-12-20', status: 'done' });
  stopDailyTask(db, task.id, '2026-12-21');

  assert.equal(getOccurrencesForDate(db.tasks, db.task_logs, '2026-12-20')[0].status, 'done');
  assert.equal(getOccurrencesForDate(db.tasks, db.task_logs, '2026-12-21').length, 1);
  assert.equal(getOccurrencesForDate(db.tasks, db.task_logs, '2026-12-22').length, 0);
});

test('streak counts consecutive done/skipped days with >=1 done and ignores taskless days', () => {
  const db = createEmptyWorkspace('Dipanjan');
  const daily = addTask(db, {
    title: 'Journal',
    kind: 'daily',
    startDate: '2026-12-18',
  });
  // Dec 18: done, Dec 19: done, Dec 20: skipped (only 1 task, 0 done -> breaks streak!), Dec 21: done, Dec 22: pending
  upsertTaskLog(db, { taskId: daily.id, logDate: '2026-12-18', status: 'done' });
  upsertTaskLog(db, { taskId: daily.id, logDate: '2026-12-19', status: 'done' });
  upsertTaskLog(db, { taskId: daily.id, logDate: '2026-12-20', status: 'skipped' });
  upsertTaskLog(db, { taskId: daily.id, logDate: '2026-12-21', status: 'done' });

  // Today (Dec 22) is pending -> evaluates from Dec 21 -> Dec 21 counts (1), Dec 20 had 0 done -> breaks
  assert.equal(computeStreak(db.tasks, db.task_logs, '2026-12-22'), 1);

  // Add a second task on Dec 20 and mark it done -> Dec 20 now has 1 done + 1 skipped -> streak becomes 4 (Dec 18..21)
  const extra = addTask(db, { title: 'Walk', kind: 'once', startDate: '2026-12-20' });
  upsertTaskLog(db, { taskId: extra.id, logDate: '2026-12-20', status: 'done' });
  assert.equal(computeStreak(db.tasks, db.task_logs, '2026-12-22'), 4);

  // Mark Dec 22 done -> streak becomes 5
  upsertTaskLog(db, { taskId: daily.id, logDate: '2026-12-22', status: 'done' });
  assert.equal(computeStreak(db.tasks, db.task_logs, '2026-12-22'), 5);
});

test('deterministic log IDs prevent duplicate logs across offline devices', () => {
  const idA = makeDeterministicLogId('task-abc', '2026-12-22');
  const idB = makeDeterministicLogId('task-abc', '2026-12-22');
  const idOther = makeDeterministicLogId('task-abc', '2026-12-23');
  assert.equal(idA, idB);
  assert.notEqual(idA, idOther);
});

test('reminders respect remind_time, status, and snoozed_until', () => {
  const db = createEmptyWorkspace('Dipanjan');
  const t = addTask(db, {
    title: 'Call Mentor',
    kind: 'once',
    startDate: '2026-12-22',
    remindTime: '14:00',
  });
  const now15 = new Date(2026, 11, 22, 15, 0, 0);
  assert.equal(getDueReminders(db.tasks, db.task_logs, '2026-12-22', now15).length, 1);

  // Snooze until 15:15
  upsertTaskLog(db, {
    taskId: t.id,
    logDate: '2026-12-22',
    status: 'pending',
    snoozedUntil: new Date(2026, 11, 22, 15, 15, 0).toISOString(),
  });
  assert.equal(getDueReminders(db.tasks, db.task_logs, '2026-12-22', now15).length, 0);

  const now1520 = new Date(2026, 11, 22, 15, 20, 0);
  assert.equal(getDueReminders(db.tasks, db.task_logs, '2026-12-22', now1520).length, 1);
});

test('weekly momentum returns 7 days Mon-Sun with accurate stats', () => {
  const db = createEmptyWorkspace('Dipanjan');
  const t = addTask(db, { title: 'Stretch', kind: 'daily', startDate: '2026-12-21' });
  upsertTaskLog(db, { taskId: t.id, logDate: '2026-12-21', status: 'done' });
  const week = computeWeeklyMomentum(db.tasks, db.task_logs, '2026-12-22');
  assert.equal(week.length, 7);
  assert.equal(week[0].label, 'Mon');
  assert.equal(week[0].percent, 100);
  assert.equal(week[1].isToday, true);
  assert.equal(week[1].percent, 0);
});

test('capture parses YouTube and Instagram (unavailable preview) and queues outbox until sync', () => {
  const db = createEmptyWorkspace('Dipanjan');
  db.settings.offline = true;

  const yt = parseCapturedUrl('https://www.youtube.com/watch?v=abc123');
  assert.equal(yt.source, 'YouTube');
  assert.equal(yt.previewStatus, 'ok');

  const ig = parseCapturedUrl('https://www.instagram.com/reel/XYZ/');
  assert.equal(ig.source, 'Instagram');
  assert.equal(ig.previewStatus, 'unavailable');

  addCapturedItem(db, {
    type: 'link',
    title: ig.suggestedTitle,
    url: ig.url,
    source: ig.source,
    domain: ig.domain,
    previewStatus: ig.previewStatus,
    tagNames: ['#inspiration'],
  });

  assert.ok(db.outbox.length >= 2);
  runSyncPush(db);
  assert.equal(db.sync_state.status, 'offline');
  assert.ok(db.outbox.length >= 2);

  db.settings.offline = false;
  runSyncPush(db);
  assert.equal(db.sync_state.status, 'synced');
  assert.equal(db.outbox.length, 0);
  assert.ok(db.sync_state.last_server_seq >= 2);
});

test('moveFolder prevents cycles and updates parent/sortKey; duplicateItem clones blocks', () => {
  const db = createEmptyWorkspace('Dipanjan');
  const parent = addFolder(db, { name: 'Parent' });
  const child = addFolder(db, { name: 'Child', parentId: parent.id });
  const grandchild = addFolder(db, { name: 'Grandchild', parentId: child.id });

  // Moving parent into grandchild would create a cycle -> must be rejected
  assert.equal(moveFolder(db, parent.id, grandchild.id, 100), false);
  assert.equal(parent.parent_id, null);

  // Moving grandchild directly under parent -> succeeds
  assert.equal(moveFolder(db, grandchild.id, parent.id, 500), true);
  assert.equal(grandchild.parent_id, parent.id);

  // Update folder metadata (rename + favorite + icon)
  updateFolderMeta(db, parent.id, { name: 'Meetings', favorite: true, icon: '📁' });
  assert.equal(parent.name, 'Meetings');
  assert.equal(parent.favorite, true);
  assert.equal(parent.icon, '📁');

  // Duplicate item clones its blocks
  const note = addCapturedItem(db, {
    folderId: parent.id,
    type: 'note',
    title: 'Calculus Notes',
    noteText: 'Derivative rules',
  });
  addBlock(db, { itemId: note.id, type: 'checklist', content: { text: 'Practice', checked: false } });
  const copy = duplicateItem(db, note.id);
  assert.ok(copy);
  assert.equal(copy.title, 'Calculus Notes (Copy)');
  const copyBlocks = db.blocks.filter((b) => b.item_id === copy.id && !b.deleted_at);
  assert.equal(copyBlocks.length, 2);
});
