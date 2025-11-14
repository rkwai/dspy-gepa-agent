create table if not exists versions (
  id integer primary key autoincrement,
  created_at text default (datetime('now')),
  kind text not null,          -- e.g., "candidate_state", "ax-artifact"
  note text,
  payload text not null        -- JSON string for the Ax artifact or metadata
);

create table if not exists approvals (
  id integer primary key autoincrement,
  version_id integer references versions(id),
  status text not null check (status in ('pending','approved','rejected')),
  actor text,
  reason text,
  created_at text default (datetime('now'))
);
