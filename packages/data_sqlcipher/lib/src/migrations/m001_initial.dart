import 'package:sqflite_common/sqlite_api.dart';

/// The initial schema. See spec §5 for the ER model this reflects.
Future<void> m001Initial(Transaction txn) async {
  final statements = _statements.split(';');
  for (final s in statements) {
    final trimmed = s.trim();
    if (trimmed.isEmpty) continue;
    await txn.execute(trimmed);
  }
}

const _statements = r'''
CREATE TABLE users (
  id            TEXT PRIMARY KEY,
  display_name  TEXT NOT NULL,
  locale        TEXT NOT NULL DEFAULT 'en-IN',
  created_at    INTEGER NOT NULL
);

CREATE TABLE contacts (
  id            TEXT PRIMARY KEY,
  display_name  TEXT NOT NULL,
  phones        TEXT,
  emails        TEXT,
  relation      TEXT,
  preferred_channel TEXT,
  notes         TEXT,
  updated_at    INTEGER NOT NULL
);
CREATE INDEX idx_contacts_name ON contacts(display_name COLLATE NOCASE);

CREATE TABLE messages (
  id            TEXT PRIMARY KEY,
  channel       TEXT NOT NULL,
  direction     TEXT NOT NULL,
  contact_id    TEXT,
  thread_key    TEXT NOT NULL,
  subject       TEXT,
  body          TEXT NOT NULL,
  received_at   INTEGER NOT NULL,
  status        TEXT NOT NULL,
  attachments   TEXT,
  provenance    TEXT NOT NULL,
  raw_hash      TEXT NOT NULL,
  FOREIGN KEY(contact_id) REFERENCES contacts(id)
);
CREATE INDEX idx_messages_thread ON messages(thread_key, received_at);
CREATE UNIQUE INDEX idx_messages_dedup ON messages(raw_hash);

CREATE TABLE documents (
  id            TEXT PRIMARY KEY,
  kind          TEXT NOT NULL,
  title         TEXT NOT NULL,
  file_path     TEXT NOT NULL,
  mime          TEXT NOT NULL,
  size_bytes    INTEGER NOT NULL,
  ocr_text      TEXT,
  metadata      TEXT,
  tags          TEXT,
  expires_at    INTEGER,
  created_at    INTEGER NOT NULL,
  updated_at    INTEGER NOT NULL
);
CREATE INDEX idx_documents_kind ON documents(kind);
CREATE INDEX idx_documents_expiry ON documents(expires_at) WHERE expires_at IS NOT NULL;

CREATE TABLE tasks (
  id            TEXT PRIMARY KEY,
  title         TEXT NOT NULL,
  notes         TEXT,
  status        TEXT NOT NULL,
  priority      INTEGER NOT NULL DEFAULT 3,
  due_at        INTEGER,
  scheduled_for INTEGER,
  duration_min  INTEGER,
  goal_id       TEXT,
  parent_id     TEXT,
  recurrence    TEXT,
  created_at    INTEGER NOT NULL,
  completed_at  INTEGER,
  source        TEXT
);
CREATE INDEX idx_tasks_due ON tasks(due_at) WHERE status IN ('todo','doing');
CREATE INDEX idx_tasks_goal ON tasks(goal_id);

CREATE TABLE events (
  id            TEXT PRIMARY KEY,
  title         TEXT NOT NULL,
  location      TEXT,
  starts_at     INTEGER NOT NULL,
  ends_at       INTEGER NOT NULL,
  all_day       INTEGER NOT NULL DEFAULT 0,
  attendees     TEXT,
  external_id   TEXT,
  external_source TEXT,
  notes         TEXT,
  updated_at    INTEGER NOT NULL
);
CREATE INDEX idx_events_range ON events(starts_at, ends_at);

CREATE TABLE goals (
  id            TEXT PRIMARY KEY,
  title         TEXT NOT NULL,
  description   TEXT,
  target_date   INTEGER,
  status        TEXT NOT NULL,
  progress_pct  INTEGER NOT NULL DEFAULT 0,
  cadence       TEXT,
  created_at    INTEGER NOT NULL,
  updated_at    INTEGER NOT NULL
);

CREATE TABLE milestones (
  id            TEXT PRIMARY KEY,
  goal_id       TEXT NOT NULL,
  title         TEXT NOT NULL,
  target_date   INTEGER,
  status        TEXT NOT NULL,
  ordinal       INTEGER NOT NULL,
  FOREIGN KEY(goal_id) REFERENCES goals(id)
);

CREATE TABLE expenses (
  id            TEXT PRIMARY KEY,
  amount_paise  INTEGER NOT NULL,
  currency      TEXT NOT NULL DEFAULT 'INR',
  merchant      TEXT,
  category      TEXT,
  category_conf REAL,
  occurred_at   INTEGER NOT NULL,
  account       TEXT,
  method        TEXT,
  source        TEXT NOT NULL,
  source_ref    TEXT,
  status        TEXT NOT NULL,
  note          TEXT
);
CREATE INDEX idx_expenses_date ON expenses(occurred_at);
CREATE INDEX idx_expenses_status ON expenses(status);

CREATE TABLE budgets (
  id            TEXT PRIMARY KEY,
  category      TEXT NOT NULL,
  limit_paise   INTEGER NOT NULL,
  period        TEXT NOT NULL DEFAULT 'month',
  updated_at    INTEGER NOT NULL
);

CREATE TABLE trips (
  id            TEXT PRIMARY KEY,
  title         TEXT NOT NULL,
  origin        TEXT,
  destination   TEXT NOT NULL,
  starts_at     INTEGER,
  ends_at       INTEGER,
  status        TEXT NOT NULL,
  budget_paise  INTEGER,
  notes         TEXT
);

CREATE TABLE travel_segments (
  id            TEXT PRIMARY KEY,
  trip_id       TEXT NOT NULL,
  kind          TEXT NOT NULL,
  status        TEXT NOT NULL,
  provider      TEXT,
  reference     TEXT,
  starts_at     INTEGER,
  ends_at       INTEGER,
  from_place    TEXT,
  to_place      TEXT,
  price_paise   INTEGER,
  metadata      TEXT,
  FOREIGN KEY(trip_id) REFERENCES trips(id)
);

CREATE TABLE notifications (
  id            TEXT PRIMARY KEY,
  package       TEXT NOT NULL,
  title         TEXT,
  content       TEXT,
  posted_at     INTEGER NOT NULL,
  category      TEXT,
  category_conf REAL,
  handled_by    TEXT,
  raw_hash      TEXT NOT NULL
);
CREATE UNIQUE INDEX idx_notifications_hash ON notifications(raw_hash);
CREATE INDEX idx_notifications_posted ON notifications(posted_at);

CREATE TABLE learning_items (
  id            TEXT PRIMARY KEY,
  kind          TEXT NOT NULL,
  title         TEXT NOT NULL,
  provider      TEXT,
  goal_id       TEXT,
  status        TEXT NOT NULL,
  progress_pct  INTEGER NOT NULL DEFAULT 0,
  last_session  INTEGER,
  resume_hint   TEXT,
  metadata      TEXT
);

CREATE TABLE memory (
  id            TEXT PRIMARY KEY,
  kind          TEXT NOT NULL,
  title         TEXT,
  body          TEXT NOT NULL,
  source_uri    TEXT NOT NULL,
  tags          TEXT,
  created_at    INTEGER NOT NULL,
  updated_at    INTEGER NOT NULL,
  confidence    REAL NOT NULL DEFAULT 1.0
);
CREATE INDEX idx_memory_kind ON memory(kind);

CREATE TABLE memory_embeddings (
  memory_id     TEXT PRIMARY KEY,
  vector        BLOB NOT NULL,
  dim           INTEGER NOT NULL,
  FOREIGN KEY(memory_id) REFERENCES memory(id) ON DELETE CASCADE
);

CREATE TABLE graph_nodes (
  id            TEXT PRIMARY KEY,
  kind          TEXT NOT NULL,
  ref_id        TEXT,
  label         TEXT NOT NULL,
  metadata      TEXT
);
CREATE INDEX idx_graph_nodes_kind ON graph_nodes(kind);
CREATE INDEX idx_graph_nodes_label ON graph_nodes(label COLLATE NOCASE);

CREATE TABLE graph_edges (
  id            TEXT PRIMARY KEY,
  src           TEXT NOT NULL,
  dst           TEXT NOT NULL,
  relation      TEXT NOT NULL,
  weight        REAL NOT NULL DEFAULT 1.0,
  since         INTEGER,
  FOREIGN KEY(src) REFERENCES graph_nodes(id),
  FOREIGN KEY(dst) REFERENCES graph_nodes(id)
);
CREATE INDEX idx_edges_src ON graph_edges(src, relation);
CREATE INDEX idx_edges_dst ON graph_edges(dst, relation);

CREATE TABLE audit_log (
  id            TEXT PRIMARY KEY,
  at            INTEGER NOT NULL,
  actor         TEXT NOT NULL,
  kind          TEXT NOT NULL,
  subject       TEXT,
  ref_id        TEXT,
  outcome       TEXT,
  detail        TEXT NOT NULL
);
CREATE INDEX idx_audit_at ON audit_log(at);
CREATE INDEX idx_audit_ref ON audit_log(ref_id);

CREATE TABLE consents (
  id            TEXT PRIMARY KEY,
  purpose       TEXT NOT NULL,
  scope         TEXT,
  granted       INTEGER NOT NULL,
  granted_at    INTEGER NOT NULL,
  expires_at    INTEGER,
  detail        TEXT
);
CREATE INDEX idx_consents_purpose ON consents(purpose, scope);

CREATE TABLE plugins (
  id            TEXT PRIMARY KEY,
  version       TEXT NOT NULL,
  enabled       INTEGER NOT NULL DEFAULT 0,
  capabilities  TEXT NOT NULL,
  granted       TEXT NOT NULL,
  manifest_hash TEXT NOT NULL,
  installed_at  INTEGER NOT NULL
);
''';
