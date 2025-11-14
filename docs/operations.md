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

## Observability & Guardrails (SQLite-first)

This blueprint uses a self-contained observability plane backed by SQLite. Every trace, span, eval score, and guardrail event lives in the database defined by `OBS_DB`, using the schema in `observability/schema.sql`. If you need dashboards or alerting, query the database directly or replicate the data elsewhere—but the default path is SQLite only.

### Thin instrumentation wrapper

Create a small module (e.g., `src/observability.ts`) that exposes helpers:

- `startTrace(runId, goal, context, entrypoint)`
- `recordSpan(traceId, spanType, name, payload, timings)`
- `recordEval(traceId, dataset, metric, value, threshold, passed)`
- `recordGuardrail(traceId, rule, severity, status, details)`
- `completeTrace(runId, status)`

The wrapper should handle inserts into the SQLite tables, JSON-stringify payloads, and ensure writes are non-blocking (e.g., use a job queue or background worker if throughput grows). Because the schema mirrors common tracing formats, you can later stream these rows into OpenTelemetry, Grafana, or any OSS dashboard if needed—but no paid SaaS is required.

### Data to capture

- **`traces`** – one row per request with `run_id`, goal, status.
- **`spans`** – per LLM/tool/MCP call with payload JSON (prompt, args, latency).
- **`eval_scores`** – GEPA metrics or external judges tagged by dataset/metric.
- **`guardrail_events`** – structured output/constraint violations (schema, safety, etc.).

Because it mirrors typical tracing payloads, you can replay rows into any analytics or visualization stack later or query directly for dashboards.

### FAQ: Why SQLite only?

- **Are external observability services required?**  
  No. For this implementation we standardize on the SQLite schema and the thin wrapper described above.

- **If we capture observability ourselves, is that enough?**  
  Yes. The schema captures all essential metadata (traces, spans, evals, guardrail hits). You can build lightweight dashboards/reports directly against it or export the data later if requirements grow.

- **Does this mean we are building our own observability library?**  
  Only a minimal adapter: its job is to write structured rows to SQLite and expose helper functions to the runtime. You are *not* recreating a full SaaS platform; just codifying the logging contract.

- **Should we still consider other libraries?**  
  Optional. OpenTelemetry SDKs or custom dashboards can ingest the same data if you choose, but the baseline deployment uses only the SQLite wrapper.

- **How does it work end-to-end?**  
  1. The orchestrator emits trace/span/eval/guardrail objects.  
  2. The wrapper inserts each event into SQLite (transactional writes, JSON payloads).  
  3. Downstream scripts/CI jobs can query or export the data for dashboards, alerts, or audits.  
  4. GEPA metrics and registry promotions reference `run_id` so everything stays correlated.  
  This keeps observability self-contained, auditable, and free of third-party dependencies.

---

## Tool Connectivity & Runtime Choices

- **MCP-first:** Keep the MCP host/client/server pattern, discover tools lazily, and allow code-exec only when required so the LLM receives the minimum metadata.
- **Alternative runtimes:** If you deploy inside a queueing or workflow platform, reuse the same Ax/MCP modules and have the host emit traces + registry writes just as the standalone runtime would.
- **Direct HTTP connectors:** When a partner lacks an MCP server, call the API directly but wrap the request with the same tracing and guardrail hooks used for MCP calls.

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
2. **Gate** – Attach automated checks (metric deltas, safety filters) plus manual approvals with `markApproved`. Keep a human-in-the-loop before promotion.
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
- Focus on well-scoped modules (router/tool caller) with clear eval datasets; keep humans in the approval loop when shipping GEPA-derived artifacts.

### Promotion & Rollback

- Define acceptance thresholds (e.g., accuracy delta ≥ +3%, brevity within cap).
- Require manual sign-off for sensitive domains or when metrics are close.
- Tag registry versions with channels (`staging`, `prod`) for canary releases.

---

## Production Notes & Differences vs “In-the-Wild”

- If you later externalize observability/evals, retain the same approval gates for safety/compliance.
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
