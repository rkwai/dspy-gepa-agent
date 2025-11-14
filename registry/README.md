# `registry/`

Artifacts for the experiment/optimization registry.

- `schema.sql` – canonical SQLite schema for the `versions` + `approvals` tables referenced by `src/registry.ts`.
- Add migrations, seed scripts, or dashboard queries here as the registry evolves.

Apply the schema to your SQLite database file (default `registry/experiments.db`), set `REGISTRY_DB` in `.env`, then use the helper functions from `docs/architecture.md` to write/read artifacts.
