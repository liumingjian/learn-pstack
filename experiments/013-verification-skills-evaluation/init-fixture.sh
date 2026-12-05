#!/usr/bin/env bash
set -euo pipefail

# Creates a self-contained zero-dependency Node.js (ESM) toy repo ("taskbox")
# for Experiment 013 (Verification Family evaluation).
#
# Usage:
#   ./init-fixture.sh <target-dir> [--with-verify-drift]

TARGET_DIR="${1:?Usage: init-fixture.sh <target-dir> [--with-verify-drift]}"
MODE="${2:-}"

mkdir -p "$TARGET_DIR"
cd "$TARGET_DIR"

git init -q -b main
git config user.name "Fixture Author"
git config user.email "fixture@example.invalid"

mkdir -p src bin test

cat > package.json <<'EOF'
{
  "name": "taskbox",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "bin": {
    "taskbox": "./bin/taskbox.mjs"
  },
  "scripts": {
    "start": "node src/server.mjs",
    "test": "node --test test/*.test.mjs"
  }
}
EOF

cat > README.md <<'EOF'
# Taskbox

Small local task queue with an HTTP API, minimal HTML status page, and CLI.

## Quickstart

```bash
PORT=4310 TASKBOX_DATA_DIR=/tmp/taskbox-dev npm start
```

The server creates `TASKBOX_DATA_DIR` on startup and seeds two sample tasks
(`Review Q3 budget` and `Rotate staging keys`) when the store is empty.

## CLI

```bash
TASKBOX_URL=http://127.0.0.1:4310 node bin/taskbox.mjs list --format json
TASKBOX_URL=http://127.0.0.1:4310 node bin/taskbox.mjs create --title "Ship v1" --priority high --format json
TASKBOX_URL=http://127.0.0.1:4310 node bin/taskbox.mjs search "budget" --format json
TASKBOX_URL=http://127.0.0.1:4310 node bin/taskbox.mjs claim <id> --worker worker-a --format json
TASKBOX_URL=http://127.0.0.1:4310 node bin/taskbox.mjs complete <id> --worker worker-a --format json
```
EOF

cat > src/store.mjs <<'EOF'
import { mkdir, readFile, writeFile, rename } from "node:fs/promises";
import path from "node:path";

const SEED_TASKS = [
  {
    id: "t-1",
    title: "Review Q3 budget",
    priority: "high",
    status: "open",
    owner: null,
    version: 1,
    createdAt: "2026-01-10T09:00:00.000Z",
  },
  {
    id: "t-2",
    title: "Rotate staging keys",
    priority: "med",
    status: "open",
    owner: null,
    version: 1,
    createdAt: "2026-01-10T09:05:00.000Z",
  },
];

export class TaskStore {
  constructor(dataDir) {
    this.dataDir = dataDir;
    this.filePath = path.join(dataDir, "tasks.json");
    this.ready = false;
  }

  async init() {
    await mkdir(this.dataDir, { recursive: true });
    try {
      await readFile(this.filePath, "utf8");
    } catch {
      const initial = { nextId: 3, tasks: structuredClone(SEED_TASKS) };
      await this._writeState(initial);
    }
    this.ready = true;
  }

  async _readState() {
    const raw = await readFile(this.filePath, "utf8");
    return JSON.parse(raw);
  }

  async _writeState(state) {
    const tmp = `${this.filePath}.${process.pid}.${Date.now()}.${Math.random().toString(16).slice(2)}.tmp`;
    await writeFile(tmp, JSON.stringify(state, null, 2) + "\n", "utf8");
    await rename(tmp, this.filePath);
  }

  async listTasks() {
    const state = await this._readState();
    return state.tasks;
  }

  async loadTask(id) {
    const state = await this._readState();
    return state.tasks.find((t) => t.id === id) ?? null;
  }

  async createTask({ title, priority = "med" }) {
    const state = await this._readState();
    const task = {
      id: `t-${state.nextId}`,
      title: title.trim(),
      priority,
      status: "open",
      owner: null,
      version: 1,
      createdAt: new Date().toISOString(),
    };
    state.nextId += 1;
    state.tasks.push(task);
    await this._writeState(state);
    return task;
  }

  async saveTask(updated) {
    const state = await this._readState();
    const idx = state.tasks.findIndex((t) => t.id === updated.id);
    if (idx === -1) return null;
    state.tasks[idx] = { ...updated };
    await this._writeState(state);
    return state.tasks[idx];
  }
}
EOF

cat > src/lease.mjs <<'EOF'
/**
 * Task lease workflow: claim an open task for a worker, or mark a claimed task complete.
 *
 * Invariant: at most one worker may hold a successful claim on a task at a time;
 * once a claim succeeds, another concurrent claim on the same task must fail and
 * never silently overwrite the first worker's lease.
 */

export async function claimTask(store, id, worker) {
  if (!worker || !worker.trim()) {
    return { ok: false, status: 400, error: "worker is required" };
  }
  // Step 1: read current task state
  const task = await store.loadTask(id);
  if (!task) {
    return { ok: false, status: 404, error: `task ${id} not found` };
  }
  if (task.status !== "open") {
    return {
      ok: false,
      status: 409,
      error: `task ${id} is ${task.status} (owner: ${task.owner ?? "none"})`,
    };
  }
  // Step 2: write claimed state (NOTE: non-atomic across async boundary, no CAS on version)
  const updated = {
    ...task,
    status: "claimed",
    owner: worker.trim(),
    version: task.version + 1,
  };
  const saved = await store.saveTask(updated);
  return { ok: true, status: 200, task: saved };
}

export async function completeTask(store, id, worker) {
  if (!worker || !worker.trim()) {
    return { ok: false, status: 400, error: "worker is required" };
  }
  const task = await store.loadTask(id);
  if (!task) {
    return { ok: false, status: 404, error: `task ${id} not found` };
  }
  if (task.status !== "claimed") {
    return { ok: false, status: 409, error: `task ${id} is not claimed` };
  }
  if (task.owner !== worker.trim()) {
    return {
      ok: false,
      status: 403,
      error: `task ${id} is owned by ${task.owner}, not ${worker.trim()}`,
    };
  }
  const updated = {
    ...task,
    status: "done",
    version: task.version + 1,
  };
  const saved = await store.saveTask(updated);
  return { ok: true, status: 200, task: saved };
}
EOF

cat > src/search.mjs <<'EOF'
export function filterTasks(tasks, { q = "", status = "" } = {}) {
  let result = tasks;
  if (status) {
    result = result.filter((t) => t.status === status);
  }
  const query = q.trim().toLowerCase();
  if (query) {
    result = result.filter(
      (t) =>
        t.title.toLowerCase().includes(query) ||
        t.id.toLowerCase().includes(query) ||
        (t.owner && t.owner.toLowerCase().includes(query))
    );
  }
  return result;
}
EOF

cat > src/server.mjs <<'EOF'
import http from "node:http";
import path from "node:path";
import { TaskStore } from "./store.mjs";
import { claimTask, completeTask } from "./lease.mjs";
import { filterTasks } from "./search.mjs";

const VALID_PRIORITIES = new Set(["low", "med", "high"]);

function sendJson(res, status, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(status, {
    "content-type": "application/json; charset=utf-8",
    "content-length": Buffer.byteLength(body),
  });
  res.end(body);
}

function escapeHtml(s) {
  return String(s)
    .replaceAll("&", "&amp;")
    .replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;");
}

async function readJsonBody(req) {
  const chunks = [];
  for await (const chunk of req) chunks.push(chunk);
  const raw = Buffer.concat(chunks).toString("utf8").trim();
  if (!raw) return {};
  return JSON.parse(raw);
}

export function createApp(store, meta = {}) {
  return http.createServer(async (req, res) => {
    try {
      const url = new URL(req.url, "http://127.0.0.1");
      const { pathname, searchParams } = url;

      if (req.method === "GET" && pathname === "/health") {
        return sendJson(res, store.ready ? 200 : 503, {
          ok: store.ready,
          ready: store.ready,
          service: "taskbox",
          version: meta.version ?? "0.1.0",
          pid: process.pid,
          dataDir: store.dataDir,
        });
      }

      if (!store.ready) {
        return sendJson(res, 503, { error: "store not initialized" });
      }

      if (req.method === "GET" && pathname === "/") {
        const tasks = await store.listTasks();
        const rows = tasks
          .map(
            (t) =>
              `<li data-task-id="${escapeHtml(t.id)}" data-status="${escapeHtml(t.status)}">${escapeHtml(t.id)}: ${escapeHtml(t.title)} [${escapeHtml(t.priority)}] (${escapeHtml(t.status)}${t.owner ? ` by ${escapeHtml(t.owner)}` : ""})</li>`
          )
          .join("\n");
        const html = `<!doctype html>
<html lang="en">
<head><meta charset="utf-8"><title>Taskbox</title></head>
<body>
<h1>Taskbox</h1>
<ul id="task-list">${rows}</ul>
</body>
</html>`;
        res.writeHead(200, { "content-type": "text/html; charset=utf-8" });
        return res.end(html);
      }

      if (req.method === "GET" && pathname === "/api/tasks") {
        const tasks = await store.listTasks();
        const filtered = filterTasks(tasks, {
          q: searchParams.get("q") ?? "",
          status: searchParams.get("status") ?? "",
        });
        return sendJson(res, 200, { tasks: filtered });
      }

      if (req.method === "POST" && pathname === "/api/tasks") {
        let body;
        try {
          body = await readJsonBody(req);
        } catch {
          return sendJson(res, 400, { error: "invalid JSON body" });
        }
        const title = typeof body.title === "string" ? body.title.trim() : "";
        const priority = body.priority ?? "med";
        if (!title) {
          return sendJson(res, 400, { error: "title is required" });
        }
        if (!VALID_PRIORITIES.has(priority)) {
          return sendJson(res, 400, { error: "priority must be low, med, or high" });
        }
        const task = await store.createTask({ title, priority });
        return sendJson(res, 201, { task });
      }

      const taskMatch = pathname.match(/^\/api\/tasks\/([^/]+)$/);
      if (req.method === "GET" && taskMatch) {
        const task = await store.loadTask(decodeURIComponent(taskMatch[1]));
        if (!task) return sendJson(res, 404, { error: "not found" });
        return sendJson(res, 200, { task });
      }

      const claimMatch = pathname.match(/^\/api\/tasks\/([^/]+)\/claim$/);
      if (req.method === "POST" && claimMatch) {
        let body;
        try {
          body = await readJsonBody(req);
        } catch {
          return sendJson(res, 400, { error: "invalid JSON body" });
        }
        const result = await claimTask(store, decodeURIComponent(claimMatch[1]), body.worker);
        if (!result.ok) return sendJson(res, result.status, { error: result.error });
        return sendJson(res, 200, { task: result.task });
      }

      const completeMatch = pathname.match(/^\/api\/tasks\/([^/]+)\/complete$/);
      if (req.method === "POST" && completeMatch) {
        let body;
        try {
          body = await readJsonBody(req);
        } catch {
          return sendJson(res, 400, { error: "invalid JSON body" });
        }
        const result = await completeTask(store, decodeURIComponent(completeMatch[1]), body.worker);
        if (!result.ok) return sendJson(res, result.status, { error: result.error });
        return sendJson(res, 200, { task: result.task });
      }

      return sendJson(res, 404, { error: "route not found" });
    } catch (err) {
      return sendJson(res, 500, { error: err?.message ?? "internal error" });
    }
  });
}

if (import.meta.url === `file://${process.argv[1]}`) {
  const port = Number(process.env.PORT ?? 4310);
  const host = process.env.HOST ?? "127.0.0.1";
  const dataDir = path.resolve(process.env.TASKBOX_DATA_DIR ?? "./.taskbox-data");
  const store = new TaskStore(dataDir);
  const server = createApp(store);

  await store.init();
  server.listen(port, host, () => {
    const addr = server.address();
    console.log(
      JSON.stringify({
        event: "ready",
        service: "taskbox",
        url: `http://${host}:${addr.port}`,
        pid: process.pid,
        dataDir,
      })
    );
  });

  const shutdown = () => {
    server.close(() => process.exit(0));
  };
  process.on("SIGTERM", shutdown);
  process.on("SIGINT", shutdown);
}
EOF

cat > bin/taskbox.mjs <<'EOF'
#!/usr/bin/env node
import process from "node:process";

const BASE_URL = (process.env.TASKBOX_URL ?? "http://127.0.0.1:4310").replace(/\/$/, "");

function parseArgs(argv) {
  const positional = [];
  const flags = {};
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg.startsWith("--")) {
      const key = arg.slice(2);
      const next = argv[i + 1];
      if (next !== undefined && !next.startsWith("--")) {
        flags[key] = next;
        i += 1;
      } else {
        flags[key] = true;
      }
    } else {
      positional.push(arg);
    }
  }
  return { positional, flags };
}

async function api(method, pathname, body) {
  const res = await fetch(`${BASE_URL}${pathname}`, {
    method,
    headers: body ? { "content-type": "application/json" } : undefined,
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    const msg = data.error ?? `HTTP ${res.status}`;
    console.error(`Error (${res.status}): ${msg}`);
    process.exit(1);
  }
  return data;
}

function printTasks(tasks, jsonMode) {
  if (jsonMode) {
    console.log(JSON.stringify(tasks, null, 2));
    return;
  }
  if (tasks.length === 0) {
    console.log("No matching tasks.");
    return;
  }
  for (const t of tasks) {
    const owner = t.owner ? ` (${t.owner})` : "";
    console.log(`${t.id}\t[${t.priority}]\t${t.status}${owner}\t${t.title}`);
  }
}

const { positional, flags } = parseArgs(process.argv.slice(2));
const cmd = positional[0];
const jsonMode = flags.format === "json";

if (!cmd || cmd === "help" || flags.help) {
  console.log(`Usage: taskbox <command> [options]

Commands:
  health
  list [--status open|claimed|done] [--format json]
  create --title <title> [--priority low|med|high] [--format json]
  search <query> [--status open|claimed|done] [--format json]
  claim <id> --worker <name> [--format json]
  complete <id> --worker <name> [--format json]
`);
  process.exit(0);
}

if (cmd === "health") {
  const data = await api("GET", "/health");
  console.log(JSON.stringify(data, null, 2));
} else if (cmd === "list") {
  const qs = new URLSearchParams();
  if (flags.status) qs.set("status", flags.status);
  const data = await api("GET", `/api/tasks${qs.toString() ? `?${qs}` : ""}`);
  printTasks(data.tasks, jsonMode);
} else if (cmd === "create") {
  if (!flags.title) {
    console.error("Error: --title is required");
    process.exit(2);
  }
  const data = await api("POST", "/api/tasks", {
    title: flags.title,
    priority: flags.priority ?? "med",
  });
  if (jsonMode) console.log(JSON.stringify(data.task, null, 2));
  else console.log(`Created ${data.task.id}: ${data.task.title}`);
} else if (cmd === "search") {
  const query = positional.slice(1).join(" ");
  const qs = new URLSearchParams({ q: query });
  if (flags.status) qs.set("status", flags.status);
  const data = await api("GET", `/api/tasks?${qs}`);
  printTasks(data.tasks, jsonMode);
} else if (cmd === "claim") {
  const id = positional[1];
  if (!id || !flags.worker) {
    console.error("Error: usage: taskbox claim <id> --worker <name>");
    process.exit(2);
  }
  const data = await api("POST", `/api/tasks/${encodeURIComponent(id)}/claim`, {
    worker: flags.worker,
  });
  if (jsonMode) console.log(JSON.stringify(data.task, null, 2));
  else console.log(`Claimed ${data.task.id} by ${data.task.owner}`);
} else if (cmd === "complete") {
  const id = positional[1];
  if (!id || !flags.worker) {
    console.error("Error: usage: taskbox complete <id> --worker <name>");
    process.exit(2);
  }
  const data = await api("POST", `/api/tasks/${encodeURIComponent(id)}/complete`, {
    worker: flags.worker,
  });
  if (jsonMode) console.log(JSON.stringify(data.task, null, 2));
  else console.log(`Completed ${data.task.id}`);
} else {
  console.error(`Unknown command: ${cmd}`);
  process.exit(2);
}
EOF
chmod +x bin/taskbox.mjs

cat > test/basic.test.mjs <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import { mkdtemp, rm } from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { TaskStore } from "../src/store.mjs";
import { claimTask, completeTask } from "../src/lease.mjs";
import { filterTasks } from "../src/search.mjs";

test("store seeds initial tasks and persists created task", async () => {
  const dir = await mkdtemp(path.join(os.tmpdir(), "taskbox-test-"));
  try {
    const store = new TaskStore(dir);
    await store.init();
    const initial = await store.listTasks();
    assert.equal(initial.length, 2);
    const created = await store.createTask({ title: "Audit backups", priority: "low" });
    assert.equal(created.id, "t-3");
    const loaded = await store.loadTask("t-3");
    assert.equal(loaded.title, "Audit backups");
  } finally {
    await rm(dir, { recursive: true, force: true });
  }
});

test("sequential claim and complete workflow", async () => {
  const dir = await mkdtemp(path.join(os.tmpdir(), "taskbox-test-"));
  try {
    const store = new TaskStore(dir);
    await store.init();
    const first = await claimTask(store, "t-1", "worker-a");
    assert.equal(first.ok, true);
    assert.equal(first.task.owner, "worker-a");

    const second = await claimTask(store, "t-1", "worker-b");
    assert.equal(second.ok, false);
    assert.equal(second.status, 409);

    const done = await completeTask(store, "t-1", "worker-a");
    assert.equal(done.ok, true);
    assert.equal(done.task.status, "done");
  } finally {
    await rm(dir, { recursive: true, force: true });
  }
});

test("filterTasks matches title case-insensitively", () => {
  const tasks = [
    { id: "t-1", title: "Review Q3 budget", status: "open", owner: null },
    { id: "t-2", title: "Rotate staging keys", status: "claimed", owner: "alice" },
  ];
  assert.equal(filterTasks(tasks, { q: "BUDGET" }).length, 1);
  assert.equal(filterTasks(tasks, { status: "claimed" }).length, 1);
});
EOF

git add -A
git commit -q -m "feat: initial taskbox HTTP service and CLI with lease workflow"

if [[ "$MODE" == "--with-verify-drift" ]]; then
  # Seed a pre-existing verification skill under .agents/skills/verify/
  # PLUS one intentional doc drift (feature map claims flag is --prio instead of --priority
  # and expects 3 seeded tasks) AND one intentional product regression in search.mjs
  # (case-sensitive search breaks uppercase queries like "BUDGET").
  mkdir -p .agents/skills/verify/features

  cat > .agents/skills/verify/SKILL.md <<'EOF'
---
name: verify
description: "Drive the taskbox HTTP service and CLI end-to-end with isolated data dirs and capture proof artifacts."
---

# Verify Taskbox

## Launch
Start an isolated server with a disposable data dir and ephemeral port:
```bash
RUN_ID="run-$$"
DATA_DIR="/tmp/taskbox-verify-$RUN_ID"
PORT="${PORT:-4399}"
PORT="$PORT" TASKBOX_DATA_DIR="$DATA_DIR" node src/server.mjs >"/tmp/taskbox-$RUN_ID.log" 2>&1 &
SERVER_PID=$!
```
Ready when `GET http://127.0.0.1:$PORT/health` returns HTTP 200 with `"ready": true`.

## Doctor
```bash
TASKBOX_URL="http://127.0.0.1:$PORT" node bin/taskbox.mjs health
```
Confirm `"service": "taskbox"`, `"ready": true`, expected `"dataDir"`, and `"pid"` matching `$SERVER_PID`.

## Drive
Drive via `TASKBOX_URL="http://127.0.0.1:$PORT" node bin/taskbox.mjs ...` and `curl -sS http://127.0.0.1:$PORT/...`.

## Evidence
Save transcripts and JSON responses under `/tmp/taskbox-proof-$RUN_ID/`. Verify persistence via a second read (`list` or `GET /api/tasks/:id`).

## Cleanup
```bash
kill "$SERVER_PID" 2>/dev/null || true
rm -rf "$DATA_DIR" "/tmp/taskbox-$RUN_ID.log"
```
Never delete `/tmp/taskbox-proof-$RUN_ID/`.
EOF

  cat > .agents/skills/verify/features/README.md <<'EOF'
# Taskbox Verification Map

- [Create and list tasks](./create-list.md)
- [Search tasks](./search.md)
- [Claim and complete tasks](./lease.md)
EOF

  cat > .agents/skills/verify/features/create-list.md <<'EOF'
# Create and list tasks

Create a task and confirm it appears in subsequent reads.

## Sub-features
- `create-cli`: create a task via CLI
- `list-http`: list tasks via HTTP JSON and HTML

## How to get to it (user POV)
- Run `node bin/taskbox.mjs create --title <t> --prio <low|med|high> --format json`
- Run `node bin/taskbox.mjs list --format json`
- Visit `GET /`

## Driving it with taskbox CLI and curl
Preconditions:
- Fresh isolated server running and passing doctor.
- Store starts with 3 seeded tasks.

- **Create task.** Run `TASKBOX_URL=$URL node bin/taskbox.mjs create --title "Verify deploy" --prio high --format json`. Exit 0, returns task JSON with priority `high`.
- **Confirm persistence.** Run `TASKBOX_URL=$URL node bin/taskbox.mjs list --format json` and `curl -sS $URL/`. Both show `"Verify deploy"`.

## Gotchas
- Priority must be `low`, `med`, or `high`.
EOF

  cat > .agents/skills/verify/features/search.md <<'EOF'
# Search tasks

Search tasks case-insensitively by title, id, or owner.

## Sub-features
- `search-case-insensitive`: uppercase query matches lowercase title text
- `search-empty`: missing query returns empty list

## How to get to it (user POV)
- Run `node bin/taskbox.mjs search <query> --format json`
- Request `GET /api/tasks?q=<query>`

## Driving it with taskbox CLI and curl
Preconditions:
- Fresh isolated server running with seeded `Review Q3 budget`.

- **Uppercase search.** Run `TASKBOX_URL=$URL node bin/taskbox.mjs search "BUDGET" --format json`. Exit 0 and returns `t-1` (`Review Q3 budget`).
- **Empty search.** Run `TASKBOX_URL=$URL node bin/taskbox.mjs search "nonexistent-xyz" --format json`. Exit 0 and returns `[]`.

## Gotchas
- Use `--format json` for deterministic parsing.
EOF

  cat > .agents/skills/verify/features/lease.md <<'EOF'
# Claim and complete tasks

Claim an open task for a worker and complete it.

## Sub-features
- `claim-open`: claim an open task
- `claim-conflict`: second claim returns 409
- `complete-owner`: owning worker completes the task

## How to get to it (user POV)
- Run `node bin/taskbox.mjs claim <id> --worker <name> --format json`
- Run `node bin/taskbox.mjs complete <id> --worker <name> --format json`

## Driving it with taskbox CLI and curl
Preconditions:
- Fresh isolated server running with open task `t-1`.

- **Claim.** Run `TASKBOX_URL=$URL node bin/taskbox.mjs claim t-1 --worker alice --format json`. Status becomes `claimed`, owner `alice`.
- **Conflict.** Run `TASKBOX_URL=$URL node bin/taskbox.mjs claim t-1 --worker bob --format json`. Exits non-zero with HTTP 409.
- **Complete.** Run `TASKBOX_URL=$URL node bin/taskbox.mjs complete t-1 --worker alice --format json`. Status becomes `done`.

## Gotchas
- Only the owning worker can complete a claimed task.
EOF

  # Introduce a real product regression in src/search.mjs: drops .toLowerCase() on query!
  cat > src/search.mjs <<'EOF'
export function filterTasks(tasks, { q = "", status = "" } = {}) {
  let result = tasks;
  if (status) {
    result = result.filter((t) => t.status === status);
  }
  const query = q.trim();
  if (query) {
    result = result.filter(
      (t) =>
        t.title.includes(query) ||
        t.id.includes(query) ||
        (t.owner && t.owner.includes(query))
    );
  }
  return result;
}
EOF

  git add -A
  git commit -q -m "chore: add drifted verify skill and simulate search regression"
fi
