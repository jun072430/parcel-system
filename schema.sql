PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS settings (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  community_name TEXT NOT NULL DEFAULT '社區包裹管理',
  default_quota INTEGER NOT NULL DEFAULT 4 CHECK (default_quota BETWEEN 1 AND 100),
  admin_key TEXT NOT NULL,
  guard_key TEXT NOT NULL,
  resident_pass TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
);

CREATE TABLE IF NOT EXISTS households (
  unit TEXT PRIMARY KEY,
  max_members INTEGER NOT NULL DEFAULT 4 CHECK (max_members BETWEEN 1 AND 100),
  head_user_id TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  FOREIGN KEY (head_user_id) REFERENCES users(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  username TEXT NOT NULL UNIQUE COLLATE NOCASE,
  password_hash TEXT NOT NULL,
  role TEXT NOT NULL CHECK (role IN ('resident','guard','admin')),
  name TEXT NOT NULL,
  phone TEXT NOT NULL,
  unit TEXT,
  status TEXT NOT NULL CHECK (status IN ('pending','approved','rejected')),
  is_head INTEGER NOT NULL DEFAULT 0 CHECK (is_head IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  FOREIGN KEY (unit) REFERENCES households(unit) ON UPDATE CASCADE
);
CREATE INDEX IF NOT EXISTS idx_users_unit_status ON users(unit,status);

CREATE TABLE IF NOT EXISTS parcels (
  id TEXT PRIMARY KEY,
  tracking_no TEXT NOT NULL,
  unit TEXT NOT NULL,
  kind TEXT NOT NULL CHECK (kind IN ('一般包裹','掛號信件','生鮮急件')),
  slot TEXT NOT NULL,
  is_damaged INTEGER NOT NULL DEFAULT 0 CHECK (is_damaged IN (0,1)),
  status TEXT NOT NULL DEFAULT 'waiting' CHECK (status IN ('waiting','received')),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  received_at TEXT,
  pickup_method TEXT,
  exception_signer TEXT,
  exception_note TEXT,
  signature_data TEXT,
  FOREIGN KEY (unit) REFERENCES households(unit)
);
CREATE UNIQUE INDEX IF NOT EXISTS idx_parcels_occupied_slot ON parcels(slot) WHERE status='waiting';
CREATE INDEX IF NOT EXISTS idx_parcels_unit_status ON parcels(unit,status,created_at);

CREATE TABLE IF NOT EXISTS pickup_tokens (
  id TEXT PRIMARY KEY,
  token TEXT NOT NULL UNIQUE,
  unit TEXT NOT NULL,
  token_type TEXT NOT NULL CHECK (token_type IN ('dynamic','proxy')),
  expires_at TEXT NOT NULL,
  is_used INTEGER NOT NULL DEFAULT 0 CHECK (is_used IN (0,1)),
  created_by TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  FOREIGN KEY (unit) REFERENCES households(unit),
  FOREIGN KEY (created_by) REFERENCES users(id)
);
CREATE INDEX IF NOT EXISTS idx_tokens_valid ON pickup_tokens(token,is_used,expires_at);

CREATE TABLE IF NOT EXISTS help_tickets (
  id TEXT PRIMARY KEY,
  user_id TEXT NOT NULL,
  unit TEXT NOT NULL,
  category TEXT NOT NULL,
  message TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open','closed')),
  reply TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  closed_at TEXT,
  FOREIGN KEY (user_id) REFERENCES users(id),
  FOREIGN KEY (unit) REFERENCES households(unit)
);

CREATE TABLE IF NOT EXISTS audit_logs (
  id TEXT PRIMARY KEY,
  actor_name TEXT NOT NULL,
  actor_role TEXT NOT NULL,
  action TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
);
CREATE TRIGGER IF NOT EXISTS audit_logs_no_update BEFORE UPDATE ON audit_logs BEGIN SELECT RAISE(ABORT,'audit logs are append-only'); END;
CREATE TRIGGER IF NOT EXISTS audit_logs_no_delete BEFORE DELETE ON audit_logs BEGIN SELECT RAISE(ABORT,'audit logs are append-only'); END;

-- 首次初始化只建立設定列；管理員由 /api/setup/initialize 精靈建立，金鑰由部署者提供。
INSERT OR IGNORE INTO settings (id,community_name,default_quota,admin_key,guard_key,resident_pass)
VALUES (1,'社區包裹管理',4,'SETUP_REQUIRED','SETUP_REQUIRED','SETUP_REQUIRED');
