# Architecture & Implementation Guide

Blueprint for the AI Agent Platform powered by Node.js + TypeScript, Ax DSPy-style programs, GEPA optimization, MCP tool servers, and an experiment registry. Use this document when standing up the runtime, wiring new tools, or extending the optimization loop.

> Mermaid rendering tips: View in GitHub, VS Code, or any Mermaid-enabled preview. If a diagram fails to render, copy only the fenced code block (without the surrounding Markdown) into a Mermaid Live editor.

---

## Detailed Repo Layout

```
.
├─ src/
│  ├─ agent.ts                 # Ax "Signature" (tool router) + forward()
│  ├─ eval-and-optimize.ts     # Ax GEPA compile(), writes artifacts/
│  ├─ run.ts                   # Loads artifact + runs a request
│  ├─ registry.ts              # Minimal SQLite registry client (optional)
│  └─ mcp.ts                   # MCP host integration stubs
├─ data/
│  └─ eval.jsonl               # Tiny eval set (JSONL)
├─ artifacts/
│  └─ gepa-optimization.json   # Saved Ax artifact (created by eval script)
├─ registry/
│  └─ schema.sql               # Experiment Registry tables
├─ docs/
│  ├─ architecture.md          # (this file)
│  └─ operations.md            # Ops / registry / MCP details
├─ package.json
├─ .env                        # OLLAMA_HOST=..., REGISTRY_DB=...
└─ README.md
```

---

## C4 Diagrams

### C4-1 Context (with MCP)

```mermaid
flowchart TB
  %% Nodes
  user([End User])
  client[Client App (Web/Mobile)]
  subgraph platform[AI Agent Platform (Node + TypeScript)]
    apigw[API Gateway]
    orch[Agent Orchestrator]
  end
  subgraph llmopt[LLM + Optimization]
    ax[Ax Program (DSPy-style)]
    llm[LLM Provider(s)]
    evals[Evals Runner]
    telemetry[Telemetry/Metrics]
    gepa[GEPA Optimizer]
    registry[Experiment/Config Registry]
  end
  subgraph tools[Tooling]
    mcphost[MCP Host (in-process)]
    subgraph mcp[MCP Servers]
      mcpWx[Weather Server]
      mcpFx[FX Rates Server]
      mcpNews[News/Search Server]
      mcpEtc[Custom/Internal Servers]
    end
    httpapis[Direct HTTP APIs/DBs]
  end

  %% Edges
  user --> client --> apigw --> orch
  orch <--> ax
  ax <--> llm
  orch --> evals --> telemetry --> gepa
  gepa <--> ax
  gepa <--> registry
  registry --> orch
  orch <--> mcphost
  mcphost <--> mcpWx
  mcphost <--> mcpFx
  mcphost <--> mcpNews
  mcphost <--> mcpEtc
  orch <--> httpapis
```

### C4-2 Container (Node-only)

```mermaid
flowchart LR
  %% Client
  subgraph client[Client]
    ui[Next.js UI / SDK]
    edgeapi[Edge/API Calls]
  end

  %% Core
  subgraph core[Agent Runtime (Node + TypeScript)]
    gw[Fastify/Express API]
    orc[Orchestrator/Planner (Ax)]
    mem[Memory (Vector DB + KV)]
    axprog[Ax Program(s)]
    llmrt[LLM Client(s)]
    mcph[MCP Host]
    dtools[Direct Tool Connectors]
  end

  %% Eval/Opt
  subgraph opt[Evaluation & Optimization]
    ev[Evals Runner]
    met[Telemetry/OLAP]
    ge[GEPA Optimizer]
    reg[Experiment Registry]
  end

  %% MCP servers
  subgraph mcp[MCP Servers]
    s1[Weather]
    s2[FX]
    s3[News/Search]
    sx[Custom/Internal]
  end

  ui --> edgeapi --> gw --> orc
  orc <--> mem
  orc <--> axprog
  axprog <--> llmrt
  orc <--> mcph
  mcph <--> s1
  mcph <--> s2
  mcph <--> s3
  mcph <--> sx
  orc <--> dtools

  orc --> ev --> met --> ge
  ge <--> axprog
  ge <--> reg
  reg --> orc
```

### C4-3 Components: MCP Integration

```mermaid
flowchart TB
  subgraph orchestrator[Orchestrator (TS)]
    router[Task Router (Ax)]
    planner[Planner/Decomposer (Ax)]
  end

  subgraph mcpstack[MCP Stack (in-process)]
    host[MCP Host]
    transport[Transport (stdio/websocket)]
    proto[MCP Protocol]
  end

  subgraph servers[MCP Servers]
    wx[Weather Server]
    fx[FX Server]
    news[News/Search Server]
    internal[Internal Tooling Server]
  end

  router --> planner
  planner --> host
  host --> transport --> servers
  servers --> proto --> host
  host --> router
```

### C4-3b Components: Experiment Registry

```mermaid
flowchart LR
  %% Producers
  subgraph producers[Producers]
    gepa[GEPA Optimizer]
    evals[Evals Runner]
    orch_writer[Orchestrator (online writer)]
  end

  %% Consumers
  subgraph consumers[Consumers]
    orch_reader[Orchestrator (startup/Hot-reload)]
    axprog[Ax Program (applyOptimization)]
    dash[Ops Dashboard/Analytics]
    auditor[Audit/Compliance]
  end

  %% Registry Service
  subgraph registry[Experiment Registry Service]
    apiw[Write API]
    apir[Read API]
    policy[Policy Engine (constraints/approvals)]
    lineage[Lineage Tracker (parents->children)]
    snapshot[Snapshotter (freeze artifacts)]
    tags[Tagger (labels, channels)]
  end

  %% Storage
  subgraph storage[Storage]
    subgraph rdbms[Relational DB (SQLite)]
      tbl_exp[experiments]
      tbl_ver[versions]
      tbl_art[artifacts]
      tbl_line[lineage]
      tbl_tag[tags]
      tbl_gate[approvals/gates]
      tbl_sum[metric_summaries]
    end
    subgraph obj[Object Store (S3/GCS)]
      blobs[Large Artifacts (instructions,demos,configs,eval dumps)]
    end
  end

  gepa --> apiw
  evals --> apiw
  orch_writer --> apiw

  apiw --> policy
  policy --> lineage
  apiw --> snapshot
  apiw --> tags

  apiw --> tbl_ver
  apiw --> tbl_art
  apiw --> tbl_sum
  lineage --> tbl_line
  tags --> tbl_tag
  snapshot --> blobs
  apiw --> tbl_gate

  apir --> tbl_ver
  apir --> tbl_art
  apir --> tbl_tag
  apir --> tbl_gate
  apir --> blobs

  orch_reader --> apir
  axprog --> apir
  dash --> apir
  auditor --> apir

  policy -. gating/approval .-> tbl_gate
  dash -. approve/reject .-> policy
```

### C4-4 Code/Implementation View

```mermaid
classDiagram
  class Orchestrator {
    +handleRequest(goal, context)
    +invokeTool(name, args)
    +refine(answer?)
  }
  class AxProgram {
    +forward(input) Prediction
    +applyOptimization(artifact)
  }
  class AxGEPA {
    +compile(program, examples, metricFn, options) -> Result
  }
  class EvalRunner {
    +loadJsonl(path)
    +evaluate(program, dataset) -> Metrics
  }
  class RegistryClient {
    +createVersion(kind, note, payload)
    +getLatestApproved(tag) -> Artifact
  }
  class MCPHost {
    +discover()
    +call(server, method, args) -> Result
  }
  class MCPServer {
    <<external>>
  }
  class LLMClient {
    +invoke(messages, config) -> text/json
  }

  Orchestrator --> AxProgram
  Orchestrator --> MCPHost
  MCPHost --> MCPServer
  AxProgram --> LLMClient
  AxGEPA --> AxProgram
  EvalRunner --> AxProgram
  AxGEPA --> EvalRunner
  RegistryClient --> Orchestrator
  AxGEPA --> RegistryClient
```

---

## End-to-End Flow

### Request → MCP → Evals → GEPA → Artifact

```mermaid
sequenceDiagram
  autonumber
  participant U as User
  participant G as API Gateway
  participant O as Orchestrator (TS)
  participant A as Ax Program
  participant L as LLM
  participant H as MCP Host
  participant S as MCP Servers
  participant T as HTTP Tools
  participant E as Evals
  participant P as GEPA
  participant R as Registry
  participant B as Observability DB

  U->>G: Task (goal, inputs)
  G->>O: Forward
  O->>A: forward({goal, context})
  A->>L: inference (plan/tool pick)
  L-->>A: plan + tool call
  A-->>O: {tool_name, tool_args}

  alt MCP tool
    O->>H: invoke(tool_name, args)
    H->>S: request
    S-->>H: result
    H-->>O: result
  else Direct HTTP
    O->>T: call API/DB
    T-->>O: result
  end

  O->>A: refine (optional)
  A->>L: inference
  L-->>O: final output
  O-->>G: response to user

  Note over O: log traces (inputs, plan, tool I/O, outputs)
  O->>B: insert trace + spans
  E->>B: log eval metrics
  P->>B: log optimization status

  O->>E: submit evals
  E-->>P: metrics + feedback
  P->>A: GEPA compile (mutate candidates)
  P->>E: re-eval candidates
  E-->>P: scores (multi-objective)
  P->>R: persist best artifact
  P-->>O: (optional) notify new version
```

### System Data Flow

```mermaid
flowchart LR
  subgraph live[Live]
    req[Live Requests] --> obsdb[Observability DB (SQLite)]
  end

  subgraph datasets[Datasets]
    evalset[Eval Set (JSONL)]
    prodsamp[Sampled Prod Cases]
  end

  subgraph optimize[Optimization Loop]
    metrics[Metrics (quality/latency/cost/safety)]
    gepa[GEPA Search (mutations + Pareto)]
    artifact[Ax Artifact (instruction,demos,config)]
  end

  obsdb --> metrics
  evalset --> metrics
  prodsamp --> metrics

  metrics --> gepa
  gepa --> artifact
  artifact --> axapply[Ax Program (applyOptimization)]
  axapply --> orch[Orchestrator]

  subgraph tooling[Tools]
    mcphost[MCP Host] <--> mcpservers[MCP Servers]
    httpc[HTTP Tooling]
  end

  orch <--> mcphost
  orch <--> httpc
  orch --> obsdb
```

---

## Production Observability & Evals

This blueprint standardizes on the SQLite database defined by `OBS_DB` (schema in `observability/schema.sql`). Instrument the orchestrator and Ax modules so every run emits:

1. **Structured traces** – span per LLM/tool call with prompt/completion hashes, cost, latency.
2. **Eval metadata** – dataset ID, scenario tags, judge scores (your GEPA metric can be pushed here).
3. **Promotion signals** – registry version IDs, approval status, rollout channel.

Keep these services off the hot path: the agent runtime posts telemetry asynchronously, while the registry/promotion flow consumes their dashboards and alerts when deciding if a GEPA artifact is safe to ship.

---

## TypeScript Scaffolds (Ax + GEPA + Evals + Artifact Loading)

All snippets assume ESM (`"type": "module"`) and `tsx` for execution.

### `src/agent.ts`

```ts
import { ai, ax, type AxAI } from "@ax-llm/ax";

export const student = ai({
  name: "ollama",
  config: {
    model: "llama3.1",
    baseUrl: process.env.OLLAMA_HOST ?? "http://localhost:11434"
  }
});

export const toolRouter = ax(`
  goal:string "User task in natural language",
  context?:string "extra hints or user profile" ->
  tool_name:class "getWeather, fxRate, newsSearch" "canonical tool ID",
  tool_args:json "strict JSON with args for the chosen tool"
`);

export async function routeTask(llm: AxAI, goal: string, context = "") {
  return toolRouter.forward(llm, { goal, context });
}
```

### `data/eval.jsonl`

```json
{"id":"1","goal":"Find weather for Manila today and return tool args JSON.","context":"User in PH","gold_tool_name":"getWeather"}
{"id":"2","goal":"Look up exchange rate USD->PHP; return tool args JSON.","context":"","gold_tool_name":"fxRate"}
{"id":"3","goal":"Search latest headline about PSEi.","context":"finance","gold_tool_name":"newsSearch"}
```

### `src/eval-and-optimize.ts`

```ts
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { AxGEPA, ai } from "@ax-llm/ax";
import { toolRouter } from "./agent.js";

type Example = {
  id: string;
  goal: string;
  context?: string;
  gold_tool_name: "getWeather" | "fxRate" | "newsSearch";
};

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const DATA = path.resolve(__dirname, "../data/eval.jsonl");

async function loadEval(): Promise<Example[]> {
  const raw = await fs.readFile(DATA, "utf8");
  return raw.split("\n").filter(Boolean).map((l) => JSON.parse(l));
}

function multiObjectiveMetric({
  prediction,
  example
}: {
  prediction: { tool_name?: string; tool_args?: any };
  example: Example;
}) {
  const accuracy = prediction?.tool_name === example.gold_tool_name ? 1 : 0;
  const argsStr = typeof prediction?.tool_args === "string"
    ? prediction.tool_args
    : JSON.stringify(prediction?.tool_args ?? {});
  const len = argsStr.length;
  const brevity = len <= 40 ? 1 : len <= 80 ? 0.7 : len <= 140 ? 0.4 : 0.1;
  const cheapness = brevity; // proxy
  return { accuracy, brevity, cheapness };
}

async function main() {
  const train = await loadEval();
  const val = train;

  const student = ai({
    name: "ollama",
    config: {
      model: "llama3.1",
      baseUrl: process.env.OLLAMA_HOST ?? "http://localhost:11434"
    }
  });

  const optimizer = new AxGEPA({
    studentAI: student,
    numTrials: 16,
    minibatch: true,
    verbose: true
  });

  const result = await optimizer.compile(
    toolRouter,
    train,
    ({ prediction, example }) => multiObjectiveMetric({ prediction, example }),
    { validationExamples: val, maxMetricCalls: 200 }
  );

  if (result.optimizedProgram) {
    toolRouter.applyOptimization(result.optimizedProgram);
    const artifact = {
      version: "2.0",
      optimizerType: result.optimizedProgram.optimizerType,
      bestScore: result.optimizedProgram.bestScore,
      instruction: result.optimizedProgram.instruction,
      demos: result.optimizedProgram.demos,
      examples: result.optimizedProgram.examples,
      modelConfig: result.optimizedProgram.modelConfig,
      timestamp: new Date().toISOString()
    };
    const out = path.resolve(__dirname, "../artifacts/gepa-optimization.json");
    await fs.mkdir(path.dirname(out), { recursive: true });
    await fs.writeFile(out, JSON.stringify(artifact, null, 2), "utf8");
    console.log(`Saved optimization artifact -> ${out}`);
  }
}

main().catch((e) => { console.error(e); process.exit(1); });
```

### `src/run.ts`

```ts
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { toolRouter, student } from "./agent.js";

const __dirname = path.dirname(fileURLToPath(import.meta.url));

async function maybeLoadOptimization() {
  const p = path.resolve(__dirname, "../artifacts/gepa-optimization.json");
  try {
    const s = await fs.readFile(p, "utf8");
    const artifact = JSON.parse(s);
    toolRouter.applyOptimization(artifact);
    console.log("Loaded GEPA optimization artifact.");
  } catch {
    console.log("No GEPA artifact found—using baseline program.");
  }
}

async function demo() {
  await maybeLoadOptimization();
  const out = await toolRouter.forward(student, {
    goal: "Look up exchange rate USD->PHP; return tool args JSON.",
    context: ""
  });
  console.log(out);
}

demo().catch((e) => { console.error(e); process.exit(1); });
```

### `src/registry.ts` (client sketch)

```ts
import Database from "better-sqlite3";

const dbPath = process.env.REGISTRY_DB ?? "registry/experiments.db";
const db = new Database(dbPath);
db.pragma("journal_mode = WAL");

export function createVersion(kind: string, note: string, payload: any) {
  const info = db
    .prepare(
      `insert into versions(kind, note, payload) values (?, ?, ?)`
    )
    .run(kind, note, JSON.stringify(payload));
  return Number(info.lastInsertRowid);
}

export function markApproved(
  versionId: number,
  actor = "system",
  reason = "policy gate"
) {
  db.prepare(
    `insert into approvals(version_id, status, actor, reason)
     values (?, 'approved', ?, ?)`
  ).run(versionId, actor, reason);
}

export function latestApproved(kind = "ax-artifact"): any | null {
  const row = db
    .prepare(
      `select v.payload from versions v
       join approvals a on a.version_id = v.id and a.status = 'approved'
       where v.kind = ?
       order by v.created_at desc
       limit 1`
    )
    .get(kind);
  return row ? JSON.parse(row.payload) : null;
}
```

---

## MCP Host Stub (`src/mcp.ts`)

```ts
export interface MCPHost {
  discover(): Promise<void>;
  call(server: string, method: string, args: unknown): Promise<unknown>;
}

/** Lazy discovery: load server metadata only when needed, then reuse the connection so the router does not ship every tool schema to the LLM. */
export class InProcessMCPHost implements MCPHost {
  private ready = false;

  async discover() {
    if (this.ready) return;
    // TODO: connect stdio/ws to servers, fetch capabilities + code-exec settings
    // Consider loading only the tool schemas requested by the plan to lower token cost.
    this.ready = true;
  }

  async call(server: string, method: string, args: unknown) {
    if (!this.ready) await this.discover();
    // TODO: route to the right MCP server (weather/fx/news/custom)
    // For code-exec MCP servers, sandbox execution and forward logs/metrics to observability.
    return { ok: true, server, method, args };
  }
}
```

Use `docs/operations.md` for MCP deployment patterns, registry governance, and optimization procedures.
