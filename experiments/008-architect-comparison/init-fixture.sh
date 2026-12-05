#!/usr/bin/env bash
set -euo pipefail

# Creates an isolated git repo with a tangled shallow-module billing/order-export
# subsystem (TypeScript / Node.js) for Experiment 008 (architect comparison).
# Usage: ./init-fixture.sh <target-dir>

TARGET_DIR="${1:?Usage: init-fixture.sh <target-dir>}"
mkdir -p "$TARGET_DIR"
cd "$TARGET_DIR"

git init -q -b main
git config user.name "Fixture Author"
git config user.email "fixture@example.invalid"

cat > package.json <<'EOF'
{
  "name": "order-export-fixture",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "scripts": {
    "test": "node --test test/*.test.ts",
    "typecheck": "tsc --noEmit"
  }
}
EOF

cat > tsconfig.json <<'EOF'
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "NodeNext",
    "moduleResolution": "NodeNext",
    "strict": true,
    "noEmit": true,
    "allowImportingTsExtensions": true,
    "skipLibCheck": true
  },
  "include": ["src/**/*.ts", "test/**/*.ts", "types/**/*.d.ts"]
}
EOF

mkdir -p types
cat > types/node-minimal.d.ts <<'EOF'
declare module "node:fs" {
  export function writeFileSync(path: string, data: string, encoding?: string): void;
}
declare module "node:assert/strict" {
  const assert: {
    equal(actual: unknown, expected: unknown, message?: string): void;
    deepEqual(actual: unknown, expected: unknown, message?: string): void;
    match(string: string, regexp: RegExp, message?: string): void;
  };
  export default assert;
}
declare module "node:test" {
  export default function test(name: string, fn: () => void | Promise<void>): void;
}
EOF

cat > README.md <<'EOF'
# Order Export Fixture

Small billing and order-export subsystem used in Experiment 008.
Currently supports synchronous CSV exports of paid USD orders.
EOF

mkdir -p src test

# Commit 1: Initial order model, loader, and validator
cat > src/types.ts <<'EOF'
// Leaky wire/storage fields mixed directly into the domain model.
export interface RawOrderDbRow {
  row_id: string;
  stripe_charge_id: string | null;
  tax_override_cents?: number;
  created_at_epoch_ms: number;
}

export type OrderStatus = "draft" | "paid" | "exported" | "failed" | "refunded";

// Hand-synced list #1 (also duplicated in order-validator.ts and callers.ts)
export const EXPORTABLE_STATUSES: readonly OrderStatus[] = ["paid"];

export interface Order {
  id: string;
  customerEmail: string;
  // Implicit USD only; no currency field yet.
  amountCents: number;
  status: OrderStatus;
  // Scattered boolean/error fields allow invalid combinations
  // (e.g. status="paid" with isExported=true, or status="exported" with exportError).
  isExported: boolean;
  exportError?: string;
  exportedAtMs?: number;
  // Storage leak exposed to every caller.
  rawDbRow?: RawOrderDbRow;
}

export interface ExportCsvResult {
  exportedIds: string[];
  skippedIds: string[];
  csv: string;
  totalUsdCents: number;
}
EOF

cat > src/order-loader.ts <<'EOF'
import type { Order } from "./types.ts";

// In-memory backing store pretending to be a DB table.
const orderStore = new Map<string, Order>();

export function seedOrders(orders: Order[]): void {
  orderStore.clear();
  for (const order of orders) {
    orderStore.set(order.id, { ...order });
  }
}

export function loadOrderRow(orderId: string): Order | undefined {
  return orderStore.get(orderId);
}

export function loadAllOrders(): Order[] {
  return Array.from(orderStore.values());
}

export function saveOrderRow(order: Order): void {
  orderStore.set(order.id, order);
}

// Ownership writer #1: mutates order state directly in store.
export function markOrderExported(orderId: string, nowMs: number = Date.now()): Order {
  const existing = orderStore.get(orderId);
  if (!existing) {
    throw new Error(`Order not found: ${orderId}`);
  }
  existing.status = "exported";
  existing.isExported = true;
  existing.exportedAtMs = nowMs;
  existing.exportError = undefined;
  orderStore.set(orderId, existing);
  return existing;
}
EOF

cat > src/order-validator.ts <<'EOF'
import { EXPORTABLE_STATUSES, type Order } from "./types.ts";

export interface ValidationResult {
  ok: boolean;
  reasons: string[];
}

export function validateOrderForBilling(order: Order): ValidationResult {
  const reasons: string[] = [];
  if (!order.customerEmail || !order.customerEmail.includes("@")) {
    reasons.push("invalid customerEmail");
  }
  if (!Number.isInteger(order.amountCents) || order.amountCents <= 0) {
    reasons.push("amountCents must be positive integer");
  }
  if (order.status === "draft" || order.status === "refunded") {
    reasons.push(`status ${order.status} cannot be billed`);
  }
  return { ok: reasons.length === 0, reasons };
}

export function validateOrderForExport(order: Order): ValidationResult {
  const reasons: string[] = [];
  if (!order.customerEmail || !order.customerEmail.includes("@")) {
    reasons.push("invalid customerEmail");
  }
  if (!Number.isInteger(order.amountCents) || order.amountCents <= 0) {
    reasons.push("amountCents must be positive integer");
  }
  if (!EXPORTABLE_STATUSES.includes(order.status)) {
    reasons.push(`status ${order.status} is not exportable`);
  }
  if (order.isExported) {
    reasons.push("order already exported");
  }
  return { ok: reasons.length === 0, reasons };
}

// Pure pass-through wrapper adding no policy.
export function ensureOrderReady(order: Order): Order {
  const res = validateOrderForExport(order);
  if (!res.ok) {
    throw new Error(`Order ${order.id} not ready: ${res.reasons.join(", ")}`);
  }
  return order;
}
EOF

git add -A
git commit -q -m "feat: add initial order types, loader, and validator"

# Commit 2: Add CSV formatter with leaked internals and duplicate money formatting
cat > src/csv-formatter.ts <<'EOF'
import type { Order } from "./types.ts";

// Internal formatting constants exported directly and imported by callers.
export const CSV_HEADERS = ["order_id", "customer_email", "net_usd", "status", "stripe_charge_id"];

export function escapeCsvCell(value: string): string {
  if (value.includes(",") || value.includes('"') || value.includes("\n")) {
    return `"${value.replaceAll('"', '""')}"`;
  }
  return value;
}

// Assumes USD (2 decimals) and reaches into rawDbRow internals.
export function formatUsd(cents: number): string {
  return `$${(cents / 100).toFixed(2)}`;
}

export function computeNetCents(order: Order): number {
  const taxOverride = order.rawDbRow?.tax_override_cents ?? 0;
  return order.amountCents + taxOverride;
}

export function formatOrderCsvRow(order: Order): string {
  const net = computeNetCents(order);
  const chargeId = order.rawDbRow?.stripe_charge_id ?? "";
  return [
    escapeCsvCell(order.id),
    escapeCsvCell(order.customerEmail),
    escapeCsvCell(formatUsd(net)),
    escapeCsvCell(order.status),
    escapeCsvCell(chargeId),
  ].join(",");
}

// Second way to format an order line (diverges slightly: ignores tax_override_cents).
export function formatLegacyInvoiceLine(order: Order): string {
  return `${order.id}|${order.customerEmail}|USD ${(order.amountCents / 100).toFixed(2)}`;
}
EOF

git add -A
git commit -q -m "feat: add CSV formatter and legacy invoice line helper"

# Commit 3: Add export runner with split ownership, two entry points, and direct fs I/O
cat > src/export-runner.ts <<'EOF'
import { writeFileSync } from "node:fs";
import { CSV_HEADERS, computeNetCents, formatOrderCsvRow } from "./csv-formatter.ts";
import { loadOrderRow, markOrderExported } from "./order-loader.ts";
import { ensureOrderReady, validateOrderForExport } from "./order-validator.ts";
import type { ExportCsvResult, Order } from "./types.ts";

// Ownership writer #2: keeps a parallel in-memory Set of exported order IDs
// that can drift from orderStore (e.g., after seedOrders or manual saveOrderRow).
export const exportedOrderIds = new Set<string>();

export function resetExportedCache(): void {
  exportedOrderIds.clear();
}

// Entry point #1: batch sync export with optional hardcoded filesystem write.
export function runSyncExport(orderIds: string[], outputFilePath?: string): ExportCsvResult {
  const rows: string[] = [CSV_HEADERS.join(",")];
  const exportedIds: string[] = [];
  const skippedIds: string[] = [];
  let totalUsdCents = 0;

  for (const id of orderIds) {
    if (exportedOrderIds.has(id)) {
      skippedIds.push(id);
      continue;
    }
    const order = loadOrderRow(id);
    if (!order) {
      skippedIds.push(id);
      continue;
    }
    const check = validateOrderForExport(order);
    if (!check.ok) {
      skippedIds.push(id);
      continue;
    }

    const updated = markOrderExported(id);
    exportedOrderIds.add(id);
    rows.push(formatOrderCsvRow(updated));
    exportedIds.push(id);
    totalUsdCents += computeNetCents(updated);
  }

  const csv = rows.join("\n");
  if (outputFilePath) {
    writeFileSync(outputFilePath, csv, "utf8");
  }

  return { exportedIds, skippedIds, csv, totalUsdCents };
}

// Entry point #2: alternative single-order export path with subtly different semantics
// (throws via ensureOrderReady instead of skipping, formats before marking exported).
export function exportSingleOrderCsv(orderId: string): { order: Order; line: string } {
  const order = loadOrderRow(orderId);
  if (!order) {
    throw new Error(`Missing order: ${orderId}`);
  }
  ensureOrderReady(order);
  const line = formatOrderCsvRow(order);
  const updated = markOrderExported(orderId);
  exportedOrderIds.add(orderId);
  return { order: updated, line };
}
EOF

git add -A
git commit -q -m "feat: add export runner with batch and single-order entry points"

# Commit 4: Add callers and baseline tests
cat > src/callers.ts <<'EOF'
import { CSV_HEADERS, escapeCsvCell, formatLegacyInvoiceLine } from "./csv-formatter.ts";
import { exportSingleOrderCsv, runSyncExport } from "./export-runner.ts";
import { loadAllOrders, loadOrderRow } from "./order-loader.ts";
import { validateOrderForBilling } from "./order-validator.ts";
import type { ExportCsvResult } from "./types.ts";

// Existing sync caller #1: HTTP-like batch export handler.
export function handleSyncExportRequest(orderIds: string[]): ExportCsvResult {
  return runSyncExport(orderIds);
}

// Existing sync caller #2: daily billing report that reaches across multiple shallow
// modules, duplicates status checks, and imports internal CSV helpers.
export function runDailyBillingReport(): {
  header: string;
  lines: string[];
  singleExports: string[];
  billableCount: number;
} {
  const all = loadAllOrders();
  const billable = all.filter((o) => validateOrderForBilling(o).ok);
  const lines = billable.map((o) => formatLegacyInvoiceLine(o));

  // Also exports any remaining paid & unexported order via the second entry point.
  const singleExports: string[] = [];
  for (const o of all) {
    if (o.status === "paid" && !o.isExported) {
      const fresh = loadOrderRow(o.id);
      if (fresh) {
        singleExports.push(exportSingleOrderCsv(fresh.id).line);
      }
    }
  }

  const header = CSV_HEADERS.map(escapeCsvCell).join(",");
  return { header, lines, singleExports, billableCount: billable.length };
}
EOF

cat > test/export.test.ts <<'EOF'
import assert from "node:assert/strict";
import test from "node:test";
import { handleSyncExportRequest, runDailyBillingReport } from "../src/callers.ts";
import { resetExportedCache } from "../src/export-runner.ts";
import { loadOrderRow, seedOrders } from "../src/order-loader.ts";

test("handleSyncExportRequest exports paid orders and skips draft/already exported", () => {
  resetExportedCache();
  seedOrders([
    {
      id: "ord_1",
      customerEmail: "alice@example.test",
      amountCents: 1500,
      status: "paid",
      isExported: false,
      rawDbRow: {
        row_id: "r1",
        stripe_charge_id: "ch_1",
        tax_override_cents: 150,
        created_at_epoch_ms: 1700000000000,
      },
    },
    {
      id: "ord_2",
      customerEmail: "bob@example.test",
      amountCents: 900,
      status: "draft",
      isExported: false,
    },
  ]);

  const res = handleSyncExportRequest(["ord_1", "ord_2"]);
  assert.deepEqual(res.exportedIds, ["ord_1"]);
  assert.deepEqual(res.skippedIds, ["ord_2"]);
  assert.equal(res.totalUsdCents, 1650);
  assert.match(res.csv, /ord_1,alice@example\.test,\$16\.50,exported,ch_1/);
  assert.equal(loadOrderRow("ord_1")?.status, "exported");
});

test("runDailyBillingReport formats billable orders and exports pending paid ones", () => {
  resetExportedCache();
  seedOrders([
    {
      id: "ord_3",
      customerEmail: "carol@example.test",
      amountCents: 2500,
      status: "paid",
      isExported: false,
      rawDbRow: {
        row_id: "r3",
        stripe_charge_id: "ch_3",
        created_at_epoch_ms: 1700000001000,
      },
    },
  ]);

  const report = runDailyBillingReport();
  assert.equal(report.billableCount, 1);
  assert.deepEqual(report.lines, ["ord_3|carol@example.test|USD 25.00"]);
  assert.equal(report.singleExports.length, 1);
  assert.equal(loadOrderRow("ord_3")?.isExported, true);
});
EOF

git add -A
git commit -q -m "feat: add sync export callers and baseline node tests"
