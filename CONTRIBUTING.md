# Contributing

Thanks for helping improve the AI Agent Platform blueprint! This guide mirrors typical open-source contributing expectations.

## Before You Start

1. **Read the docs** – Review `docs/architecture.md` and `docs/operations.md` so proposals stay aligned with the intended runtime + registry flow.
2. **Set up the repo** – Install dependencies, copy `.env.example` to `.env`, and apply `registry/schema.sql` to a local SQLite database file (e.g., `registry/experiments.db`) if you plan to run evals/registry flows.

## Workflow

1. **Fork/branch** – Create a feature branch per change. Keep commits focused (docs vs. code).
2. **Implement & test**  
   - Keep TypeScript modules ESM and run them via `tsx`.  
   - Extend eval datasets under `data/` as needed.  
   - When code touches the GEPA loop, run `npx tsx src/eval-and-optimize.ts` and capture relevant artifacts/metrics.  
   - Add or update tests/scripts once they exist in the repo.
3. **Docs & artifacts**  
   - Update the appropriate README (root, folder-level, or `docs/*`) for any new behavior or structure.  
   - Commit only illustrative artifacts; real Ax outputs should flow through the registry (versions + approvals tables).  
   - Note schema or workflow changes in `docs/operations.md`.
4. **Submit PR** – Provide context, screenshots/metrics if applicable, and list the validation steps you ran. Flag any follow-up work or open questions.

## Code Style & Checks

- Prefer descriptive variable names and concise comments only where logic is non-obvious.
- Keep Mermaid diagrams valid; test in a renderer when you modify them.
- Ensure lint/format/test commands (once configured) pass locally before opening a PR.

## Questions / Support

Open an issue for design discussions, clarifications, or large proposed changes. For quick fixes (typos, doc tweaks) feel free to submit a PR directly.
