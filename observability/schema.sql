create table if not exists traces (
  id integer primary key autoincrement,
  run_id text not null unique,          -- correlation ID for the request
  goal text,
  context text,
  entrypoint text,                      -- e.g., "api", "cli", "eval"
  status text default 'in_progress',
  created_at text default (datetime('now'))
);

create table if not exists spans (
  id integer primary key autoincrement,
  trace_id integer not null references traces(id) on delete cascade,
  span_type text not null,              -- "llm", "tool", "mcp", "planner"
  name text not null,                   -- model name or tool id
  start_ms integer,
  end_ms integer,
  payload text,                         -- JSON string with prompts, args, etc.
  status text default 'ok',
  created_at text default (datetime('now'))
);

create table if not exists eval_scores (
  id integer primary key autoincrement,
  trace_id integer references traces(id) on delete cascade,
  dataset text,                         -- eval dataset or scenario id
  metric text not null,
  value real not null,
  threshold real,
  passed integer default null,          -- 1=true, 0=false, null=unknown
  created_at text default (datetime('now'))
);

create table if not exists guardrail_events (
  id integer primary key autoincrement,
  trace_id integer references traces(id) on delete cascade,
  rule text not null,                   -- e.g., "json_schema", "toxicity"
  severity text default 'info',
  status text not null,                 -- "triggered", "resolved", etc.
  details text,                         -- JSON payload describing the issue
  created_at text default (datetime('now'))
);

create index if not exists idx_spans_trace_id on spans(trace_id);
create index if not exists idx_eval_scores_trace_id on eval_scores(trace_id);
create index if not exists idx_guardrail_events_trace_id on guardrail_events(trace_id);
