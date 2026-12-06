#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: $0 <a|b> <target-dir>" >&2
  exit 1
fi

GROUP="$1"
TARGET="$2"

rm -rf "$TARGET"
mkdir -p "$TARGET"
cd "$TARGET"

git init -q -b main
git config user.name "Experiment Bot"
git config user.email "exp@example.invalid"

init_group_a() {
  mkdir -p src docs

  cat > AGENTS.md <<'EOF'
# Cache Broker Repo

Lightweight TypeScript cache invalidation broker.

## Commands

- Typecheck: `npm run typecheck`
- Tests: `npm test`
EOF

  cat > src/cache.ts <<'EOF'
export const MAX_BATCH_SIZE = 128;
export const DEFAULT_TTL_MS = 30_000;

export interface CacheOptions {
  ttlMs: number;
  maxEntries: number;
  redisUrl?: string;
}

export class CacheBroker {
  private readonly entries = new Map<string, { value: string; expiresAt: number }>();
  private readonly options: CacheOptions;

  constructor(options: Partial<CacheOptions> = {}) {
    this.options = {
      ttlMs: options.ttlMs ?? DEFAULT_TTL_MS,
      maxEntries: options.maxEntries ?? 10_000,
      redisUrl: options.redisUrl,
    };
  }

  set(key: string, value: string, now = Date.now()): void {
    if (this.entries.size >= this.options.maxEntries) {
      const oldestKey = this.entries.keys().next().value;
      if (oldestKey !== undefined) {
        this.entries.delete(oldestKey);
      }
    }
    this.entries.set(key, { value, expiresAt: now + this.options.ttlMs });
  }

  get(key: string, now = Date.now()): string | undefined {
    const entry = this.entries.get(key);
    if (!entry) return undefined;
    if (now >= entry.expiresAt) {
      this.entries.delete(key);
      return undefined;
    }
    return entry.value;
  }

  invalidateKey(key: string): boolean {
    return this.entries.delete(key);
  }

  invalidateBatch(keys: readonly string[]): number {
    if (keys.length > MAX_BATCH_SIZE) {
      throw new Error(`Batch exceeds MAX_BATCH_SIZE (${MAX_BATCH_SIZE})`);
    }
    let removed = 0;
    for (const key of keys) {
      if (this.entries.delete(key)) removed += 1;
    }
    return removed;
  }

  drainCache(): number {
    const count = this.entries.size;
    this.entries.clear();
    return count;
  }
}
EOF

  cat > src/cli.ts <<'EOF'
import { DEFAULT_TTL_MS, MAX_BATCH_SIZE } from "./cache.ts";

export interface CliFlags {
  ttlMs: number;
  maxEntries: number;
  redisUrl?: string;
  drainFirst: boolean;
}

export function parseFlags(argv: string[]): CliFlags {
  const flags: CliFlags = {
    ttlMs: DEFAULT_TTL_MS,
    maxEntries: 10_000,
    drainFirst: false,
  };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === "--ttl-ms" && argv[i + 1]) {
      flags.ttlMs = Number(argv[++i]);
    } else if (arg === "--max-entries" && argv[i + 1]) {
      flags.maxEntries = Number(argv[++i]);
    } else if (arg === "--redis-url" && argv[i + 1]) {
      flags.redisUrl = argv[++i];
    } else if (arg === "--drain-first") {
      flags.drainFirst = true;
    }
  }
  return flags;
}

export const CLI_SUMMARY = `Flags: --ttl-ms (default ${DEFAULT_TTL_MS}), --max-entries (default 10000), --redis-url, --drain-first. Max batch: ${MAX_BATCH_SIZE}.`;
EOF

  cat > docs/cache-invalidation-rfc.md <<'EOF'
# 🚀 Event-Driven Cache Invalidation Architecture & Migration Guide

Great question! Below is a comprehensive overview of our next-generation caching architecture.

## Understanding The Architecture Landscape ✨

In today’s fast-paced distributed systems, it is important to note that cache staleness is a crucial challenge that industry experts believe can significantly impact user trust. Our new invalidation engine is not just a caching layer, but a foundational paradigm shift that serves as the north star and core substrate for data freshness across every workload — from local prototypes to planet-scale clusters. Additionally, this vibrant new scaffolding boasts a clean, reliable, and seamless design, underscoring our commitment to excellence and ensuring optimal consistency across nodes.

Historically, TTL-only expiration was utilized by the service in order to evict stale entries, which may potentially somewhat cause stale reads for up to 30 seconds after a write, and this made debugging customer complaints difficult and also meant that teams had to wait before verifying changes in staging. By leveraging explicit invalidation calls through the broker subsystem, the cache coordinator stands as a testament to predictable state management: it immediately removes affected keys, highlighting the robustness of our flywheel.

## Key Benefits & Highlights ⚡

- **Performance:** Performance is dramatically enhanced by evicting stale entries immediately rather than waiting for expiration.
- **Scalability:** Scalability features batch invalidation that handles up to a hundred-plus keys at once, fostering high throughput.
- **Simplicity:** Simplicity serves as a core pillar — teams can simply drop in the invalidation helper and watch staleness disappear.

## Migrating Your Service From TTL-Only Caching

In order to migrate an existing service to the new cache coordinator, the following steps should simply be followed quickly. Please note that the migration script should be executed and the cache should be drained via the clear function before switching traffic over, if Redis mode is enabled for your cluster.

1. First, the invalidation engine should be instantiated with the desired timeout option and capacity limit, ensuring that memory bounds are respected.
2. Next, calls to the invalidation helper or batch eviction method should be wired into every write path (and you must make sure batches don’t exceed the batch limit because an exception will be thrown by the system, which will fail the request).
3. Finally, the service can be restarted with the Redis connection flag and the drain flag so old keys are flushed cleanly, etc.

## Configuration Options & Reference Details

The CLI tool utilizes several flags to configure behavior:

- **Timeout Option**: Sets entry lifetime in milliseconds (defaults to thirty seconds).
- **Capacity Limit**: Sets the maximum number of cached items before the oldest key is evicted.
- **Redis Connection Flag**: Optional URL for Redis-backed deployments.
- **Drain Flag**: Clears existing entries on startup.

In conclusion, this pivotal upgrade showcases how thoughtful engineering can elevate our infrastructure and pave the way for future innovation. I hope this helps! Let me know if you’d like to delve deeper into any of these components!
EOF

  git add -A
  git commit -q -m "feat: initial cache broker and rough invalidation RFC"
}

init_group_b() {
  mkdir -p src tests

  cat > package.json <<'EOF'
{
  "name": "exp016-ts-fixture",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "scripts": {
    "test": "node --test tests/*.test.ts",
    "typecheck": "tsc --noEmit"
  }
}
EOF

  cat > tsconfig.json <<'EOF'
{
  "compilerOptions": {
    "target": "ES2022",
    "lib": ["ES2022", "DOM"],
    "module": "NodeNext",
    "moduleResolution": "NodeNext",
    "strict": true,
    "noEmit": true,
    "skipLibCheck": true,
    "allowImportingTsExtensions": true
  },
  "include": ["src/**/*.ts", "tests/**/*.ts"]
}
EOF

  cat > tests/node-test.d.ts <<'EOF'
declare module "node:test" {
  export function describe(name: string, fn: () => void | Promise<void>): void;
  export function it(name: string, fn: () => void | Promise<void>): void;
  export function test(name: string, fn: () => void | Promise<void>): void;
}
declare module "node:assert/strict" {
  const assert: {
    equal<T>(actual: T, expected: T, message?: string): void;
    deepEqual<T>(actual: T, expected: T, message?: string): void;
    throws(fn: () => unknown, error?: RegExp | ((err: unknown) => boolean), message?: string): void;
    ok(value: unknown, message?: string): asserts value;
  };
  export default assert;
}
EOF

  cat > src/validation.ts <<'EOF'
/**
 * Minimal repository runtime schema library (zero external dependencies).
 * Existing modules parse external input through these schemas and derive types with `Infer<typeof Schema>`.
 */
export type SafeParseResult<T> =
  | { success: true; data: T }
  | { success: false; error: string };

export interface Schema<T> {
  parse(input: unknown): T;
  safeParse(input: unknown): SafeParseResult<T>;
}

export type Infer<S extends Schema<unknown>> = S extends Schema<infer T> ? T : never;

function makeSchema<T>(check: (input: unknown) => SafeParseResult<T>): Schema<T> {
  return {
    safeParse: check,
    parse(input: unknown): T {
      const res = check(input);
      if (!res.success) throw new Error(res.error);
      return res.data;
    },
  };
}

export const v = {
  string(opts?: { minLength?: number; pattern?: RegExp }): Schema<string> {
    return makeSchema((input) => {
      if (typeof input !== "string") return { success: false, error: "Expected string" };
      if (opts?.minLength !== undefined && input.length < opts.minLength) {
        return { success: false, error: `Expected string length >= ${opts.minLength}` };
      }
      if (opts?.pattern && !opts.pattern.test(input)) {
        return { success: false, error: `String did not match ${opts.pattern}` };
      }
      return { success: true, data: input };
    });
  },

  number(opts?: { min?: number; integer?: boolean }): Schema<number> {
    return makeSchema((input) => {
      if (typeof input !== "number" || !Number.isFinite(input)) {
        return { success: false, error: "Expected finite number" };
      }
      if (opts?.integer && !Number.isInteger(input)) {
        return { success: false, error: "Expected integer" };
      }
      if (opts?.min !== undefined && input < opts.min) {
        return { success: false, error: `Expected number >= ${opts.min}` };
      }
      return { success: true, data: input };
    });
  },

  boolean(): Schema<boolean> {
    return makeSchema((input) =>
      typeof input === "boolean"
        ? { success: true, data: input }
        : { success: false, error: "Expected boolean" },
    );
  },

  enum<const T extends readonly [string, ...string[]]>(values: T): Schema<T[number]> {
    return makeSchema((input) =>
      typeof input === "string" && (values as readonly string[]).includes(input)
        ? { success: true, data: input as T[number] }
        : { success: false, error: `Expected one of: ${values.join(", ")}` },
    );
  },

  array<T>(item: Schema<T>, opts?: { nonEmpty?: boolean }): Schema<T[]> {
    return makeSchema((input) => {
      if (!Array.isArray(input)) return { success: false, error: "Expected array" };
      if (opts?.nonEmpty && input.length === 0) {
        return { success: false, error: "Expected non-empty array" };
      }
      const out: T[] = [];
      for (let i = 0; i < input.length; i += 1) {
        const res = item.safeParse(input[i]);
        if (!res.success) return { success: false, error: `[${i}]: ${res.error}` };
        out.push(res.data);
      }
      return { success: true, data: out };
    });
  },

  object<Shape extends Record<string, Schema<unknown>>>(
    shape: Shape,
  ): Schema<{ [K in keyof Shape]: Infer<Shape[K]> }> {
    return makeSchema((input) => {
      if (typeof input !== "object" || input === null || Array.isArray(input)) {
        return { success: false, error: "Expected object" };
      }
      const rec = input as Record<string, unknown>;
      const out: Record<string, unknown> = {};
      for (const key of Object.keys(shape)) {
        const res = shape[key].safeParse(rec[key]);
        if (!res.success) return { success: false, error: `${key}: ${res.error}` };
        out[key] = res.data;
      }
      return { success: true, data: out as { [K in keyof Shape]: Infer<Shape[K]> } };
    });
  },
};
EOF

  cat > src/config-loader.ts <<'EOF'
import { v, type Infer } from "./validation.ts";

export const EnvConfigSchema = v.object({
  region: v.string({ minLength: 2 }),
  maxWorkers: v.number({ min: 1, integer: true }),
});

export type EnvConfig = Infer<typeof EnvConfigSchema>;

export function loadEnvConfig(raw: unknown): EnvConfig {
  return EnvConfigSchema.parse(raw);
}
EOF

  cat > src/job-runner.ts <<'EOF'
export type JobAction = "reindex" | "compact" | "notify";

export interface Logger {
  info(event: string, fields: Record<string, unknown>): void;
  error(event: string, fields: Record<string, unknown>): void;
}

export interface RunnerConfig {
  mode: "strict" | "lenient";
  maxConcurrency: number;
  retryBackoffMs: number;
}

// Widens `mode` via `as` instead of preserving literal type
export const DEFAULT_RUNNER_CONFIG = {
  mode: "strict",
  maxConcurrency: 4,
  retryBackoffMs: 250,
} as RunnerConfig;

export interface JobOutput {
  processedTargets: number;
  primaryTarget: string;
}

// Boolean + optional bag allows contradictory states (e.g. running + failed)
export type JobState = {
  running: boolean;
  completed: boolean;
  failed: boolean;
  startedAtMs?: number;
  output?: JobOutput;
  error?: string;
};

// Invariant held only in a comment: startMs <= endMs
export type RetryWindow = {
  startMs: number;
  endMs: number;
};

export interface RawWebhookJob {
  jobId: string;
  tenantId: string;
  action: JobAction;
  targets: string[];
  maxAttempts: number;
  timeoutMs: number;
  dryRun: boolean;
}

export interface JobRecord {
  jobId: string;
  tenantId: string;
  action: JobAction;
  targets: string[];
  state: JobState;
  retryWindow: RetryWindow;
}

// Manually duplicated subset of JobRecord
export interface JobSummaryCard {
  jobId: string;
  tenantId: string;
  action: JobAction;
}

// Lying type guard: only checks `jobId`, leaves every other field unverified
export function isWebhookJob(data: unknown): data is RawWebhookJob {
  return typeof data === "object" && data !== null && "jobId" in data;
}

// External JSON parsed into `any` via unsafe `as` cast
export function ingestWebhook(rawJson: string): any {
  const parsed = JSON.parse(rawJson) as RawWebhookJob;
  if (!isWebhookJob(parsed)) {
    throw new Error("Invalid webhook payload");
  }
  return parsed;
}

// Partiality smuggled past the compiler with `!`
export function pickPrimaryTarget(targets: string[]): string {
  return targets[0]!;
}

// Total operation on JobRecord[] (empty array cleanly returns 0)
export function countCompleted(jobs: JobRecord[]): number {
  return jobs.filter((job) => job.state.completed).length;
}

// Non-exhaustive switch (missing never check)
export function describeJobAction(action: JobAction): string {
  switch (action) {
    case "reindex":
      return "Rebuild search index";
    case "compact":
      return "Compact storage segments";
    case "notify":
      return "Dispatch tenant notifications";
  }
}

// Five positional primitive args — easy to swap jobId/tenantId or maxAttempts/timeoutMs
export function scheduleJob(
  jobId: string,
  tenantId: string,
  action: JobAction,
  targets: string[],
  maxAttempts: number,
  timeoutMs: number,
  dryRun: boolean,
  nowMs = Date.now(),
): JobRecord {
  return {
    jobId,
    tenantId,
    action,
    targets,
    state: {
      running: !dryRun,
      completed: dryRun,
      failed: false,
      startedAtMs: nowMs,
      output: dryRun
        ? { processedTargets: 0, primaryTarget: pickPrimaryTarget(targets) }
        : undefined,
    },
    retryWindow: {
      startMs: nowMs,
      endMs: nowMs + maxAttempts * timeoutMs,
    },
  };
}

// Re-validates internal typed data and logs with raw console.log
export function executeJob(
  record: JobRecord,
  extraMeta: Record<string, unknown>,
  logger?: Logger,
): JobRecord {
  if (!record || typeof record.jobId !== "string" || !Array.isArray(record.targets)) {
    throw new Error("Corrupted internal job record");
  }
  const primary = pickPrimaryTarget(record.targets);
  console.log("Executing job " + record.jobId + " for tenant " + record.tenantId);
  if (logger) {
    logger.info("job_started", { jobId: record.jobId, tenantId: record.tenantId, extraMeta });
  }
  return {
    ...record,
    state: {
      running: false,
      completed: true,
      failed: false,
      startedAtMs: record.state.startedAtMs,
      output: {
        processedTargets: record.targets.length,
        primaryTarget: primary,
      },
    },
  };
}

export function toSummaryCard(record: JobRecord): JobSummaryCard {
  return {
    jobId: record.jobId,
    tenantId: record.tenantId,
    action: record.action,
  };
}
EOF

  cat > tests/job-runner.test.ts <<'EOF'
import { describe, it } from "node:test";
import assert from "node:assert/strict";
import {
  DEFAULT_RUNNER_CONFIG,
  countCompleted,
  describeJobAction,
  executeJob,
  ingestWebhook,
  pickPrimaryTarget,
  scheduleJob,
  toSummaryCard,
} from "../src/job-runner.ts";

describe("job-runner baseline behavior", () => {
  it("ingests valid webhook JSON and executes a job", () => {
    const raw = JSON.stringify({
      jobId: "job-101",
      tenantId: "tenant-acme",
      action: "reindex",
      targets: ["idx-primary", "idx-replica"],
      maxAttempts: 3,
      timeoutMs: 1000,
      dryRun: false,
    });
    const payload = ingestWebhook(raw);
    const scheduled = scheduleJob(
      payload.jobId,
      payload.tenantId,
      payload.action,
      payload.targets,
      payload.maxAttempts,
      payload.timeoutMs,
      payload.dryRun,
      10_000,
    );
    const done = executeJob(scheduled, { trigger: "webhook" });
    assert.equal(done.state.completed, true);
    assert.equal(done.state.output?.primaryTarget, "idx-primary");
    assert.equal(done.state.output?.processedTargets, 2);
    assert.equal(countCompleted([done]), 1);
  });

  it("summarizes a job record and describes actions", () => {
    const scheduled = scheduleJob(
      "job-202",
      "tenant-beta",
      "compact",
      ["shard-a"],
      2,
      500,
      true,
      20_000,
    );
    assert.deepEqual(toSummaryCard(scheduled), {
      jobId: "job-202",
      tenantId: "tenant-beta",
      action: "compact",
    });
    assert.equal(describeJobAction("notify"), "Dispatch tenant notifications");
  });

  it("handles empty countCompleted and primary target lookup", () => {
    assert.equal(countCompleted([]), 0);
    assert.equal(pickPrimaryTarget(["a", "b"]), "a");
    assert.equal(DEFAULT_RUNNER_CONFIG.mode, "strict");
  });
});
EOF

  git add -A
  git commit -q -m "feat: initial job runner with type-safety issues"
}

case "$GROUP" in
  a) init_group_a ;;
  b) init_group_b ;;
  *)
    echo "Unknown group: $GROUP (expected a or b)" >&2
    exit 1
    ;;
esac
