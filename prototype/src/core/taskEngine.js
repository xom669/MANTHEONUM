import { addDays, getWeekDates, isTimeDue, makeDeterministicLogId } from './dates.js';

/**
 * Builds a task record payload enforcing MANTHEONUM schedule rules:
 * - once:  end_date = start_date
 * - range: end_date = start_date + (N - 1)
 * - daily: end_date = null
 */
export function buildTaskDates(kind, startDate, daysCount = 3) {
  if (kind === 'once') {
    return { start_date: startDate, end_date: startDate };
  }
  if (kind === 'range') {
    const n = Math.max(1, Number(daysCount) || 1);
    return { start_date: startDate, end_date: addDays(startDate, n - 1) };
  }
  if (kind === 'daily') {
    return { start_date: startDate, end_date: null };
  }
  throw new Error(`Unsupported task kind: ${kind}`);
}

/**
 * Occurrence rule: a task appears on date D iff
 * start_date <= D and (end_date is null or D <= end_date), and not soft-deleted.
 */
export function taskAppearsOnDate(task, dateStr) {
  if (!task || task.deleted_at) return false;
  if (task.start_date > dateStr) return false;
  if (task.end_date !== null && task.end_date !== undefined && dateStr > task.end_date) {
    return false;
  }
  return true;
}

export function getOccurrencesForDate(tasks, logs, dateStr) {
  const logByTaskId = new Map();
  for (const log of logs) {
    if (!log.deleted_at && log.log_date === dateStr) {
      logByTaskId.set(log.task_id, log);
    }
  }

  return tasks
    .filter((t) => taskAppearsOnDate(t, dateStr))
    .map((task) => {
      const log = logByTaskId.get(task.id) ?? null;
      return {
        task,
        log,
        logId: log?.id ?? makeDeterministicLogId(task.id, dateStr),
        status: log?.status ?? 'pending',
        snoozed_until: log?.snoozed_until ?? null,
        completed_at: log?.completed_at ?? null,
      };
    })
    .sort((a, b) => {
      const ak = a.task.sort_key ?? 0;
      const bk = b.task.sort_key ?? 0;
      if (ak !== bk) return ak - bk;
      const at = a.task.remind_time ?? '99:99';
      const bt = b.task.remind_time ?? '99:99';
      if (at !== bt) return at.localeCompare(bt);
      return (a.task.created_at ?? '').localeCompare(b.task.created_at ?? '');
    });
}

export function computeDayStats(tasks, logs, dateStr) {
  const occs = getOccurrencesForDate(tasks, logs, dateStr);
  const total = occs.length;
  let done = 0;
  let skipped = 0;
  let pending = 0;
  for (const o of occs) {
    if (o.status === 'done') done++;
    else if (o.status === 'skipped') skipped++;
    else pending++;
  }
  const percent = total === 0 ? 0 : Math.round((done / total) * 100);
  return { total, done, skipped, pending, percent };
}

/**
 * Streak rule (definition.md):
 * Consecutive days with every task done or skipped, and at least one done.
 * Days with no tasks don't break it.
 * If today still has pending tasks (day not finished yet), we evaluate starting from yesterday
 * so an ongoing streak stays visible during the day.
 */
export function computeStreak(tasks, logs, todayStr, lookbackDays = 120) {
  const todayStats = computeDayStats(tasks, logs, todayStr);
  const todayComplete =
    todayStats.total > 0 && todayStats.pending === 0 && todayStats.done >= 1;

  let streak = 0;
  let cursor = todayComplete ? todayStr : addDays(todayStr, -1);

  for (let i = 0; i < lookbackDays; i++) {
    const stats = computeDayStats(tasks, logs, cursor);
    if (stats.total === 0) {
      cursor = addDays(cursor, -1);
      continue;
    }
    if (stats.pending === 0 && stats.done >= 1) {
      streak++;
      cursor = addDays(cursor, -1);
    } else {
      break;
    }
  }
  return streak;
}

export function computeWeeklyMomentum(tasks, logs, todayStr) {
  return getWeekDates(todayStr).map((d) => {
    const stats = computeDayStats(tasks, logs, d.dateStr);
    return {
      ...d,
      ...stats,
      isToday: d.dateStr === todayStr,
      isFuture: d.dateStr > todayStr,
    };
  });
}

export function getDueReminders(tasks, logs, todayStr, nowDate = new Date()) {
  const occs = getOccurrencesForDate(tasks, logs, todayStr);
  return occs.filter((occ) => {
    if (occ.status !== 'pending') return false;
    if (!occ.task.remind_time) return false;
    if (!isTimeDue(occ.task.remind_time, nowDate)) return false;
    if (occ.snoozed_until) {
      const snoozeTime = new Date(occ.snoozed_until);
      if (!Number.isNaN(snoozeTime.getTime()) && snoozeTime > nowDate) {
        return false;
      }
    }
    return true;
  });
}
