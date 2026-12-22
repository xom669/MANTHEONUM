import { useState } from 'react';
import { Calendar, Clock, Plus, Repeat, X } from 'lucide-react';
import { toLocalDateStr } from '../core/dates.js';

export function AddTaskModal({ isOpen, isMobile, defaultDate, onClose, onSave }) {
  const [title, setTitle] = useState('');
  const [notes, setNotes] = useState('');
  const [kind, setKind] = useState('once'); // 'once' | 'daily' | 'range'
  const [daysCount, setDaysCount] = useState(5);
  const [startDate, setStartDate] = useState(defaultDate || toLocalDateStr());
  const [remindTime, setRemindTime] = useState('');

  if (!isOpen) return null;

  const handleSubmit = (e) => {
    e.preventDefault();
    if (!title.trim()) return;
    onSave({
      title,
      notes,
      kind,
      startDate,
      daysCount: kind === 'range' ? Number(daysCount) || 1 : 1,
      remindTime: remindTime || null,
    });
    setTitle('');
    setNotes('');
    setRemindTime('');
    onClose();
  };

  const content = (
    <form onSubmit={handleSubmit} style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
      {isMobile && (
        <div style={{ display: 'flex', justifyContent: 'center' }}>
          <span style={{ width: 40, height: 4, borderRadius: 9999, background: 'var(--outline)' }} />
        </div>
      )}

      <div style={{ display: 'flex', alignItems: 'center', justifyContent: 'space-between' }}>
        <h2 className="title-md">NEW TASK</h2>
        <button
          type="button"
          onClick={onClose}
          aria-label="Close new task modal"
          className="icon-circle"
          style={{ background: 'var(--raised)', color: 'var(--muted)' }}
        >
          <X size={16} />
        </button>
      </div>

      <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
        <label className="mono-sm" style={{ color: 'var(--muted)' }} htmlFor="task-title-input">
          TASK TITLE
        </label>
        <input
          id="task-title-input"
          autoFocus
          required
          className="input-dark"
          placeholder="e.g. Read 10 pages, Practice SQLite sync..."
          value={title}
          onChange={(e) => setTitle(e.target.value)}
        />
      </div>

      <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
        <span className="mono-sm" style={{ color: 'var(--muted)' }}>SCHEDULE KIND</span>
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(3, 1fr)', gap: 8 }}>
          {[
            { id: 'once', label: 'Today only' },
            { id: 'daily', label: 'Daily' },
            { id: 'range', label: 'For N days' },
          ].map((opt) => (
            <button
              key={opt.id}
              type="button"
              onClick={() => setKind(opt.id)}
              className={`pill ${kind === opt.id ? 'pill-coral' : 'pill-raised'}`}
              style={{ justifyContent: 'center', minHeight: 40 }}
            >
              <Repeat size={13} />
              {opt.label}
            </button>
          ))}
        </div>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: kind === 'range' ? '1fr 1fr' : '1fr 1fr', gap: 10 }}>
        <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
          <label className="mono-sm" style={{ color: 'var(--muted)' }} htmlFor="task-start-date">
            <Calendar size={12} style={{ verticalAlign: 'middle', marginRight: 4 }} />
            START DATE
          </label>
          <input
            id="task-start-date"
            type="date"
            className="input-dark mono-sm"
            value={startDate}
            onChange={(e) => setStartDate(e.target.value)}
          />
        </div>

        {kind === 'range' ? (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
            <label className="mono-sm" style={{ color: 'var(--muted)' }} htmlFor="task-days-count">
              NUMBER OF DAYS
            </label>
            <input
              id="task-days-count"
              type="number"
              min={1}
              max={365}
              className="input-dark mono-sm"
              value={daysCount}
              onChange={(e) => setDaysCount(e.target.value)}
            />
          </div>
        ) : (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
            <label className="mono-sm" style={{ color: 'var(--muted)' }} htmlFor="task-remind-time">
              <Clock size={12} style={{ verticalAlign: 'middle', marginRight: 4 }} />
              REMIND AT (OPTIONAL)
            </label>
            <input
              id="task-remind-time"
              type="time"
              className="input-dark mono-sm"
              value={remindTime}
              onChange={(e) => setRemindTime(e.target.value)}
            />
          </div>
        )}
      </div>

      {kind === 'range' && (
        <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
          <label className="mono-sm" style={{ color: 'var(--muted)' }} htmlFor="task-remind-time-range">
            <Clock size={12} style={{ verticalAlign: 'middle', marginRight: 4 }} />
            REMIND AT (OPTIONAL)
          </label>
          <input
            id="task-remind-time-range"
            type="time"
            className="input-dark mono-sm"
            value={remindTime}
            onChange={(e) => setRemindTime(e.target.value)}
          />
        </div>
      )}

      <div style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
        <label className="mono-sm" style={{ color: 'var(--muted)' }} htmlFor="task-notes-input">
          NOTES (OPTIONAL)
        </label>
        <input
          id="task-notes-input"
          className="input-dark"
          placeholder="Short context for this task..."
          value={notes}
          onChange={(e) => setNotes(e.target.value)}
        />
      </div>

      <button
        type="submit"
        className="pill pill-coral"
        style={{ justifyContent: 'center', padding: '12px 16px', fontSize: 14, minHeight: 48 }}
      >
        <Plus size={16} />
        Add Task
      </button>
    </form>
  );

  if (isMobile) {
    return (
      <div className="sheet-backdrop" onClick={onClose}>
        <div className="bottom-sheet" onClick={(e) => e.stopPropagation()}>
          {content}
        </div>
      </div>
    );
  }

  return (
    <div className="backdrop" onClick={onClose}>
      <div className="modal-card" onClick={(e) => e.stopPropagation()}>
        {content}
      </div>
    </div>
  );
}
