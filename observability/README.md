# `observability/`

SQLite schema and notes for storing traces, spans, evaluation metrics, and guardrail events locally. This repo standardizes on SQLite for observability—no external SaaS required—so every telemetry event lives in this database (you can export or build dashboards later if needed).

- `schema.sql` – tables for `traces`, `spans`, `eval_scores`, and `guardrail_events`.
- Default database path: `observability/observability.db` (configurable via `OBS_DB`).

Run the schema with:

```bash
sqlite3 observability/observability.db < observability/schema.sql
```

The orchestrator should insert one `traces` row per user request, child rows in `spans` for each LLM/tool/MCP call, `eval_scores` for metric outputs (including GEPA metrics), and `guardrail_events` whenever a constraint fires. Build a thin wrapper (e.g., `src/observability.ts`) that hides the SQLite writes so runtime code just calls helper functions like `recordSpan(...)` or `recordGuardrail(...)`.
