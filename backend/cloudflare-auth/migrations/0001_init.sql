CREATE TABLE IF NOT EXISTS users (
  email         TEXT PRIMARY KEY,
  display_name  TEXT NOT NULL DEFAULT '',
  salt          TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  status        TEXT NOT NULL DEFAULT 'pending',
  verified      INTEGER NOT NULL DEFAULT 0,
  created_at    TEXT NOT NULL,
  approved_at   TEXT
);
CREATE TABLE IF NOT EXISTS sessions (
  token      TEXT PRIMARY KEY,
  email      TEXT NOT NULL,
  created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS resets (
  token      TEXT PRIMARY KEY,
  email      TEXT NOT NULL,
  expires_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS admin (
  id      INTEGER PRIMARY KEY CHECK (id = 1),
  chat_id TEXT
);
