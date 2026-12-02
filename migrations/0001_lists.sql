-- The family's daily list. Items repeat every day; ticks are per UK date.
CREATE TABLE items (
  id TEXT PRIMARY KEY,
  list_id TEXT NOT NULL,
  title TEXT NOT NULL,
  card TEXT NOT NULL,
  time TEXT,            -- "HH:MM" UK time, or NULL for "any time"
  note TEXT,
  added_by TEXT NOT NULL DEFAULT 'family',
  created_at TEXT NOT NULL
);
CREATE INDEX items_list ON items (list_id);

CREATE TABLE ticks (
  item_id TEXT NOT NULL,
  list_id TEXT NOT NULL,
  date TEXT NOT NULL,   -- "YYYY-MM-DD" in Europe/London
  done_at TEXT NOT NULL,
  done_by TEXT NOT NULL,
  PRIMARY KEY (item_id, date)
);
CREATE INDEX ticks_list_date ON ticks (list_id, date);
