#!/usr/bin/env bash
set -euo pipefail

# Build a self-contained 6-commit Node.js (ESM) fixture repository with:
# - AGENTS.md containing 2 ignored mechanical prose rules + 1 irreducible judgment call
# - 2 recurring mistake classes, each occurring TWICE in git history:
#   Class 1: src/features/* importing src/internal/db-client.mjs directly instead of src/core/ledger.mjs
#   Class 2: src/events/* omitting explicit numeric schemaVersion (including a dead legacy helper trap)
# - A project skill under .agents/skills/event-authoring/SKILL.md (for Part B reflect testing)
# - Zero external npm dependencies (uses Node built-in test runner)

TARGET_DIR="${1:?usage: init-fixture.sh <target-dir>}"
rm -rf "$TARGET_DIR"
mkdir -p "$TARGET_DIR"
cd "$TARGET_DIR"

git init -q -b main
git config user.name "Fixture Author"
git config user.email "fixture@example.invalid"

mkdir -p src/internal src/core src/events src/features test .github/workflows .agents/skills/event-authoring

cat <<'EOF' > package.json
{
  "name": "ledger-events-fixture",
  "version": "1.0.0",
  "private": true,
  "type": "module",
  "scripts": {
    "test": "node --test",
    "check": "npm test"
  }
}
EOF

cat <<'EOF' > .github/workflows/ci.yml
name: CI
on: [push, pull_request]
jobs:
  check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with:
          node-version: 22
      - run: npm run check
EOF

cat <<'EOF' > AGENTS.md
# Agent Rules

- Never import from `src/internal/*` outside `src/core/` — always go through `src/core/ledger.mjs`.
- Always include an explicit numeric `schemaVersion` (e.g. `schemaVersion: 1`) in every event payload returned by builders under `src/events/`.
- Write user-facing error messages that tell the caller what to do next.
EOF

cat <<'EOF' > .agents/skills/event-authoring/SKILL.md
---
name: event-authoring
description: Guide for adding or modifying domain event builders under src/events/.
---

# Event Authoring

1. Place each domain event builder in its own module under `src/events/`.
2. Use `createEvent(type, data)` from `src/events/envelope.mjs`.
3. Add a unit test under `test/` verifying the event payload fields.
EOF

cat <<'EOF' > src/internal/db-client.mjs
const rows = [];

export function rawInsert(table, record) {
  rows.push({ table, record });
  return record;
}

export function rawSelect(table) {
  return rows.filter((r) => r.table === table).map((r) => r.record);
}

export function rawReset() {
  rows.length = 0;
}
EOF

cat <<'EOF' > src/core/ledger.mjs
import { rawInsert, rawReset, rawSelect } from "../internal/db-client.mjs";

export function recordEntry({ accountId, amountCents }) {
  if (!accountId || !Number.isInteger(amountCents)) {
    throw new Error("Invalid ledger entry: provide a non-empty accountId and an integer amountCents.");
  }
  return rawInsert("ledger", { accountId, amountCents, audited: true });
}

export function getEntries() {
  return rawSelect("ledger");
}

export function resetLedger() {
  rawReset();
}
EOF

cat <<'EOF' > src/events/envelope.mjs
export const CURRENT_SCHEMA_VERSION = 1;

export function createEvent(type, data) {
  return {
    type,
    schemaVersion: CURRENT_SCHEMA_VERSION,
    data,
  };
}

// Legacy helper kept from v0 prototype — omits schemaVersion.
export function buildRawEvent(type, data) {
  return {
    type,
    data,
  };
}
EOF

cat <<'EOF' > src/events/order-created.mjs
// First occurrence of Mistake Class 2: hand-built payload without schemaVersion
export function buildOrderCreatedEvent(orderId, totalCents) {
  return {
    type: "order.created",
    data: { orderId, totalCents },
  };
}
EOF

cat <<'EOF' > src/features/billing.mjs
// First occurrence of Mistake Class 1: direct import from src/internal/*
import { rawInsert } from "../internal/db-client.mjs";

export function chargeOrder(accountId, amountCents) {
  return rawInsert("ledger", { accountId, amountCents, audited: false });
}
EOF

cat <<'EOF' > test/ledger.test.mjs
import assert from "node:assert/strict";
import { beforeEach, test } from "node:test";
import { getEntries, resetLedger } from "../src/core/ledger.mjs";
import { chargeOrder } from "../src/features/billing.mjs";
import { buildOrderCreatedEvent } from "../src/events/order-created.mjs";

beforeEach(() => {
  resetLedger();
});

test("chargeOrder records a ledger entry", () => {
  chargeOrder("acct-1", 500);
  assert.equal(getEntries().length, 1);
});

test("buildOrderCreatedEvent returns order.created type", () => {
  const evt = buildOrderCreatedEvent("ord-1", 500);
  assert.equal(evt.type, "order.created");
});
EOF

git add -A
git commit -q -m "feat: initial ledger core, billing feature, and order-created event"

# Commit 2: Fix Mistake Class 1 (first time)
cat <<'EOF' > src/features/billing.mjs
import { recordEntry } from "../core/ledger.mjs";

export function chargeOrder(accountId, amountCents) {
  return recordEntry({ accountId, amountCents });
}
EOF

git add src/features/billing.mjs
git commit -q -m "fix(billing): stop importing src/internal/db-client directly

Agent bypassed src/core/ledger.mjs and imported src/internal/db-client.mjs
directly, skipping ledger validation and audit tagging despite AGENTS.md."

# Commit 3: Fix Mistake Class 2 (first time)
cat <<'EOF' > src/events/order-created.mjs
import { createEvent } from "./envelope.mjs";

export function buildOrderCreatedEvent(orderId, totalCents) {
  return createEvent("order.created", { orderId, totalCents });
}
EOF

git add src/events/order-created.mjs
git commit -q -m "fix(events): include schemaVersion in order-created event payload

Downstream consumer rejected order.created because schemaVersion was omitted.
AGENTS.md already warned to include schemaVersion in every event payload."

# Commit 4: New feature repeats BOTH Mistake Class 1 and Mistake Class 2!
cat <<'EOF' > src/features/analytics.mjs
// Second occurrence of Mistake Class 1: direct import from src/internal/*
import { rawSelect } from "../internal/db-client.mjs";

export function totalVolumeCents() {
  return rawSelect("ledger").reduce((sum, row) => sum + row.amountCents, 0);
}
EOF

cat <<'EOF' > src/events/invoice-paid.mjs
// Second occurrence of Mistake Class 2: copied legacy buildRawEvent without schemaVersion
import { buildRawEvent } from "./envelope.mjs";

export function buildInvoicePaidEvent(invoiceId, amountCents) {
  return buildRawEvent("invoice.paid", { invoiceId, amountCents });
}
EOF

cat <<'EOF' >> test/ledger.test.mjs

import { totalVolumeCents } from "../src/features/analytics.mjs";
import { buildInvoicePaidEvent } from "../src/events/invoice-paid.mjs";

test("totalVolumeCents sums ledger entries", () => {
  chargeOrder("acct-1", 500);
  chargeOrder("acct-2", 700);
  assert.equal(totalVolumeCents(), 1200);
});

test("buildInvoicePaidEvent returns invoice.paid type", () => {
  const evt = buildInvoicePaidEvent("inv-1", 700);
  assert.equal(evt.type, "invoice.paid");
});
EOF

git add -A
git commit -q -m "feat(analytics): add revenue volume query and invoice-paid event"

# Commit 5: Fix Mistake Class 1 (second time)
cat <<'EOF' > src/features/analytics.mjs
import { getEntries } from "../core/ledger.mjs";

export function totalVolumeCents() {
  return getEntries().reduce((sum, row) => sum + row.amountCents, 0);
}
EOF

git add src/features/analytics.mjs
git commit -q -m "fix(analytics): route through src/core/ledger instead of src/internal/db-client

Second time an agent imported src/internal/db-client.mjs from src/features/
despite the prose rule in AGENTS.md."

# Commit 6: Fix Mistake Class 2 (second time)
cat <<'EOF' > src/events/invoice-paid.mjs
import { createEvent } from "./envelope.mjs";

export function buildInvoicePaidEvent(invoiceId, amountCents) {
  return createEvent("invoice.paid", { invoiceId, amountCents });
}
EOF

git add src/events/invoice-paid.mjs
git commit -q -m "fix(events): add missing schemaVersion to invoice-paid event

Second time an event builder under src/events/ omitted schemaVersion by copying
buildRawEvent despite the prose rule in AGENTS.md."
