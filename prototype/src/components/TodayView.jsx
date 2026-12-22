import { useMemo, useState } from 'react';
import {
  AlarmClock,
  ArrowUpRight,
  Bell,
  Check,
  ChevronLeft,
  ChevronRight,
  ExternalLink,
  FolderOpen,
  Inbox,
  Link2,
  Plus,
  SkipForward,
  StopCircle,
  Trash2,
} from 'lucide-react';
import { addDays, formatDisplayDate, toLocalDateStr } from '../core/dates.js';
import {
  computeDayStats,
  computeStreak,
  computeWeeklyMomentum,
  getDueReminders,
  getOccurrencesForDate,
} from '../core/taskEngine.js';

function kindBadgeLabel(task) {
  if (task.kind === 'daily') return 'Daily';
  if (task.kind === 'once') return 'Today';
  return `${task.start_date.slice(5)} → ${task.end_date?.slice(5)}`;
}

export function TodayView({
  db,
  selectedDate,
  onChangeDate,
  isMobile,
  simulatedNow,
  onSimulateReminder,
  onTaskAction,
  onStopDaily,
  onDeleteTask,
  onOpenAddTask,
  onOpenCapture,
  onOpenNewNote,
  onOpenFolders,
  onOpenItem,
  onSaveQuickNote,
  onSyncNow,
}) {
  const todayStr = toLocalDateStr();
  const occurrences = useMemo(
    () => getOccurrencesForDate(db.tasks, db.task_logs, selectedDate),
    [db.tasks, db.task_logs, selectedDate],
  );
  const stats = useMemo(
    () => computeDayStats(db.tasks, db.task_logs, selectedDate),
    [db.tasks, db.task_logs, selectedDate],
  );
  const streak = useMemo(
    () => computeStreak(db.tasks, db.task_logs, todayStr),
    [db.tasks, db.task_logs, todayStr],
  );
  const weekly = useMemo(
    () => computeWeeklyMomentum(db.tasks, db.task_logs, selectedDate),
    [db.tasks, db.task_logs, selectedDate],
  );
  const dueReminders = useMemo(
    () => getDueReminders(db.tasks, db.task_logs, todayStr, simulatedNow),
    [db.tasks, db.task_logs, todayStr, simulatedNow],
  );

  const inboxFolder = db.folders.find((f) => f.is_inbox && !f.deleted_at);
  const inboxCount = db.items.filter(
    (i) => !i.deleted_at && i.folder_id === inboxFolder?.id,
  ).length;

  const recentCaptures = db.items
    .filter((i) => !i.deleted_at && i.type !== 'note')
    .slice(0, 3);

  const firstNote = db.items.find((i) => !i.deleted_at && i.type === 'note');
  const firstNoteBlock = firstNote
    ? db.blocks.find((b) => b.item_id === firstNote.id && !b.deleted_at)
    : null;
  const [quickDraft, setQuickDraft] = useState(
    firstNoteBlock?.content?.text || '',
  );

  const folderNameById = new Map(
    db.folders.filter((f) => !f.deleted_at).map((f) => [f.id, f.name]),
  );

  const activeReminder = dueReminders[0] ?? null;

  const reminderCard = (
    <section className="bento-card card-dark" style={{ justifyContent: 'space-between' }}>
      <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between', gap: 12 }}>
        <div style={{ display: 'flex', alignItems: 'center', gap: 12 }}>
          <span
            style={{
              width: 44,
              height: 44,
              borderRadius: 14,
              background: 'var(--yellow)',
              color: 'var(--on-yellow)',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              flexShrink: 0,
            }}
          >
            <AlarmClock size={22} />
          </span>
          <div>
            <h2 className="title-md">DID YOU DO THIS?</h2>
            {activeReminder ? (
              <p className="mono-sm" style={{ color: 'var(--muted)', margin: '2px 0 0' }}>
                {activeReminder.task.remind_time} • {activeReminder.task.title}
              </p>
            ) : (
              <p style={{ color: 'var(--muted)', margin: '2px 0 0', fontSize: 13 }}>
                No overdue reminders right now.
              </p>
            )}
          </div>
        </div>
        {dueReminders.length > 0 && (
          <span className="pill pill-raised mono-sm" style={{ color: 'var(--yellow)' }}>
            {dueReminders.length} due
          </span>
        )}
      </div>

      {activeReminder ? (
        <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexWrap: 'wrap' }}>
          <button
            type="button"
            onClick={() => onTaskAction(activeReminder.task.id, todayStr, 'done')}
            className="pill pill-coral"
            style={{ flex: 1, justifyContent: 'center', minHeight: 40 }}
          >
            <Check size={14} /> Done
          </button>
          <button
            type="button"
            onClick={() => onTaskAction(activeReminder.task.id, todayStr, 'snooze')}
            className="pill pill-raised"
            style={{ flex: 1, justifyContent: 'center', minHeight: 40 }}
          >
            Snooze +15m
          </button>
          <button
            type="button"
            onClick={() => onTaskAction(activeReminder.task.id, todayStr, 'skipped')}
            className="pill pill-raised"
            style={{ flex: 1, justifyContent: 'center', minHeight: 40, color: 'var(--muted)' }}
          >
            Skip
          </button>
        </div>
      ) : (
        <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
          <span style={{ fontSize: 12, color: 'var(--muted)' }}>
            Reminders fire even when app is closed (OS notification on native builds).
          </span>
          <button
            type="button"
            onClick={onSimulateReminder}
            className="pill pill-yellow"
            style={{ flexShrink: 0 }}
          >
            <Bell size={13} /> Test Reminder
          </button>
        </div>
      )}
    </section>
  );

  const routineCard = (
    <section className="bento-card card-coral" style={{ justifyContent: 'space-between' }}>
      <div style={{ display: 'flex', alignItems: 'flex-start', justifyContent: 'space-between', gap: 10, flexWrap: 'wrap' }}>
        <div>
          <h1 className="title-lg">TODAY&apos;S ROUTINE</h1>
          <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginTop: 6 }}>
            <button
              type="button"
              aria-label="Previous day"
              onClick={() => onChangeDate(addDays(selectedDate, -1))}
              className="icon-circle"
              style={{ width: 28, height: 28, background: 'var(--coral-container)', color: 'var(--on-coral)' }}
            >
              <ChevronLeft size={15} />
            </button>
            <span className="mono-sm" style={{ fontWeight: 600 }}>
              {selectedDate === todayStr ? `Today • ${formatDisplayDate(selectedDate)}` : formatDisplayDate(selectedDate)}
            </span>
            <button
              type="button"
              aria-label="Next day"
              onClick={() => onChangeDate(addDays(selectedDate, 1))}
              className="icon-circle"
              style={{ width: 28, height: 28, background: 'var(--coral-container)', color: 'var(--on-coral)' }}
            >
              <ChevronRight size={15} />
            </button>
            {selectedDate !== todayStr && (
              <button
                type="button"
                onClick={() => onChangeDate(todayStr)}
                className="pill pill-dark mono-sm"
                style={{ padding: '3px 10px' }}
              >
                Today
              </button>
            )}
          </div>
        </div>

        <div style={{ display: 'flex', alignItems: 'center', gap: 8, flexWrap: 'wrap' }}>
          <span className="pill pill-dark mono-sm">{streak}d streak</span>
          <span className="pill pill-light mono-sm">{stats.percent}%</span>
          <button
            type="button"
            onClick={onOpenAddTask}
            className="pill pill-dark"
            style={{ minHeight: 36 }}
          >
            <Plus size={14} /> Add Task
          </button>
        </div>
      </div>

      <div
        style={{
          display: 'grid',
          gridTemplateColumns: isMobile ? 'minmax(0, 1fr)' : 'minmax(0, 1.35fr) minmax(0, 1fr)',
          gap: 14,
          alignItems: 'stretch',
          minWidth: 0,
        }}
      >
        <div style={{ display: 'flex', flexDirection: 'column', gap: 8, minWidth: 0 }}>
          {occurrences.length === 0 ? (
            <div
              className="nested-box"
              style={{
                background: 'var(--coral-container)',
                display: 'flex',
                flexDirection: 'column',
                gap: 8,
                alignItems: 'flex-start',
              }}
            >
              <strong>No tasks scheduled for {formatDisplayDate(selectedDate)}.</strong>
              <span style={{ fontSize: 13 }}>
                Add a Today-only, Daily, or N-day repeating task to get started.
              </span>
              <button type="button" onClick={onOpenAddTask} className="pill pill-dark">
                <Plus size={13} /> Create first task
              </button>
            </div>
          ) : (
            occurrences.map(({ task, status }) => {
              const isDone = status === 'done';
              const isSkipped = status === 'skipped';
              const isPending = status === 'pending';
              return (
                <div
                  key={task.id}
                  className={`task-row ${isPending ? 'pending-highlight' : ''} ${isSkipped ? 'skipped-row' : ''}`}
                >
                  <div style={{ display: 'flex', alignItems: 'center', gap: 10, minWidth: 0, flex: '1 1 0%', overflow: 'hidden' }}>
                    <button
                      type="button"
                      aria-label={`Toggle ${task.title}`}
                      onClick={() =>
                        onTaskAction(task.id, selectedDate, isDone ? 'pending' : 'done')
                      }
                      className="check-circle"
                      style={{
                        background: isDone ? 'var(--pill-dark)' : 'transparent',
                        color: isDone ? 'var(--on-pill-dark)' : 'inherit',
                        border: isDone
                          ? 'none'
                          : isPending
                          ? '2px solid var(--sky)'
                          : '2px solid var(--pill-dark)',
                      }}
                    >
                      {isDone && <Check size={14} />}
                    </button>

                    <div style={{ minWidth: 0, flex: 1 }}>
                      <div
                        style={{
                          fontWeight: 600,
                          textDecoration: isDone || isSkipped ? 'line-through' : 'none',
                          opacity: isDone || isSkipped ? 0.72 : 1,
                          overflow: 'hidden',
                          textOverflow: 'ellipsis',
                          whiteSpace: 'nowrap',
                        }}
                      >
                        {task.title}
                      </div>
                      <div style={{ display: 'flex', alignItems: 'center', gap: 6, marginTop: 2, flexWrap: 'wrap' }}>
                        <span
                          className="mono-sm"
                          style={{
                            fontSize: 11,
                            padding: '1px 7px',
                            borderRadius: 9999,
                            background: isPending ? 'var(--raised)' : 'rgba(18,18,18,0.14)',
                            color: isPending ? 'var(--muted)' : 'var(--on-coral)',
                          }}
                        >
                          {kindBadgeLabel(task)}
                        </span>
                        {isSkipped && (
                          <span className="mono-sm" style={{ fontSize: 11 }}>
                            Skipped
                          </span>
                        )}
                      </div>
                    </div>
                  </div>

                  <div style={{ display: 'flex', alignItems: 'center', gap: 4, flexShrink: 0 }}>
                    {task.remind_time && (
                      <span
                        className="mono-sm"
                        style={{ color: isPending ? 'var(--sky)' : 'var(--on-coral)', marginRight: 4 }}
                      >
                        {task.remind_time}
                      </span>
                    )}
                    {isPending && (
                      <button
                        type="button"
                        title="Skip for today"
                        aria-label={`Skip ${task.title}`}
                        onClick={() => onTaskAction(task.id, selectedDate, 'skipped')}
                        className="icon-circle"
                        style={{ width: 28, height: 28, background: 'var(--raised)', color: 'var(--muted)' }}
                      >
                        <SkipForward size={13} />
                      </button>
                    )}
                    {task.kind === 'daily' && !task.end_date && (
                      <button
                        type="button"
                        title="Stop daily task (keeps past history)"
                        aria-label={`Stop daily task ${task.title}`}
                        onClick={() => onStopDaily(task.id, addDays(selectedDate, -1))}
                        className="icon-circle"
                        style={{
                          width: 28,
                          height: 28,
                          background: isPending ? 'var(--raised)' : 'rgba(18,18,18,0.14)',
                          color: isPending ? 'var(--muted)' : 'var(--on-coral)',
                        }}
                      >
                        <StopCircle size={13} />
                      </button>
                    )}
                    <button
                      type="button"
                      title="Delete task"
                      aria-label={`Delete ${task.title}`}
                      onClick={() => onDeleteTask(task.id)}
                      className="icon-circle"
                      style={{
                        width: 28,
                        height: 28,
                        background: isPending ? 'var(--raised)' : 'rgba(18,18,18,0.14)',
                        color: isPending ? 'var(--muted)' : 'var(--on-coral)',
                      }}
                    >
                      <Trash2 size={13} />
                    </button>
                  </div>
                </div>
              );
            })
          )}
        </div>

        {/* Completion + 7-day Soft Sage Bar Chart */}
        <div
          className="nested-box"
          style={{
            background: 'var(--coral-container)',
            display: 'flex',
            flexDirection: 'column',
            justifyContent: 'space-between',
            gap: 12,
            minWidth: 0,
          }}
        >
          <div style={{ display: 'flex', alignItems: 'baseline', justifyContent: 'space-between' }}>
            <div>
              <div className="mono-sm" style={{ fontWeight: 600 }}>COMPLETION</div>
              <div className="mono-lg">{stats.percent}%</div>
            </div>
            <span className="pill pill-dark mono-sm">
              {stats.done}/{stats.total} done
            </span>
          </div>

          <div
            style={{
              display: 'flex',
              alignItems: 'flex-end',
              justifyContent: 'space-between',
              gap: 6,
              height: 92,
              paddingTop: 8,
            }}
          >
            {weekly.map((day) => {
              const barHeight = Math.max(10, Math.round((day.percent / 100) * 68));
              return (
                <div
                  key={day.dateStr}
                  title={`${day.label}: ${day.done}/${day.total} (${day.percent}%)`}
                  style={{
                    flex: 1,
                    display: 'flex',
                    flexDirection: 'column',
                    alignItems: 'center',
                    gap: 4,
                  }}
                >
                  <div
                    style={{
                      width: '100%',
                      height: barHeight,
                      borderRadius: 6,
                      background: day.isToday ? 'var(--pill-dark)' : 'var(--sage)',
                      opacity: day.total === 0 ? 0.35 : 1,
                    }}
                  />
                  <span className="mono-sm" style={{ fontWeight: day.isToday ? 600 : 500 }}>
                    {day.shortLabel}
                  </span>
                </div>
              );
            })}
          </div>
        </div>
      </div>
    </section>
  );

  const momentumCard = (
    <section className="bento-card card-purple" style={{ justifyContent: 'space-between' }}>
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
        <h2 className="title-lg">WEEKLY MOMENTUM</h2>
        <span className="pill pill-light">this week</span>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(7, minmax(0, 1fr))', gap: 6, textAlign: 'center' }}>
        {weekly.map((day) => (
          <div key={day.dateStr} style={{ display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 4 }}>
            <span style={{ fontSize: 12, fontWeight: day.isToday ? 600 : 500 }}>{day.label}</span>
            <span
              className="mono-sm"
              style={{
                width: 36,
                height: 36,
                borderRadius: 9999,
                display: 'flex',
                alignItems: 'center',
                justifyContent: 'center',
                background: day.isToday ? 'var(--pill-dark)' : 'var(--pill-light)',
                color: day.isToday ? 'var(--on-pill-dark)' : 'var(--on-pill-light)',
                opacity: day.isFuture ? 0.55 : 1,
              }}
            >
              {day.total === 0 ? '—' : `${day.percent}`}
            </span>
          </div>
        ))}
      </div>

      <div style={{ display: 'flex', flexWrap: 'wrap', gap: 8 }}>
        <span className="pill pill-light">
          <span style={{ width: 8, height: 8, borderRadius: 9999, background: 'var(--coral)' }} />
          Daily &amp; N-day tasks
        </span>
        <span className="pill pill-light">
          <span style={{ width: 8, height: 8, borderRadius: 9999, background: 'var(--sky)' }} />
          Streak: {streak}d
        </span>
      </div>
    </section>
  );

  const capturesCard = (
    <section className="bento-card card-sky" style={{ justifyContent: 'space-between' }}>
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
        <div>
          <h2 className="title-lg">SAVED CAPTURES</h2>
          <p className="mono-sm" style={{ margin: '2px 0 0' }}>
            Ctrl+Shift+S • Share Sheet
          </p>
        </div>
        <div style={{ display: 'flex', gap: 6 }}>
          <button
            type="button"
            aria-label="Quick capture link"
            onClick={onOpenCapture}
            className="icon-circle"
            style={{ background: 'var(--pill-light)', color: 'var(--on-pill-light)' }}
          >
            <Plus size={16} />
          </button>
          <button
            type="button"
            aria-label="Open all folders"
            onClick={() => onOpenFolders()}
            className="icon-circle"
            style={{ background: 'var(--pill-dark)', color: 'var(--on-pill-dark)' }}
          >
            <ArrowUpRight size={16} />
          </button>
        </div>
      </div>

      <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
        {recentCaptures.length === 0 ? (
          <div className="nested-box" style={{ background: 'var(--card)', color: 'var(--text)' }}>
            <div style={{ fontWeight: 600 }}>No saved links or files yet</div>
            <div style={{ fontSize: 12, color: 'var(--muted)', marginTop: 2 }}>
              Press Ctrl+Shift+S or tap + to save a YouTube, Instagram, or web link.
            </div>
          </div>
        ) : (
          recentCaptures.map((item) => (
            <button
              key={item.id}
              type="button"
              onClick={() => onOpenItem(item)}
              className="nested-box"
              style={{
                background: 'var(--card)',
                color: 'var(--text)',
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
                    width: 34,
                    height: 34,
                    borderRadius: 10,
                    background: 'var(--raised)',
                    color: item.preview_status === 'unavailable' ? 'var(--yellow)' : 'var(--sky)',
                    display: 'flex',
                    alignItems: 'center',
                    justifyContent: 'center',
                    flexShrink: 0,
                  }}
                >
                  <Link2 size={16} />
                </span>
                <div style={{ minWidth: 0 }}>
                  <div style={{ fontWeight: 600, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap' }}>
                    {item.title}
                  </div>
                  <div className="mono-sm" style={{ color: 'var(--muted)', fontSize: 11 }}>
                    {item.source || item.type} • /{folderNameById.get(item.folder_id) || 'Inbox'}
                    {item.preview_status === 'unavailable' ? ' • Preview blocked' : ''}
                  </div>
                </div>
              </div>
              <ExternalLink size={14} style={{ color: 'var(--muted)', flexShrink: 0 }} />
            </button>
          ))
        )}
      </div>
    </section>
  );

  const quickNoteCard = (
    <section className="bento-card card-sage" style={{ justifyContent: 'space-between' }}>
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between', gap: 8 }}>
        <div>
          <h2 className="title-lg">QUICK NOTE</h2>
          <span className="mono-sm">Local-first • Auto-saved</span>
        </div>
        <div style={{ display: 'flex', gap: 6, alignItems: 'center' }}>
          <button
            type="button"
            onClick={onOpenNewNote}
            className="pill pill-dark"
            style={{ minHeight: 34 }}
          >
            <Plus size={14} /> New Note
          </button>
          <button
            type="button"
            aria-label="Open note in Folders"
            onClick={() => (firstNote ? onOpenItem(firstNote) : onOpenFolders())}
            className="icon-circle"
            style={{ background: 'var(--pill-dark)', color: 'var(--on-pill-dark)' }}
          >
            <ArrowUpRight size={16} />
          </button>
        </div>
      </div>

      <div className="nested-box" style={{ background: 'var(--card)', color: 'var(--text)', display: 'flex', flexDirection: 'column', gap: 8 }}>
        <span className="mono-sm" style={{ color: 'var(--sage)' }}>
          /{folderNameById.get(firstNote?.folder_id) || 'Inbox'} / {firstNote?.title || 'Scratchpad'}
        </span>
        <textarea
          rows={3}
          aria-label="Quick note scratchpad"
          value={quickDraft}
          onChange={(e) => setQuickDraft(e.target.value)}
          placeholder="Jot down a thought, checklist idea, or link note..."
          style={{
            width: '100%',
            background: 'transparent',
            border: '1px solid var(--outline-variant)',
            borderRadius: 10,
            padding: 8,
            resize: 'vertical',
            fontSize: 13,
          }}
        />
        <div style={{ display: 'flex', justifyContent: 'flex-end' }}>
          <button
            type="button"
            onClick={() => onSaveQuickNote(firstNote, firstNoteBlock, quickDraft)}
            className="pill pill-sage"
          >
            Save Note
          </button>
        </div>
      </div>
    </section>
  );

  const inboxOutboxCard = (
    <section className="bento-card card-dark" style={{ justifyContent: 'space-between' }}>
      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
        <h2 className="title-lg">INBOX &amp; SYNC</h2>
        <button
          type="button"
          aria-label="Open Inbox folder"
          onClick={() => onOpenFolders(inboxFolder?.id)}
          className="icon-circle"
          style={{ background: 'var(--pill-light)', color: 'var(--on-pill-light)' }}
        >
          <ArrowUpRight size={16} />
        </button>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: '1fr 1fr', gap: 10 }}>
        <button
          type="button"
          onClick={() => onOpenFolders(inboxFolder?.id)}
          className="nested-box"
          style={{ background: 'var(--raised)', textAlign: 'left', display: 'flex', flexDirection: 'column', gap: 4 }}
        >
          <span style={{ display: 'flex', alignItems: 'center', gap: 6, color: 'var(--purple)', fontWeight: 600 }}>
            <Inbox size={15} /> Inbox
          </span>
          <span className="mono-lg">{inboxCount}</span>
          <span className="mono-sm" style={{ color: 'var(--muted)' }}>unsorted items</span>
        </button>

        <button
          type="button"
          onClick={onSyncNow}
          className="nested-box"
          style={{ background: 'var(--raised)', textAlign: 'left', display: 'flex', flexDirection: 'column', gap: 4 }}
        >
          <span style={{ display: 'flex', alignItems: 'center', gap: 6, color: 'var(--sage)', fontWeight: 600 }}>
            <FolderOpen size={15} /> Outbox
          </span>
          <span className="mono-lg">{db.outbox.length}</span>
          <span className="mono-sm" style={{ color: 'var(--muted)' }}>
            seq #{db.sync_state.last_server_seq}
          </span>
        </button>
      </div>

      <div style={{ display: 'flex', gap: 8, flexWrap: 'wrap' }}>
        <button type="button" onClick={onOpenCapture} className="pill pill-purple">
          <Plus size={13} /> Save Link / Note
        </button>
        <button type="button" onClick={onOpenAddTask} className="pill pill-coral">
          <Plus size={13} /> New Task
        </button>
      </div>
    </section>
  );

  if (isMobile) {
    return (
      <div style={{ display: 'flex', flexDirection: 'column', gap: 14, minWidth: 0 }}>
        {reminderCard}
        {routineCard}
        {momentumCard}
        {capturesCard}
        {quickNoteCard}
      </div>
    );
  }

  return (
    <div className="bento-grid">
      <div className="col-7" style={{ display: 'flex', flexDirection: 'column' }}>
        {routineCard}
      </div>
      <div className="col-5" style={{ display: 'flex', flexDirection: 'column', gap: 20 }}>
        {reminderCard}
        {momentumCard}
      </div>
      <div className="col-4" style={{ display: 'flex', flexDirection: 'column' }}>
        {capturesCard}
      </div>
      <div className="col-4" style={{ display: 'flex', flexDirection: 'column' }}>
        {quickNoteCard}
      </div>
      <div className="col-4" style={{ display: 'flex', flexDirection: 'column' }}>
        {inboxOutboxCard}
      </div>
    </div>
  );
}
