# `data/`

Home for eval datasets (JSON/JSONL) used by `src/eval-and-optimize.ts`.

- Start with `eval.jsonl` as shown in `docs/architecture.md`.
- Keep datasets versioned; treat them like test fixtures.
- Consider subfolders (`/routing`, `/safety`, etc.) if you maintain multiple eval suites.
