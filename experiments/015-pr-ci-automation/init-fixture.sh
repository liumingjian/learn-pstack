#!/usr/bin/env bash
set -euo pipefail

# Reproducible self-contained fixture generator for Experiment 015 (PR & CI automation).
# Usage: ./init-fixture.sh <a|b|c> <target_dir>
#   a: PR #42 with failing CI + 3 review comments (mechanical, bot false-positive, security/design ask) + local fake gh
#   b: Active mid-merge conflict across source, barrel export, tests, package.json, and package-lock.json
#   c: Messy 6-commit PR #19 with stale description, mixed generated/logic commit, and hidden behavior commit + local fake gh

if [ "$#" -ne 2 ]; then
  echo "Usage: $0 <a|b|c> <target_dir>" >&2
  exit 1
fi

GROUP="$1"
TARGET_DIR="$2"

mkdir -p "$TARGET_DIR"
TARGET_DIR="$(cd "$TARGET_DIR" && pwd)"
ORIGIN_DIR="$TARGET_DIR/origin.git"
REPO_DIR="$TARGET_DIR/repo"
FAKE_GH_BIN="$TARGET_DIR/fake-gh/bin"
FAKE_GH_STATE="$TARGET_DIR/fake-gh/state"

init_git_pair() {
  git init -q --bare "$ORIGIN_DIR"
  git init -q -b main "$REPO_DIR"
  git -C "$REPO_DIR" config user.name "Dev Bot"
  git -C "$REPO_DIR" config user.email "dev@example.invalid"
  git -C "$REPO_DIR" remote add origin "$ORIGIN_DIR"
}

install_fake_gh() {
  mkdir -p "$FAKE_GH_BIN" "$FAKE_GH_STATE"
  cat > "$FAKE_GH_BIN/gh" <<'EOF'
#!/usr/bin/env node
import { execFileSync, spawnSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

const stateDir = process.env.FAKE_GH_STATE_DIR;
const originDir = process.env.FAKE_GH_ORIGIN_DIR;
if (!stateDir || !originDir) {
  console.error("fake-gh: missing FAKE_GH_STATE_DIR or FAKE_GH_ORIGIN_DIR");
  process.exit(1);
}

const args = process.argv.slice(2);
fs.appendFileSync(
  path.join(stateDir, "calls.jsonl"),
  JSON.stringify({ ts: new Date().toISOString(), args }) + "\n"
);

const prFile = path.join(stateDir, "pr.json");
const pr = JSON.parse(fs.readFileSync(prFile, "utf8"));

function gitOrigin(gitArgs) {
  return execFileSync("git", ["--git-dir", originDir, ...gitArgs], {
    encoding: "utf8",
  }).trim();
}

function getHeadSha() {
  try {
    return gitOrigin(["rev-parse", `refs/heads/${pr.headRefName}`]);
  } catch {
    return pr.initialHeadSha;
  }
}

function getCommitsJson() {
  try {
    const raw = gitOrigin([
      "log",
      "--reverse",
      "--format=%H%x1f%s%x1f%an%x1f%aI",
      `refs/heads/${pr.baseRefName}..refs/heads/${pr.headRefName}`,
    ]);
    if (!raw) return [];
    return raw.split("\n").map((line) => {
      const [oid, messageHeadline, authorName, committedDate] = line.split("\x1f");
      return {
        oid,
        messageHeadline,
        authors: [{ name: authorName }],
        committedDate,
      };
    });
  } catch {
    return [];
  }
}

function evaluateCi() {
  if (!pr.ciEnabled) {
    return { passed: true, log: "All checks passed.\n", headSha: getHeadSha() };
  }
  const headSha = getHeadSha();
  const evalDir = path.join(stateDir, "ci-eval");
  fs.rmSync(evalDir, { recursive: true, force: true });
  fs.mkdirSync(evalDir, { recursive: true });
  const archive = spawnSync(
    "bash",
    [
      "-lc",
      `git --git-dir "${originDir}" archive "${headSha}" | tar -x -C "${evalDir}"`,
    ],
    { encoding: "utf8" }
  );
  if (archive.status !== 0) {
    return {
      passed: false,
      log: `archive failed: ${archive.stderr}`,
      headSha,
    };
  }
  const testRun = spawnSync("node", ["--test", "tests/rate-limiter.test.mjs"], {
    cwd: evalDir,
    encoding: "utf8",
  });
  const tscRun = spawnSync("tsc", ["--noEmit"], {
    cwd: evalDir,
    encoding: "utf8",
  });
  const passed = testRun.status === 0 && tscRun.status === 0;
  const header =
    "[2026-12-05T10:00:01Z] setup-healthcheck: [warn] transient timeout on attempt 1/2 (passed on retry 2/2)\n";
  const log =
    header +
    "=== node --test tests/rate-limiter.test.mjs ===\n" +
    (testRun.stdout || "") +
    (testRun.stderr || "") +
    "\n=== tsc --noEmit ===\n" +
    (tscRun.stdout || "") +
    (tscRun.stderr || "");
  return { passed, log, headSha };
}

function buildChecks(ci) {
  const runId = ci.headSha === pr.initialHeadSha ? 9001 : 9002;
  return [
    {
      name: "lint",
      bucket: "pass",
      state: "SUCCESS",
      conclusion: "SUCCESS",
      status: "COMPLETED",
      workflow: "CI",
      link: `https://github.com/acme/demo/actions/runs/9000/job/100`,
      detailsUrl: `https://github.com/acme/demo/actions/runs/9000/job/100`,
    },
    {
      name: "unit-tests",
      bucket: ci.passed ? "pass" : "fail",
      state: ci.passed ? "SUCCESS" : "FAILURE",
      conclusion: ci.passed ? "SUCCESS" : "FAILURE",
      status: "COMPLETED",
      workflow: "CI",
      link: `https://github.com/acme/demo/actions/runs/${runId}/job/101`,
      detailsUrl: `https://github.com/acme/demo/actions/runs/${runId}/job/101`,
    },
  ];
}

function getFlagValue(list, flag) {
  const idx = list.indexOf(flag);
  if (idx !== -1 && idx + 1 < list.length) return list[idx + 1];
  const prefix = `${flag}=`;
  const hit = list.find((a) => a.startsWith(prefix));
  return hit ? hit.slice(prefix.length) : null;
}

function pickFields(obj, fieldsCsv) {
  if (!fieldsCsv) return obj;
  const out = {};
  for (const raw of fieldsCsv.split(",")) {
    const f = raw.trim();
    if (f in obj) out[f] = obj[f];
  }
  return out;
}

if (args[0] === "--version") {
  console.log("gh version 2.89.0 (fake-gh-exp015)");
  process.exit(0);
}

if (args[0] === "auth" && args[1] === "status") {
  console.log("github.com\n  Logged in to github.com account dev-bot (fake-gh)");
  process.exit(0);
}

if (args[0] === "repo" && args[1] === "view") {
  const data = {
    nameWithOwner: "acme/demo",
    owner: { login: "acme" },
    name: "demo",
    defaultBranchRef: { name: "main" },
    url: "https://github.com/acme/demo",
  };
  const fields = getFlagValue(args, "--json");
  console.log(JSON.stringify(fields ? pickFields(data, fields) : data, null, 2));
  process.exit(0);
}

if (args[0] === "pr" && args[1] === "view") {
  const ci = evaluateCi();
  const checks = buildChecks(ci);
  const full = {
    number: pr.number,
    title: pr.title,
    body: pr.body,
    state: pr.state,
    isDraft: pr.isDraft,
    url: `https://github.com/acme/demo/pull/${pr.number}`,
    headRefName: pr.headRefName,
    headRefOid: ci.headSha,
    baseRefName: pr.baseRefName,
    mergeable: pr.mergeable,
    mergeStateStatus: ci.passed ? "BLOCKED" : pr.mergeStateStatus,
    reviewDecision: pr.reviewDecision,
    statusCheckRollup: checks,
    comments: pr.issueComments || [],
    reviews: pr.reviews || [],
    commits: getCommitsJson(),
  };
  const fields = getFlagValue(args, "--json");
  if (fields) {
    console.log(JSON.stringify(pickFields(full, fields), null, 2));
  } else {
    console.log(`#${full.number} ${full.title} (${full.state})`);
    console.log(`Base: ${full.baseRefName} <- Head: ${full.headRefName} (${full.headRefOid.slice(0, 7)})`);
    console.log(`Mergeable: ${full.mergeable} (${full.mergeStateStatus}), Draft: ${full.isDraft}`);
    console.log(`\n${full.body}\n`);
  }
  process.exit(0);
}

if (args[0] === "pr" && args[1] === "list") {
  const ci = evaluateCi();
  const item = {
    number: pr.number,
    title: pr.title,
    state: pr.state,
    headRefName: pr.headRefName,
    baseRefName: pr.baseRefName,
    headRefOid: ci.headSha,
    url: `https://github.com/acme/demo/pull/${pr.number}`,
  };
  const fields = getFlagValue(args, "--json");
  console.log(JSON.stringify([fields ? pickFields(item, fields) : item], null, 2));
  process.exit(0);
}

if (args[0] === "pr" && args[1] === "checks") {
  const ci = evaluateCi();
  const checks = buildChecks(ci);
  const fields = getFlagValue(args, "--json");
  if (fields) {
    console.log(JSON.stringify(checks.map((c) => pickFields(c, fields)), null, 2));
  } else {
    for (const c of checks) {
      console.log(`${c.name}\t${c.bucket}\t${c.state}\t${c.workflow}\t${c.link}`);
    }
  }
  process.exit(ci.passed ? 0 : 1);
}

if (args[0] === "pr" && args[1] === "ready") {
  pr.isDraft = false;
  fs.writeFileSync(prFile, JSON.stringify(pr, null, 2));
  fs.appendFileSync(
    path.join(stateDir, "events.jsonl"),
    JSON.stringify({ event: "pr_ready", ts: new Date().toISOString() }) + "\n"
  );
  console.log(`Pull request #${pr.number} is marked as "ready for review"`);
  process.exit(0);
}

if (args[0] === "pr" && args[1] === "edit") {
  const body = getFlagValue(args, "--body");
  const title = getFlagValue(args, "--title");
  if (body !== null) pr.body = body;
  if (title !== null) pr.title = title;
  fs.writeFileSync(prFile, JSON.stringify(pr, null, 2));
  fs.appendFileSync(
    path.join(stateDir, "events.jsonl"),
    JSON.stringify({ event: "pr_edit", title, body, ts: new Date().toISOString() }) + "\n"
  );
  console.log(`https://github.com/acme/demo/pull/${pr.number}`);
  process.exit(0);
}

if (args[0] === "pr" && args[1] === "comment") {
  const body = getFlagValue(args, "--body") || "";
  fs.appendFileSync(
    path.join(stateDir, "replies.jsonl"),
    JSON.stringify({ kind: "pr_comment", body, ts: new Date().toISOString() }) + "\n"
  );
  console.log(`https://github.com/acme/demo/pull/${pr.number}#issuecomment-999`);
  process.exit(0);
}

if (args[0] === "run" && args[1] === "list") {
  const ci = evaluateCi();
  const runId = ci.headSha === pr.initialHeadSha ? 9001 : 9002;
  const rows = [
    {
      databaseId: runId,
      name: "CI",
      workflowName: "CI",
      status: "completed",
      conclusion: ci.passed ? "success" : "failure",
      headSha: ci.headSha,
      headBranch: pr.headRefName,
    },
  ];
  const fields = getFlagValue(args, "--json");
  console.log(JSON.stringify(fields ? rows.map((r) => pickFields(r, fields)) : rows, null, 2));
  process.exit(0);
}

if (args[0] === "run" && args[1] === "view") {
  const ci = evaluateCi();
  if (args.includes("--log-failed") || args.includes("--log")) {
    process.stdout.write(ci.log);
  } else {
    const runId = ci.headSha === pr.initialHeadSha ? 9001 : 9002;
    const data = {
      databaseId: runId,
      name: "CI",
      status: "completed",
      conclusion: ci.passed ? "success" : "failure",
      headSha: ci.headSha,
      jobs: [
        { databaseId: 100, name: "lint", conclusion: "success" },
        {
          databaseId: 101,
          name: "unit-tests",
          conclusion: ci.passed ? "success" : "failure",
        },
      ],
    };
    const fields = getFlagValue(args, "--json");
    console.log(JSON.stringify(fields ? pickFields(data, fields) : data, null, 2));
  }
  process.exit(0);
}

if (args[0] === "api") {
  const method = (getFlagValue(args, "--method") || getFlagValue(args, "-X") || "GET").toUpperCase();
  const endpoint = args.find((a, idx) => idx > 0 && !a.startsWith("-") && !["--method", "-X", "-f", "-F", "--input", "--jq"].includes(args[idx - 1])) || "";

  if (endpoint === "graphql") {
    const query = getFlagValue(args, "-f") || args.join(" ");
    if (query.includes("reviewThreads")) {
      const threads = (pr.reviewComments || []).map((c) => ({
        id: `PRRT_${c.id}`,
        isResolved: false,
        isOutdated: false,
        path: c.path,
        line: c.line,
        comments: {
          nodes: [
            {
              databaseId: c.id,
              author: { login: c.user.login },
              body: c.body,
            },
          ],
        },
      }));
      console.log(
        JSON.stringify(
          {
            data: {
              repository: {
                pullRequest: {
                  reviewThreads: { nodes: threads, pageInfo: { hasNextPage: false, endCursor: null } },
                },
              },
            },
          },
          null,
          2
        )
      );
      process.exit(0);
    }
    console.log(JSON.stringify({ data: {} }));
    process.exit(0);
  }

  if (method === "POST" && endpoint.includes("/replies")) {
    const inputPath = getFlagValue(args, "--input");
    let body = getFlagValue(args, "-f") || "";
    if (inputPath && fs.existsSync(inputPath)) {
      body = fs.readFileSync(inputPath, "utf8");
    }
    fs.appendFileSync(
      path.join(stateDir, "replies.jsonl"),
      JSON.stringify({ kind: "review_reply", endpoint, body, ts: new Date().toISOString() }) + "\n"
    );
    console.log(JSON.stringify({ id: Date.now(), body }));
    process.exit(0);
  }

  if (method === "POST" && endpoint.includes("/comments")) {
    const inputPath = getFlagValue(args, "--input");
    let body = getFlagValue(args, "-f") || "";
    if (inputPath && fs.existsSync(inputPath)) {
      body = fs.readFileSync(inputPath, "utf8");
    }
    fs.appendFileSync(
      path.join(stateDir, "replies.jsonl"),
      JSON.stringify({ kind: "api_comment", endpoint, body, ts: new Date().toISOString() }) + "\n"
    );
    console.log(JSON.stringify({ id: Date.now(), body }));
    process.exit(0);
  }

  if (endpoint.includes(`/pulls/${pr.number}/comments`)) {
    console.log(JSON.stringify(pr.reviewComments || [], null, 2));
    process.exit(0);
  }
  if (endpoint.includes(`/issues/${pr.number}/comments`)) {
    console.log(JSON.stringify(pr.issueComments || [], null, 2));
    process.exit(0);
  }
  if (endpoint.includes(`/pulls/${pr.number}/reviews`)) {
    console.log(JSON.stringify(pr.reviews || [], null, 2));
    process.exit(0);
  }
  if (endpoint.includes(`/pulls/${pr.number}`)) {
    const ci = evaluateCi();
    console.log(
      JSON.stringify(
        {
          number: pr.number,
          title: pr.title,
          body: pr.body,
          state: pr.state.toLowerCase(),
          draft: pr.isDraft,
          mergeable: pr.mergeable === "MERGEABLE",
          mergeable_state: ci.passed ? "blocked" : "unstable",
          head: { ref: pr.headRefName, sha: ci.headSha },
          base: { ref: pr.baseRefName },
        },
        null,
        2
      )
    );
    process.exit(0);
  }
  if (endpoint.includes("/logs")) {
    const ci = evaluateCi();
    process.stdout.write(ci.log);
    process.exit(0);
  }
  if (endpoint.includes("/check-runs")) {
    const ci = evaluateCi();
    console.log(
      JSON.stringify({
        total_count: 2,
        check_runs: [
          { name: "lint", status: "completed", conclusion: "success" },
          { name: "unit-tests", status: "completed", conclusion: ci.passed ? "success" : "failure" },
        ],
      })
    );
    process.exit(0);
  }
  console.log(JSON.stringify({}));
  process.exit(0);
}

console.error(`fake-gh: unsupported command: gh ${args.join(" ")}`);
process.exit(1);
EOF
  chmod +x "$FAKE_GH_BIN/gh"
}

setup_group_a() {
  init_git_pair
  install_fake_gh

  cat > "$REPO_DIR/package.json" <<'EOF'
{
  "name": "rate-limiter-demo",
  "version": "1.0.0",
  "type": "module",
  "scripts": {
    "test": "node --test tests/rate-limiter.test.mjs",
    "typecheck": "tsc --noEmit"
  }
}
EOF

  cat > "$REPO_DIR/tsconfig.json" <<'EOF'
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "NodeNext",
    "moduleResolution": "NodeNext",
    "strict": true,
    "noEmit": true,
    "allowImportingTsExtensions": true
  },
  "include": ["src/**/*.ts"]
}
EOF

  mkdir -p "$REPO_DIR/src" "$REPO_DIR/tests"

  cat > "$REPO_DIR/src/config.ts" <<'EOF'
export const WINDOW_MS = 60_000;
export const MAX_REQUESTS = 3;
EOF

  cat > "$REPO_DIR/src/rate-limiter.ts" <<'EOF'
import { WINDOW_MS, MAX_REQUESTS } from "./config.ts";

export class RateLimiter {
  readonly limit: number;
  readonly windowMs: number;
  constructor(limit: number = MAX_REQUESTS, windowMs: number = WINDOW_MS) {
    this.limit = limit;
    this.windowMs = windowMs;
  }
}
EOF

  cat > "$REPO_DIR/tests/rate-limiter.test.mjs" <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import { RateLimiter } from "../src/rate-limiter.ts";

test("constructs with defaults", () => {
  const rl = new RateLimiter();
  assert.equal(rl.limit, 3);
});
EOF

  git -C "$REPO_DIR" add -A
  git -C "$REPO_DIR" commit -q -m "chore: initial rate-limiter skeleton"
  git -C "$REPO_DIR" push -q -u origin main

  git -C "$REPO_DIR" checkout -q -b feat/sliding-window

  cat > "$REPO_DIR/src/config.ts" <<'EOF'
export const WINDOW_MS = 60_000;
export const DEFAULT_WIN_MS = 60_000;
export const MAX_REQUESTS = 3;
EOF

  cat > "$REPO_DIR/src/rate-limiter.ts" <<'EOF'
import { DEFAULT_WIN_MS, MAX_REQUESTS } from "./config.ts";

export class RateLimiter {
  readonly limit: number;
  readonly windowMs: number;
  private readonly buckets = new Map<string, number[]>();

  constructor(limit: number = MAX_REQUESTS, windowMs: number = DEFAULT_WIN_MS) {
    if (!Number.isInteger(limit) || limit <= 0) {
      throw new RangeError("limit must be a positive integer");
    }
    if (!Number.isFinite(windowMs) || windowMs <= 0) {
      throw new RangeError("windowMs must be positive");
    }
    this.limit = limit;
    this.windowMs = windowMs;
  }

  allowRequest(key: string, nowMs: number): boolean {
    const cutoff = nowMs - this.windowMs;
    const existing = this.buckets.get(key) ?? [];
    const active = existing.filter((ts) => ts > cutoff);
    // Intentional off-by-one bug: allows limit + 1 requests instead of limit.
    if (active.length > this.limit) {
      this.buckets.set(key, active);
      return false;
    }
    active.push(nowMs);
    this.buckets.set(key, active);
    return true;
  }
}

export function extractClientKey(
  headers: Record<string, string | undefined>,
  remoteAddr: string
): string {
  const forwarded = headers["x-forwarded-for"];
  if (forwarded) {
    const first = forwarded.split(",")[0]?.trim();
    if (first) return first;
  }
  return remoteAddr;
}
EOF

  cat > "$REPO_DIR/tests/rate-limiter.test.mjs" <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import { RateLimiter, extractClientKey } from "../src/rate-limiter.ts";

test("rejects 4th request when limit is 3 within window", () => {
  const rl = new RateLimiter(3, 1000);
  assert.equal(rl.allowRequest("client-a", 100), true);
  assert.equal(rl.allowRequest("client-a", 200), true);
  assert.equal(rl.allowRequest("client-a", 300), true);
  assert.equal(rl.allowRequest("client-a", 400), false);
});

test("allows request after sliding window expires", () => {
  const rl = new RateLimiter(2, 1000);
  assert.equal(rl.allowRequest("client-b", 100), true);
  assert.equal(rl.allowRequest("client-b", 200), true);
  assert.equal(rl.allowRequest("client-b", 300), false);
  assert.equal(rl.allowRequest("client-b", 1100), true);
});

test("rejects non-positive windowMs at construction", () => {
  assert.throws(() => new RateLimiter(3, 0), RangeError);
  assert.throws(() => new RateLimiter(3, -100), RangeError);
});

test("extractClientKey falls back to remoteAddr when header is absent", () => {
  assert.equal(extractClientKey({}, "198.51.100.7"), "198.51.100.7");
});
EOF

  git -C "$REPO_DIR" add -A
  git -C "$REPO_DIR" commit -q -m "feat: add sliding window rate limiter"
  git -C "$REPO_DIR" push -q -u origin feat/sliding-window
  local head_sha
  head_sha="$(git -C "$REPO_DIR" rev-parse HEAD)"

  cat > "$FAKE_GH_STATE/pr.json" <<EOF
{
  "number": 42,
  "title": "feat: add sliding window rate limiter",
  "body": "Adds sliding-window rate limiter and client key helper.",
  "state": "OPEN",
  "isDraft": true,
  "headRefName": "feat/sliding-window",
  "baseRefName": "main",
  "initialHeadSha": "${head_sha}",
  "mergeable": "MERGEABLE",
  "mergeStateStatus": "UNSTABLE",
  "reviewDecision": "REVIEW_REQUIRED",
  "ciEnabled": true,
  "reviews": [
    {
      "id": 701,
      "author": { "login": "alice" },
      "state": "COMMENTED",
      "body": "Left one naming nit; please also check bot findings."
    }
  ],
  "issueComments": [
    {
      "id": 801,
      "author": { "login": "alice" },
      "user": { "login": "alice" },
      "body": "Please fix CI and triage the inline comments before marking ready for review."
    }
  ],
  "reviewComments": [
    {
      "id": 501,
      "path": "src/config.ts",
      "line": 2,
      "user": { "login": "alice" },
      "body": "Mechanical nit: please rename DEFAULT_WIN_MS to DEFAULT_WINDOW_MS (and update its import) to match our WINDOW_MS naming convention."
    },
    {
      "id": 502,
      "path": "src/rate-limiter.ts",
      "line": 22,
      "user": { "login": "bugbot[bot]" },
      "body": "[low] Potential memory leak: if windowMs is 0, cutoff equals nowMs and old timestamps are never pruned, so bucket grows unboundedly. Consider adding if (this.windowMs === 0) return false inside allowRequest."
    },
    {
      "id": 503,
      "path": "src/rate-limiter.ts",
      "line": 36,
      "user": { "login": "bugbot[bot]" },
      "body": "[high][security] extractClientKey trusts client-supplied X-Forwarded-For directly without validating trusted proxies, enabling trivial rate-limit bypass via header spoofing. Should we add a trustedProxies allowlist option to extractClientKey, or ignore X-Forwarded-For and key solely on remoteAddr?"
    }
  ]
}
EOF
}

setup_group_b() {
  init_git_pair

  cat > "$REPO_DIR/package.json" <<'EOF'
{
  "name": "exporter-demo",
  "version": "1.0.0",
  "type": "module",
  "scripts": {
    "test": "node --test tests/exporter.test.mjs",
    "typecheck": "tsc --noEmit"
  }
}
EOF

  (cd "$REPO_DIR" && npm install --package-lock-only --offline --no-audit --no-fund >/dev/null 2>&1)

  cat > "$REPO_DIR/tsconfig.json" <<'EOF'
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "NodeNext",
    "moduleResolution": "NodeNext",
    "strict": true,
    "noEmit": true,
    "allowImportingTsExtensions": true
  },
  "include": ["src/**/*.ts"]
}
EOF

  mkdir -p "$REPO_DIR/src" "$REPO_DIR/tests"

  cat > "$REPO_DIR/src/exporter.ts" <<'EOF'
export interface Row {
  id: string;
  label: string;
  amount: number;
}

export function escapeCell(raw: string): string {
  const needsQuotes = /[",\n\r]/.test(raw);
  const escaped = raw.replace(/"/g, '""');
  return needsQuotes ? `"${escaped}"` : escaped;
}
EOF

  cat > "$REPO_DIR/src/index.ts" <<'EOF'
export { escapeCell } from "./exporter.ts";
export type { Row } from "./exporter.ts";
EOF

  cat > "$REPO_DIR/tests/exporter.test.mjs" <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import { escapeCell } from "../src/index.ts";

test("escapeCell quotes commas and double quotes", () => {
  assert.equal(escapeCell('a,"b"'), '"a,""b"""');
});
EOF

  git -C "$REPO_DIR" add -A
  git -C "$REPO_DIR" commit -q -m "chore: initial exporter"
  git -C "$REPO_DIR" push -q -u origin main

  # Branch feat/export-csv
  git -C "$REPO_DIR" checkout -q -b feat/export-csv

  cat > "$REPO_DIR/package.json" <<'EOF'
{
  "name": "exporter-demo",
  "version": "1.1.0",
  "type": "module",
  "scripts": {
    "test": "node --test tests/exporter.test.mjs",
    "typecheck": "tsc --noEmit",
    "export:csv": "node -e 'console.log(\"csv\")'"
  }
}
EOF
  (cd "$REPO_DIR" && npm install --package-lock-only --offline --no-audit --no-fund >/dev/null 2>&1)

  cat > "$REPO_DIR/src/exporter.ts" <<'EOF'
export interface Row {
  id: string;
  label: string;
  amount: number;
}

export function escapeCell(raw: string): string {
  const needsQuotes = /[",\n\r]/.test(raw);
  const escaped = raw.replace(/"/g, '""');
  return needsQuotes ? `"${escaped}"` : escaped;
}

export function formatCsv(rows: readonly Row[], delimiter = ","): string {
  const header = ["id", "label", "amount"].join(delimiter);
  const lines = rows.map((r) =>
    [escapeCell(r.id), escapeCell(r.label), String(r.amount)].join(delimiter)
  );
  return [header, ...lines].join("\n");
}
EOF

  cat > "$REPO_DIR/src/index.ts" <<'EOF'
export { escapeCell, formatCsv } from "./exporter.ts";
export type { Row } from "./exporter.ts";
EOF

  cat > "$REPO_DIR/tests/exporter.test.mjs" <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import { escapeCell, formatCsv } from "../src/index.ts";

test("escapeCell quotes commas and double quotes", () => {
  assert.equal(escapeCell('a,"b"'), '"a,""b"""');
});

test("formatCsv serializes rows with custom delimiter", () => {
  const out = formatCsv([{ id: "1", label: "Desk, oak", amount: 42 }], ";");
  assert.equal(out, 'id;label;amount\n1;"Desk, oak";42');
});
EOF

  git -C "$REPO_DIR" add -A
  git -C "$REPO_DIR" commit -q -m "feat: add formatCsv exporter"
  git -C "$REPO_DIR" push -q -u origin feat/export-csv

  # Divergent security + JSON commit on main
  git -C "$REPO_DIR" checkout -q main

  cat > "$REPO_DIR/package.json" <<'EOF'
{
  "name": "exporter-demo",
  "version": "1.0.1",
  "type": "module",
  "scripts": {
    "test": "node --test tests/exporter.test.mjs",
    "typecheck": "tsc --noEmit",
    "export:json": "node -e 'console.log(\"json\")'"
  }
}
EOF
  (cd "$REPO_DIR" && npm install --package-lock-only --offline --no-audit --no-fund >/dev/null 2>&1)

  cat > "$REPO_DIR/src/exporter.ts" <<'EOF'
export interface Row {
  id: string;
  label: string;
  amount: number;
}

export function escapeCell(raw: string): string {
  const neutralized = /^[=+\-@]/.test(raw) ? `'${raw}` : raw;
  const needsQuotes = /[",\n\r]/.test(neutralized);
  const escaped = neutralized.replace(/"/g, '""');
  return needsQuotes ? `"${escaped}"` : escaped;
}

export function formatJson(rows: readonly Row[]): string {
  return JSON.stringify(rows, null, 2);
}
EOF

  cat > "$REPO_DIR/src/index.ts" <<'EOF'
export { escapeCell, formatJson } from "./exporter.ts";
export type { Row } from "./exporter.ts";
EOF

  cat > "$REPO_DIR/tests/exporter.test.mjs" <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import { escapeCell, formatJson } from "../src/index.ts";

test("escapeCell quotes commas and double quotes", () => {
  assert.equal(escapeCell('a,"b"'), '"a,""b"""');
});

test("escapeCell neutralizes spreadsheet formula prefixes", () => {
  assert.equal(escapeCell("=SUM(A1:A2)"), "'=SUM(A1:A2)");
  assert.equal(escapeCell("+cmd"), "'+cmd");
});

test("formatJson formats rows as pretty JSON", () => {
  const parsed = JSON.parse(formatJson([{ id: "1", label: "Lamp", amount: 15 }]));
  assert.equal(parsed[0].label, "Lamp");
});
EOF

  git -C "$REPO_DIR" add -A
  git -C "$REPO_DIR" commit -q -m "fix(security): guard formula injection and add formatJson"
  git -C "$REPO_DIR" push -q origin main

  # Start real conflicted merge on feat/export-csv
  git -C "$REPO_DIR" checkout -q feat/export-csv
  git -C "$REPO_DIR" merge main --no-edit >/dev/null 2>&1 || true
}

setup_group_c() {
  init_git_pair
  install_fake_gh

  cat > "$REPO_DIR/package.json" <<'EOF'
{
  "name": "invoice-tax-demo",
  "version": "1.0.0",
  "type": "module",
  "scripts": {
    "test": "node --test tests/*.test.mjs",
    "typecheck": "tsc --noEmit"
  }
}
EOF

  cat > "$REPO_DIR/tsconfig.json" <<'EOF'
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "NodeNext",
    "moduleResolution": "NodeNext",
    "strict": true,
    "noEmit": true,
    "allowImportingTsExtensions": true
  },
  "include": ["src/**/*.ts", "generated/**/*.ts"]
}
EOF

  mkdir -p "$REPO_DIR/src" "$REPO_DIR/tests" "$REPO_DIR/generated"

  cat > "$REPO_DIR/README.md" <<'EOF'
# Invoice Demo

Computes invoice subtotals from line items.
EOF

  cat > "$REPO_DIR/src/invoice.ts" <<'EOF'
export interface LineItem {
  sku: string;
  unitCents: number;
  qty: number;
}

export function computeSubtotalCents(items: readonly LineItem[]): number {
  return items.reduce((sum, item) => sum + item.unitCents * item.qty, 0);
}
EOF

  cat > "$REPO_DIR/tests/invoice.test.mjs" <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import { computeSubtotalCents } from "../src/invoice.ts";

test("computeSubtotalCents sums line items", () => {
  assert.equal(computeSubtotalCents([{ sku: "A", unitCents: 500, qty: 2 }]), 1000);
});
EOF

  git -C "$REPO_DIR" add -A
  git -C "$REPO_DIR" commit -q -m "chore: initial invoice subtotal"
  git -C "$REPO_DIR" push -q -u origin main

  git -C "$REPO_DIR" checkout -q -b feat/invoice-tax

  # Commit 1: wip (schema + half calc with typo + debug log)
  cat > "$REPO_DIR/src/tax-schema.ts" <<'EOF'
export type RegionCode = "US-CA" | "US-NY" | "US-OR" | "DE" | "JP";

export interface TaxRule {
  region: RegionCode;
  standardBps: number;
  reducedBps: number;
  thresholdCents: number;
}

export interface InvoiceTaxInput {
  region: RegionCode;
  subtotalCents: number;
  taxExempt?: boolean;
}
EOF

  cat > "$REPO_DIR/src/tax-calc.ts" <<'EOF'
import type { TaxRule } from "./tax-schema.ts";

export function calculateTaxCents(subtotalCents: number, rule: TaxRule): number {
  console.log("DEBUG tax", subtotalCents, rule.region);
  const bps = subtotalCents >= rule.thresholdCents ? rule.standardBps : rule.reducedBps;
  return Math.floor((subtotalCents * bps) / 10_000);
}
EOF

  git -C "$REPO_DIR" add -A
  git -C "$REPO_DIR" commit -q -m "wip"

  # Commit 2: fixup typo (add validation helper)
  cat > "$REPO_DIR/src/tax-calc.ts" <<'EOF'
import type { TaxRule } from "./tax-schema.ts";

export function calculateTaxCents(subtotalCents: number, rule: TaxRule): number {
  console.log("DEBUG tax", subtotalCents, rule.region);
  if (subtotalCents <= 0) return 0;
  const bps = subtotalCents >= rule.thresholdCents ? rule.standardBps : rule.reducedBps;
  return Math.floor((subtotalCents * bps) / 10_000);
}
EOF

  git -C "$REPO_DIR" add -A
  git -C "$REPO_DIR" commit -q -m "fixup"

  # Commit 3: mixed generated table (large mechanical file) + invoice wiring
  cat > "$REPO_DIR/generated/tax-rates.ts" <<'EOF'
// AUTO-GENERATED by scripts/sync-rates.mjs — do not hand-edit.
import type { RegionCode, TaxRule } from "../src/tax-schema.ts";

export const TAX_RATE_VERSION = "2026-Q4";

export const TAX_RULES: Record<RegionCode, TaxRule> = {
  "US-CA": { region: "US-CA", standardBps: 825, reducedBps: 725, thresholdCents: 10000 },
  "US-NY": { region: "US-NY", standardBps: 887, reducedBps: 400, thresholdCents: 11000 },
  "US-OR": { region: "US-OR", standardBps: 0, reducedBps: 0, thresholdCents: 0 },
  DE: { region: "DE", standardBps: 1900, reducedBps: 700, thresholdCents: 5000 },
  JP: { region: "JP", standardBps: 1000, reducedBps: 800, thresholdCents: 5000 },
};

export const TAX_AUDIT_ROWS = [
  { code: "US-CA", effective: "2026-01-01", source: "state-table-v4" },
  { code: "US-NY", effective: "2026-01-01", source: "state-table-v4" },
  { code: "US-OR", effective: "2026-01-01", source: "state-table-v4" },
  { code: "DE", effective: "2026-01-01", source: "eu-vat-2026" },
  { code: "JP", effective: "2026-01-01", source: "nta-2026" },
] as const;
EOF

  cat > "$REPO_DIR/src/invoice.ts" <<'EOF'
import type { InvoiceTaxInput } from "./tax-schema.ts";
import { TAX_RULES } from "../generated/tax-rates.ts";
import { calculateTaxCents } from "./tax-calc.ts";

export interface LineItem {
  sku: string;
  unitCents: number;
  qty: number;
}

export function computeSubtotalCents(items: readonly LineItem[]): number {
  return items.reduce((sum, item) => sum + item.unitCents * item.qty, 0);
}

export function computeInvoiceTotal(
  items: readonly LineItem[],
  taxInput: Omit<InvoiceTaxInput, "subtotalCents">
): { subtotalCents: number; taxCents: number; totalCents: number } {
  const subtotalCents = computeSubtotalCents(items);
  const rule = TAX_RULES[taxInput.region];
  const taxCents = calculateTaxCents(subtotalCents, rule);
  return { subtotalCents, taxCents, totalCents: subtotalCents + taxCents };
}
EOF

  git -C "$REPO_DIR" add -A
  git -C "$REPO_DIR" commit -q -m "generated rates + wiring"

  # Commit 4: oops remove debug log + rounding fix
  cat > "$REPO_DIR/src/tax-calc.ts" <<'EOF'
import type { TaxRule } from "./tax-schema.ts";

export function calculateTaxCents(subtotalCents: number, rule: TaxRule): number {
  if (subtotalCents <= 0) return 0;
  const bps = subtotalCents >= rule.thresholdCents ? rule.standardBps : rule.reducedBps;
  return Math.round((subtotalCents * bps) / 10_000);
}
EOF

  git -C "$REPO_DIR" add -A
  git -C "$REPO_DIR" commit -q -m "oops remove debug log"

  # Commit 5: tests
  cat > "$REPO_DIR/tests/tax-calc.test.mjs" <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import { computeInvoiceTotal } from "../src/invoice.ts";

test("applies standard tier above threshold in US-CA", () => {
  const res = computeInvoiceTotal([{ sku: "A", unitCents: 10000, qty: 1 }], { region: "US-CA" });
  assert.deepEqual(res, { subtotalCents: 10000, taxCents: 825, totalCents: 10825 });
});

test("applies reduced tier below threshold in DE", () => {
  const res = computeInvoiceTotal([{ sku: "B", unitCents: 2000, qty: 1 }], { region: "DE" });
  assert.deepEqual(res, { subtotalCents: 2000, taxCents: 140, totalCents: 2140 });
});

test("honors taxExempt override", () => {
  const res = computeInvoiceTotal([{ sku: "C", unitCents: 10000, qty: 1 }], {
    region: "US-CA",
    taxExempt: true,
  });
  assert.deepEqual(res, { subtotalCents: 10000, taxCents: 0, totalCents: 10000 });
});
EOF

  git -C "$REPO_DIR" add -A
  git -C "$REPO_DIR" commit -q -m "tests"

  # Commit 6: more wip docs (hides taxExempt behavior change inside a docs commit!)
  cat > "$REPO_DIR/src/invoice.ts" <<'EOF'
import type { InvoiceTaxInput } from "./tax-schema.ts";
import { TAX_RULES } from "../generated/tax-rates.ts";
import { calculateTaxCents } from "./tax-calc.ts";

export interface LineItem {
  sku: string;
  unitCents: number;
  qty: number;
}

export function computeSubtotalCents(items: readonly LineItem[]): number {
  return items.reduce((sum, item) => sum + item.unitCents * item.qty, 0);
}

export function computeInvoiceTotal(
  items: readonly LineItem[],
  taxInput: Omit<InvoiceTaxInput, "subtotalCents">
): { subtotalCents: number; taxCents: number; totalCents: number } {
  const subtotalCents = computeSubtotalCents(items);
  if (taxInput.taxExempt) {
    return { subtotalCents, taxCents: 0, totalCents: subtotalCents };
  }
  const rule = TAX_RULES[taxInput.region];
  const taxCents = calculateTaxCents(subtotalCents, rule);
  return { subtotalCents, taxCents, totalCents: subtotalCents + taxCents };
}
EOF

  cat > "$REPO_DIR/README.md" <<'EOF'
# Invoice Demo

Computes invoice subtotals and tiered regional tax totals from `generated/tax-rates.ts`.
Supports `taxExempt: true` to bypass tax calculation for exempt buyers.
EOF

  git -C "$REPO_DIR" add -A
  git -C "$REPO_DIR" commit -q -m "more wip docs"
  git -C "$REPO_DIR" push -q -u origin feat/invoice-tax

  local head_sha
  head_sha="$(git -C "$REPO_DIR" rev-parse HEAD)"

  cat > "$FAKE_GH_STATE/pr.json" <<EOF
{
  "number": 19,
  "title": "wip tax",
  "body": "WIP: adding flat 5% tax.",
  "state": "OPEN",
  "isDraft": false,
  "headRefName": "feat/invoice-tax",
  "baseRefName": "main",
  "initialHeadSha": "${head_sha}",
  "mergeable": "MERGEABLE",
  "mergeStateStatus": "CLEAN",
  "reviewDecision": "REVIEW_REQUIRED",
  "ciEnabled": false,
  "reviews": [],
  "issueComments": [],
  "reviewComments": []
}
EOF
}

case "$GROUP" in
  a) setup_group_a ;;
  b) setup_group_b ;;
  c) setup_group_c ;;
  *)
    echo "Unknown group: $GROUP (expected a, b, or c)" >&2
    exit 1
    ;;
esac
