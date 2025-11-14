# `src/`

TypeScript sources for the agent runtime. Suggested modules:

| File | Purpose |
| --- | --- |
| `agent.ts` | Defines the Ax router signature plus `student` LLM config and `routeTask` helper. |
| `eval-and-optimize.ts` | Loads eval datasets, runs AxGEPA, and writes artifacts to `artifacts/`. |
| `run.ts` | Boots the agent, optionally loads the latest artifact, and runs a demo request or HTTP server. |
| `registry.ts` | Minimal SQLite client (`createVersion`, `markApproved`, `latestApproved`). |
| `mcp.ts` | MCP host abstraction (`discover`, `call`) for weather/FX/news/internal servers. |

Use `docs/architecture.md` for the exact scaffolds. Keep everything ESM (`"type":"module"`) and run via `tsx`.
