# Operations, Optimization & Tooling

How to run evals, execute GEPA optimization, manage artifacts, connect MCP servers, and promote changes safely. Pair this with `docs/architecture.md`, which holds the diagrams and TypeScript scaffolds referenced below.

---

## Optimization Loop Overview

1. **Collect traces & eval data** – Stream live request traces plus curated JSONL eval sets into the metrics store.
2. **Run AxGEPA** – Use `src/eval-and-optimize.ts` to mutate Ax instructions/demos with multi-objective scoring (accuracy, brevity, cost proxies).
3. **Persist artifacts** – Write the best candidate to `artifacts/gepa-optimization.json` and to the experiment registry (see schema below).
4. **Gate & promote** – Apply manual or automated policy checks. Approved artifacts can be loaded in `src/run.ts` or hot-swapped at runtime.
5. **Rollback** – Keep prior approved versions tagged for instant rollback if new artifacts regress.

The sequence and data-flow diagrams in `docs/architecture.md` visualize this loop end-to-end.

---

## Experiment Registry

### Schema (`registry/schema.sql`)

```sql
create table if not exists versions (
  id integer primary key autoincrement,
  created_at text default (datetime('now')),
  kind text not null,          -- e.g., "candidate_state", "ax-artifact"
  note text,
  payload text not null        -- stringified Ax artifact / metadata
);

create table if not exists approvals (
  id integer primary key autoincrement,
  version_id integer references versions(id),
  status text not null check (status in ('pending','approved','rejected')),
  actor text,
  reason text,
  created_at text default (datetime('now'))
);
```

See `src/registry.ts` (scaffolded in `docs/architecture.md`) for helper functions: `createVersion`, `markApproved`, and `latestApproved`. Set `REGISTRY_DB` to the SQLite file path you want to use (defaults to `registry/experiments.db`).

### Promotion Playbook

1. **Write** – After `src/eval-and-optimize.ts` emits an artifact, call `createVersion("ax-artifact", note, artifactJson)`.
2. **Gate** – Attach automated checks (metric deltas, safety filters) plus manual approvals with `markApproved`.
3. **Read** – On service startup or during a hot reload, fetch `latestApproved("ax-artifact")` and call `toolRouter.applyOptimization`.
4. **Audit** – Store inputs/outputs/metrics for each version to satisfy compliance and regression analysis.

---

## MCP Servers & Host Integration

1. **Discovery** – `InProcessMCPHost` lazily calls `discover()` to connect to stdio/WebSocket MCP servers and cache their capabilities before the first tool call.
2. **Invocation** – When the Ax router selects an MCP-backed tool, forward `{server, method, args}` through `mcpHost.call(...)`. Non-MCP tools can still use direct HTTP clients.
3. **Server Catalog** – Typical servers include weather, FX rates, news/search, and internal systems. Register each with clear canonical IDs so the router can target them reliably.
4. **Resilience** – Wrap MCP calls with retries/timeouts, and propagate structured errors back into the Ax program for optional re-planning.

---

## Evaluations, GEPA, and Promotion

### Evaluations

- Maintain representative JSONL datasets per task or tool router.
- Score on multi-objective metrics (accuracy, JSON schema validity, latency/$ proxies).
- Persist raw predictions alongside scores to debug regressions quickly.

### GEPA Optimization

- Use moderate `numTrials` (e.g., 16) and `maxMetricCalls` to bound cost.
- Enable `minibatch` to shuffle eval samples and avoid overfitting.
- Feed validation examples separate from the training minibatches if possible.

### Promotion & Rollback

- Define acceptance thresholds (e.g., accuracy delta ≥ +3%, brevity within cap).
- Require manual sign-off for sensitive domains or when metrics are close.
- Tag registry versions with channels (`staging`, `prod`) for canary releases.

---

## Production Notes & Differences vs “In-the-Wild”

- Many teams externalize observability/evals (LangSmith, Langfuse, Phoenix). This blueprint keeps optimization close to the code, so add manual gates for safety/compliance.
- MCP adoption is increasing, but start with lazy discovery and least-privilege tool catalogs to control cold start time and security exposure.
- GEPA shines on well-scoped modules (router/tool args). For free-form agents, add LLM judges, safety filters, and more extensive eval suites.
- Store large artifacts (instructions, demos, eval dumps) in object storage referenced by the registry to keep DB rows light.

---

## Appendix: ASCII Fallback

If Mermaid rendering is unavailable, regenerate ASCII diagrams or sequence charts manually from the descriptions in `docs/architecture.md`. A simple approach is to sketch:

```
User -> API -> Orchestrator -> Ax -> MCP/HTTP Tools
                   |             ^
                   v             |
                Evals -> GEPA -> Registry -> Orchestrator
```

You can adapt this skeleton to plantUML, Graphviz, or plain text docs when Mermaid tooling is blocked.
