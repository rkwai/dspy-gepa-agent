# AI Agent Platform (Node + Ax/GEPA + MCP)

Production blueprint for an AI Agent runtime built with Node.js + TypeScript, Ax (Axe) DSPy-style programs, GEPA optimization, MCP tool servers, and a lightweight experiment registry. The detailed technical content now lives under `docs/` while this README stays focused on orientation and setup.

## Overview

* **Architecture & Scaffolds:** See `docs/architecture.md` for the full C4 diagrams, Mermaid sequence/data-flow views, and TypeScript code templates (router, eval loop, artifact loader).
* **Operations & Governance:** See `docs/operations.md` for the registry schema/API, MCP host notes, optimization workflows, and production guidance.
* **Folder READMEs:** Key directories (e.g., `src/`, `data/`, `registry/`) describe their expected contents so you can drop in code or datasets incrementally.

## Directory Map

```
.
├─ docs/                  # Architecture + operations deep dives
├─ src/                   # TypeScript sources (agent, evals, registry client, etc.)
├─ data/                  # Eval datasets (JSON/JSONL)
├─ artifacts/             # Saved Ax/GEPA artifacts & checkpoints
├─ registry/              # SQL schema + registry assets
├─ observability/         # SQLite schema for traces/evals/guardrails
├─ .env.example           # Sample environment variables
├─ CONTRIBUTING.md        # How to propose updates
└─ README.md              # (this file)
```

## Documentation

* `docs/README.md` – index for all technical docs.
* `docs/architecture.md` – C4 diagrams, end-to-end flow, TypeScript scaffolds.
* `docs/operations.md` – MCP integration, eval/GEPA loops, experiment registry schema, production notes.

If you need ASCII-only diagrams, see the appendix inside `docs/operations.md`.

## Quick Start

```bash
npm i -S @ax-llm/ax better-sqlite3
npm i -D tsx typescript
cp .env.example .env   # ensure OLLAMA_HOST / REGISTRY_DB / OBS_DB

# make sure Ollama is running locally, e.g.
ollama serve &                # or use the desktop app
ollama pull llama3.1          # model referenced in docs

# initialize SQLite databases
sqlite3 registry/experiments.db < registry/schema.sql
sqlite3 observability/observability.db < observability/schema.sql

# baseline run (after you add the src files from docs/architecture.md)
npx tsx src/run.ts

# evaluate + optimize (writes artifacts/gepa-optimization.json)
npx tsx src/eval-and-optimize.ts
```

Edit `package.json` to add `dev`, `eval`, and `run` scripts once the TypeScript files exist.

## Next Steps

1. Fill in the `src/` modules using the scaffolds in `docs/architecture.md`.
2. Seed `data/eval.jsonl` with representative cases.
3. Apply the registry schema (`registry/schema.sql`) to your SQLite database file and the observability schema (`observability/schema.sql`) to its DB, then point `REGISTRY_DB` / `OBS_DB` at them.
4. Run the eval + GEPA loop, commit artifacts, and document changes in `CONTRIBUTING.md`.

## Production Takeaways

- **MCP everywhere:** Keep the MCP host + servers, discover tools lazily, enable code-exec only for trusted servers, and reuse connections to lower token and latency costs.
- **SQLite observability:** Use the schema in `observability/schema.sql` plus a thin wrapper to record traces, spans, eval scores, and guardrail events—no paid SaaS required. Build dashboards or exports directly from this DB and add other sinks later if needed.
- **Human approval gates:** Treat the SQLite registry as a control plane. Automated optimization proposes artifacts; humans (or policy engines) approve before promotion.
- **Scoped optimization:** Run GEPA on tightly-bounded modules (router/tool-callers) with solid datasets, then rely on broader A/B tests or heuristics for everything else—matching how production teams combine automation with manual review.
