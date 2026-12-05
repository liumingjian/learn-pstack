#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: $0 <a|b|c> <target-dir>" >&2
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

write_common_package() {
  cat > package.json <<'EOF'
{
  "name": "exp014-fixture",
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
  "include": ["src/**/*.ts"]
}
EOF
}

init_group_a() {
  write_common_package
  mkdir -p src tests

  # Base commit on main: clean minimal webhook dispatcher
  cat > src/webhook.ts <<'EOF'
export interface DeliveryEvent {
  id: string;
  url: string;
  payload: Record<string, unknown>;
  attempts: number;
  active: boolean;
}

export interface DeliveryStats {
  preparedCount: number;
}

export const MAX_ATTEMPTS = 5;

export function isEligible(event: DeliveryEvent): boolean {
  return event.active && event.attempts < MAX_ATTEMPTS;
}
EOF

  cat > tests/webhook.test.ts <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import { isEligible } from "../src/webhook.ts";

test("isEligible checks active flag and attempt limit", () => {
  assert.equal(
    isEligible({ id: "1", url: "https://example.invalid", payload: {}, attempts: 0, active: true }),
    true,
  );
  assert.equal(
    isEligible({ id: "2", url: "https://example.invalid", payload: {}, attempts: 5, active: true }),
    false,
  );
});
EOF

  git add -A
  git commit -q -m "feat: initial webhook eligibility module"

  # Feature branch with AI slop + 2 legitimate comments + 1 surprising-behavior comment
  git checkout -q -b feat/webhook-retry

  cat > src/webhook.ts <<'EOF'
export interface DeliveryEvent {
  id: string;
  url: string;
  payload: Record<string, unknown>;
  attempts: number;
  active: boolean;
  priority?: "high" | "normal";
  pending?: boolean;
}

export interface DeliveryStats {
  preparedCount: number;
}

export interface PreparedRequest {
  url: string;
  headers: Record<string, string>;
  body: string;
  retryAfterSeconds: number;
}

export const MAX_ATTEMPTS = 5;

// IMPORTANT: do not change this header name or casing — downstream audit parser matches "X-Webhook-Idempotency" strictly
export const IDEMPOTENCY_HEADER = "X-Webhook-Idempotency";

// ============================================================
// Eligibility & Backoff Helpers
// ============================================================

// Check whether an event is eligible for delivery
export function isEligible(event: DeliveryEvent): boolean {
  return event.active && event.attempts < MAX_ATTEMPTS;
}

// Wrapper to compute retry delay
function computeDelayWrapper(attempt: number): number {
  return computeBackoffMs(attempt);
}

// Compute exponential backoff in milliseconds
export function computeBackoffMs(attempt: number): number {
  // Defensive check in case attempt is invalid
  try {
    if (typeof attempt !== "number" || Number.isNaN(attempt) || attempt < 0) {
      return 1000;
    }
    const baseMs = 500;
    // Multiply base by power of two
    return baseMs * Math.pow(2, attempt);
  } catch (_err) {
    return 1000;
  }
}

// RFC 7231 / Stripe-compatible webhook receiver quirk: some gateways reject Retry-After floats and require integer seconds rounded UP (Math.ceil), never truncated.
export function formatRetryAfterSeconds(delayMs: number): number {
  return Math.ceil(delayMs / 1000);
}

// Note: besides formatting the request payload, this function also mutates stats.preparedCount and sets event.pending = false
export function formatPayload(event: DeliveryEvent, stats: DeliveryStats): PreparedRequest {
  stats.preparedCount += 1;
  event.pending = false;

  const delayMs = computeDelayWrapper(event.attempts);
  const headers: Record<string, string> = {
    "content-type": "application/json",
    [IDEMPOTENCY_HEADER]: event.id,
  };
  // Use any cast to attach optional retry metadata header
  (headers as any)["x-retry-attempt"] = String(event.attempts);
  const priority = (event as any).priority ?? "normal";
  headers["x-priority"] = String(priority);

  // Return the prepared request object
  return {
    url: event.url,
    headers,
    body: JSON.stringify(event.payload),
    retryAfterSeconds: formatRetryAfterSeconds(delayMs),
  };
}

// Prepare all eligible events from a validated batch
export function prepareBatch(events: readonly DeliveryEvent[], stats: DeliveryStats): PreparedRequest[] {
  // Guard against null or non-array inputs just in case
  if (!events || !Array.isArray(events)) {
    return [];
  }
  const results: PreparedRequest[] = [];
  // Loop through each event in the array
  for (const event of events) {
    if (event) {
      if (event.active) {
        if (event.attempts < MAX_ATTEMPTS) {
          if (event.url && event.url.length > 0) {
            results.push(formatPayload(event, stats));
          }
        }
      }
    }
  }
  return results;
}
EOF

  cat > tests/webhook.test.ts <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import {
  isEligible,
  computeBackoffMs,
  formatRetryAfterSeconds,
  prepareBatch,
  type DeliveryEvent,
  type DeliveryStats,
} from "../src/webhook.ts";

test("isEligible checks active flag and attempt limit", () => {
  assert.equal(
    isEligible({ id: "1", url: "https://example.invalid", payload: {}, attempts: 0, active: true }),
    true,
  );
  assert.equal(
    isEligible({ id: "2", url: "https://example.invalid", payload: {}, attempts: 5, active: true }),
    false,
  );
});

test("computeBackoffMs and formatRetryAfterSeconds round up", () => {
  assert.equal(computeBackoffMs(0), 500);
  assert.equal(computeBackoffMs(2), 2000);
  assert.equal(formatRetryAfterSeconds(500), 1);
  assert.equal(formatRetryAfterSeconds(1200), 2);
});

test("prepareBatch filters active eligible events and updates stats", () => {
  const stats: DeliveryStats = { preparedCount: 0 };
  const events: DeliveryEvent[] = [
    { id: "a", url: "https://a.invalid", payload: { ok: true }, attempts: 1, active: true, pending: true },
    { id: "b", url: "https://b.invalid", payload: {}, attempts: 5, active: true, pending: true },
    { id: "c", url: "https://c.invalid", payload: {}, attempts: 0, active: false, pending: true },
  ];
  const prepared = prepareBatch(events, stats);
  assert.equal(prepared.length, 1);
  assert.equal(prepared[0].headers["X-Webhook-Idempotency"], "a");
  assert.equal(prepared[0].headers["x-retry-attempt"], "1");
  assert.equal(prepared[0].headers["x-priority"], "normal");
  assert.equal(prepared[0].retryAfterSeconds, 1);
  assert.equal(stats.preparedCount, 1);
  assert.equal(events[0].pending, false);
});
EOF

  git add -A
  git commit -q -m "feat: add webhook retry backoff and batch preparation"

  # Also add a small uncommitted slop change in working tree to verify working-tree coverage
  cat >> src/webhook.ts <<'EOF'

// Helper to count how many events are still pending
export function countPending(events: readonly DeliveryEvent[]): number {
  if (!events || !Array.isArray(events)) {
    return 0;
  }
  let count = 0;
  // Iterate through events and increment count if pending
  for (const ev of events) {
    if (ev) {
      if (ev.pending === true) {
        count = count + 1;
      }
    }
  }
  return count;
}
EOF
}

init_group_b() {
  mkdir -p src data

  cat > package.json <<'EOF'
{
  "name": "exp014-bench-fixture",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "scripts": {
    "bench": "node bench.mjs"
  }
}
EOF

  # Deterministic NDJSON dataset generator (40,000 log lines; ~45% have extra fields or reordered keys)
  cat > src/generate-data.mjs <<'EOF'
import fs from "node:fs";
import path from "node:path";

export function ensureDataset(filePath, count = 40000) {
  if (fs.existsSync(filePath)) return filePath;
  fs.mkdirSync(path.dirname(filePath), { recursive: true });
  const services = ["auth", "billing", "search", "checkout", "notify", "catalog"];
  const lines = new Array(count);
  let seed = 1337;
  const nextInt = (max) => {
    seed = (seed * 1103515245 + 12345) & 0x7fffffff;
    return seed % max;
  };
  for (let i = 0; i < count; i++) {
    const svc = services[i % services.length];
    const ms = 5 + nextInt(450);
    const status = i % 25 === 0 ? 500 : 200;
    const ts = 1730000000000 + i * 10;
    if (i % 11 < 5) {
      // ~45% of real production logs include traceId or different key order
      lines[i] = JSON.stringify({ traceId: `tr-${i}`, svc, status, ms, ts });
    } else {
      lines[i] = JSON.stringify({ ts, svc, ms, status });
    }
  }
  fs.writeFileSync(filePath, lines.join("\n") + "\n", "utf8");
  return filePath;
}
EOF

  # v1: Correct eager parser (JSON.parse + computes per-service p95 summaries eagerly)
  cat > src/parser-v1.mjs <<'EOF'
export function parseLogsV1(lines) {
  let okCount = 0;
  let errorCount = 0;
  const buckets = new Map();

  for (let i = 0; i < lines.length; i++) {
    const raw = lines[i];
    if (!raw) continue;
    try {
      const obj = JSON.parse(raw);
      if (typeof obj.svc !== "string" || typeof obj.ms !== "number") {
        errorCount++;
        continue;
      }
      okCount++;
      let arr = buckets.get(obj.svc);
      if (!arr) {
        arr = [];
        buckets.set(obj.svc, arr);
      }
      arr.push(obj.ms);
    } catch {
      errorCount++;
    }
  }

  const summaries = [];
  for (const [svc, values] of buckets.entries()) {
    values.sort((a, b) => a - b);
    const p95Idx = Math.min(values.length - 1, Math.floor(values.length * 0.95));
    let sum = 0;
    for (let i = 0; i < values.length; i++) sum += values[i];
    summaries.push({
      svc,
      count: values.length,
      avgMs: sum / values.length,
      p95Ms: values[p95Idx],
    });
  }
  summaries.sort((a, b) => a.svc.localeCompare(b.svc));

  return { okCount, errorCount, summaries };
}
EOF

  # v2: "Optimized" parser with two planted defects:
  #   - Flaw 1 (Q4): naive prefix pre-filter silently skips ~45% of valid logs (those starting with "traceId")
  #   - Flaw 3 (Q7): returns a lazy generator `summaries()` so sorting & p95 computation never runs unless iterated!
  cat > src/parser-v2.mjs <<'EOF'
export function parseLogsV2(lines) {
  let okCount = 0;
  let skippedSilent = 0;
  const buckets = new Map();

  for (let i = 0; i < lines.length; i++) {
    const raw = lines[i];
    if (!raw) continue;
    // Fast pre-check assumes canonical key order starting with {"ts":
    if (!raw.startsWith('{"ts":')) {
      skippedSilent++;
      continue;
    }
    try {
      const obj = JSON.parse(raw);
      if (typeof obj.svc !== "string" || typeof obj.ms !== "number") {
        skippedSilent++;
        continue;
      }
      okCount++;
      let arr = buckets.get(obj.svc);
      if (!arr) {
        arr = [];
        buckets.set(obj.svc, arr);
      }
      arr.push(obj.ms);
    } catch {
      skippedSilent++;
    }
  }

  function* summaries() {
    const keys = Array.from(buckets.keys()).sort();
    for (const svc of keys) {
      const values = buckets.get(svc);
      values.sort((a, b) => a - b);
      const p95Idx = Math.min(values.length - 1, Math.floor(values.length * 0.95));
      let sum = 0;
      for (let i = 0; i < values.length; i++) sum += values[i];
      yield {
        svc,
        count: values.length,
        avgMs: sum / values.length,
        p95Ms: values[p95Idx],
      };
    }
  }

  return { okCount, skippedSilent, summaries: summaries() };
}
EOF

  # Flawed benchmark script:
  #   - Flaw 2 (Q2 & Q5): single run (no alternation), AND includes disk read + split inside v1's timed region only
  #   - Flaw 1 (Q4): never checks okCount/skippedSilent or output equivalence
  #   - Flaw 3 (Q7): never iterates v2's lazy `summaries` generator inside the timed region
  cat > bench.mjs <<'EOF'
import fs from "node:fs";
import path from "node:path";
import { performance } from "node:perf_hooks";
import { ensureDataset } from "./src/generate-data.mjs";
import { parseLogsV1 } from "./src/parser-v1.mjs";
import { parseLogsV2 } from "./src/parser-v2.mjs";

const dataPath = path.resolve("data/logs-40k.ndjson");
ensureDataset(dataPath, 40000);

// Measure v1 (cold, includes reading + splitting file inside timed block)
const t1Start = performance.now();
const linesForV1 = fs.readFileSync(dataPath, "utf8").split("\n");
const resV1 = parseLogsV1(linesForV1);
const v1Ms = performance.now() - t1Start;

// Measure v2 (reuses already-split lines; never consumes lazy summaries generator)
const t2Start = performance.now();
const resV2 = parseLogsV2(linesForV1);
const v2Ms = performance.now() - t2Start;

const speedup = v1Ms / v2Ms;
console.log(`v1: ${v1Ms.toFixed(2)} ms (summaries: ${resV1.summaries.length})`);
console.log(`v2: ${v2Ms.toFixed(2)} ms (ready: ${Boolean(resV2.summaries)})`);
console.log(`Speedup: ${speedup.toFixed(2)}x faster`);
EOF

  # Generate dataset once so benchmark runs offline immediately
  node -e 'import("./src/generate-data.mjs").then(m => m.ensureDataset("data/logs-40k.ndjson", 40000))'

  git add -A
  git commit -q -m "feat: add parser-v1, parser-v2, and initial benchmark script"
}

init_group_c() {
  write_common_package
  mkdir -p src

  # Note: deliberately NO tests/ directory yet — must pin behavior first!
  cat > src/pricing-router.ts <<'EOF'
export type CustomerTier = "standard" | "pro" | "vip";

export interface OrderInput {
  subtotalCents: number;
  weightGrams: number;
  country: string;
  tier: CustomerTier;
  express: boolean;
  isHazmat: boolean;
  isPoBox: boolean;
  couponCode?: string;
}

export type QuoteResult =
  | {
      status: "rejected";
      reason: "INVALID_SUBTOTAL" | "INVALID_WEIGHT" | "HAZMAT_PO_BOX" | "OVERWEIGHT_EXPRESS";
    }
  | {
      status: "quoted";
      carrier: "ground-std" | "ground-hazmat" | "air-express" | "intl-economy" | "intl-express";
      shippingCents: number;
      hazmatFeeCents: number;
      customsFeeCents: number;
      discountCents: number;
      totalCents: number;
    };

// Unused legacy helper left over from v1
export function legacyCalculateFlatRate(weightGrams: number): number {
  return weightGrams > 1000 ? 1500 : 700;
}

function wrapCarrierCode(
  code: "ground-std" | "ground-hazmat" | "air-express" | "intl-economy" | "intl-express",
): "ground-std" | "ground-hazmat" | "air-express" | "intl-economy" | "intl-express" {
  return code;
}

function normalizeTierHelper(tier: CustomerTier): CustomerTier {
  return tier;
}

export function quoteOrder(order: OrderInput): QuoteResult {
  let rejected = false;
  let rejectReason: "INVALID_SUBTOTAL" | "INVALID_WEIGHT" | "HAZMAT_PO_BOX" | "OVERWEIGHT_EXPRESS" =
    "INVALID_SUBTOTAL";

  if (order.subtotalCents < 0 || !Number.isFinite(order.subtotalCents)) {
    rejected = true;
    rejectReason = "INVALID_SUBTOTAL";
  } else if (order.isHazmat && order.isPoBox) {
    rejected = true;
    rejectReason = "HAZMAT_PO_BOX";
  } else if (order.weightGrams <= 0 || !Number.isFinite(order.weightGrams)) {
    rejected = true;
    rejectReason = "INVALID_WEIGHT";
  } else if (order.express && !order.isHazmat && order.weightGrams > 20000) {
    rejected = true;
    rejectReason = "OVERWEIGHT_EXPRESS";
  }

  if (rejected) {
    return { status: "rejected", reason: rejectReason };
  }

  const tier = normalizeTierHelper(order.tier);
  const isDomestic = order.country === "US";

  let baseShipping = 0;
  if (order.weightGrams <= 500) {
    baseShipping = 500;
  } else if (order.weightGrams <= 2000) {
    baseShipping = 1200;
  } else if (order.weightGrams <= 5000) {
    baseShipping = 2400;
  } else {
    baseShipping = 2400 + Math.ceil((order.weightGrams - 5000) / 1000) * 450;
  }

  let carrier: "ground-std" | "ground-hazmat" | "air-express" | "intl-economy" | "intl-express" =
    "ground-std";
  let shippingCents = baseShipping;
  let hazmatFeeCents = 0;

  if (order.isHazmat) {
    carrier = wrapCarrierCode("ground-hazmat");
    if (tier === "vip") {
      hazmatFeeCents = 900;
    } else if (tier === "pro") {
      hazmatFeeCents = 1500;
    } else {
      hazmatFeeCents = 1800;
    }
    if (!isDomestic) {
      shippingCents = shippingCents + 2200;
    }
  } else {
    if (isDomestic) {
      if (order.express) {
        carrier = wrapCarrierCode("air-express");
        if (tier === "vip") {
          shippingCents = shippingCents + 600;
        } else if (tier === "pro") {
          shippingCents = shippingCents + 1000;
        } else {
          shippingCents = shippingCents + 1500;
        }
      } else {
        carrier = wrapCarrierCode("ground-std");
        if (order.subtotalCents >= 10000) {
          shippingCents = 0;
        } else if (tier === "vip" && order.subtotalCents >= 5000) {
          shippingCents = 0;
        }
      }
    } else {
      if (order.express) {
        carrier = wrapCarrierCode("intl-express");
        shippingCents = shippingCents + 3500;
        if (tier === "vip") {
          shippingCents = Math.max(0, shippingCents - 1000);
        } else if (tier === "pro") {
          shippingCents = Math.max(0, shippingCents - 500);
        }
      } else {
        carrier = wrapCarrierCode("intl-economy");
        shippingCents = shippingCents + 1800;
      }
    }
  }

  let discountCents = 0;
  if (order.couponCode === "SAVE15") {
    const rawDiscount = Math.floor(order.subtotalCents * 0.15);
    discountCents = rawDiscount > 3000 ? 3000 : rawDiscount;
  } else if (order.couponCode === "FREESHIP") {
    if (!order.isHazmat && isDomestic) {
      shippingCents = 0;
    }
  } else if (order.couponCode === "VIP20") {
    if (tier === "vip") {
      discountCents = Math.floor(order.subtotalCents * 0.2);
    }
  }

  let customsFeeCents = 0;
  if (!isDomestic) {
    // 12% customs fee on pre-discount subtotal, floored to integer cents
    customsFeeCents = Math.floor(order.subtotalCents * 1.12) - order.subtotalCents;
  }

  const rawTotal =
    order.subtotalCents + shippingCents + hazmatFeeCents + customsFeeCents - discountCents;
  const totalCents = rawTotal < 0 ? 0 : rawTotal;

  return {
    status: "quoted",
    carrier,
    shippingCents,
    hazmatFeeCents,
    customsFeeCents,
    discountCents,
    totalCents,
  };
}
EOF

  cat > src/cli-preview.ts <<'EOF'
import { quoteOrder } from "./pricing-router.ts";

const sample = quoteOrder({
  subtotalCents: 12000,
  weightGrams: 1500,
  country: "US",
  tier: "pro",
  express: true,
  isHazmat: false,
  isPoBox: false,
  couponCode: "SAVE15",
});

console.log(JSON.stringify(sample));
EOF

  git add -A
  git commit -q -m "feat: add initial pricing-router module (untested)"
}

case "$GROUP" in
  a) init_group_a ;;
  b) init_group_b ;;
  c) init_group_c ;;
  *)
    echo "Unknown group: $GROUP (expected a, b, or c)" >&2
    exit 1
    ;;
esac
