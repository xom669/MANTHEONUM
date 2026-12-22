/**
 * Local calendar date & deterministic ID utilities for MANTHEONUM.
 * `log_date` and `remind_time` are always local calendar values (YYYY-MM-DD, HH:MM),
 * while `created_at` / `updated_at` timestamps are UTC ISO strings.
 */

export function toLocalDateStr(date = new Date()) {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

export function parseLocalDate(dateStr) {
  const [y, m, d] = dateStr.split('-').map(Number);
  return new Date(y, m - 1, d, 0, 0, 0, 0);
}

export function addDays(dateStr, delta) {
  const dt = parseLocalDate(dateStr);
  dt.setDate(dt.getDate() + delta);
  return toLocalDateStr(dt);
}

export function getWeekDates(anchorDateStr) {
  const dt = parseLocalDate(anchorDateStr);
  const day = dt.getDay(); // 0 = Sun, 1 = Mon ... 6 = Sat
  const diffToMon = day === 0 ? -6 : 1 - day;
  const mondayStr = addDays(anchorDateStr, diffToMon);
  const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return labels.map((label, idx) => ({
    label,
    shortLabel: label[0],
    dateStr: addDays(mondayStr, idx),
  }));
}

export function formatTimeHHMM(date = new Date()) {
  const hh = String(date.getHours()).padStart(2, '0');
  const mm = String(date.getMinutes()).padStart(2, '0');
  return `${hh}:${mm}`;
}

export function formatDisplayDate(dateStr) {
  const dt = parseLocalDate(dateStr);
  return dt.toLocaleDateString('en-US', {
    weekday: 'short',
    month: 'short',
    day: 'numeric',
  });
}

export function formatSyncTime(isoString) {
  if (!isoString) return 'Never';
  const dt = new Date(isoString);
  if (Number.isNaN(dt.getTime())) return 'Never';
  return dt.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' });
}

export function isTimeDue(remindTime, nowDate = new Date()) {
  if (!remindTime) return false;
  return remindTime <= formatTimeHHMM(nowDate);
}

export function generateUuid() {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return crypto.randomUUID();
  }
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
    const r = (Math.random() * 16) | 0;
    const v = c === 'x' ? r : (r & 0x3) | 0x8;
    return v.toString(16);
  });
}

/**
 * Deterministic log ID per (task_id, log_date) so offline devices never create duplicate logs.
 */
export function makeDeterministicLogId(taskId, logDate) {
  const input = `${taskId}::${logDate}`;
  let h1 = 0x811c9dc5;
  let h2 = 0x9e3779b9;
  for (let i = 0; i < input.length; i++) {
    const ch = input.charCodeAt(i);
    h1 = Math.imul(h1 ^ ch, 0x01000193) >>> 0;
    h2 = Math.imul(h2 ^ (ch + i), 0x85ebca6b) >>> 0;
  }
  const p1 = h1.toString(16).padStart(8, '0');
  const p2 = h2.toString(16).padStart(8, '0');
  return `${p1}-${p2.slice(0, 4)}-5${p2.slice(5, 8)}-a${p1.slice(0, 3)}-${p1}${p2.slice(0, 4)}`;
}
