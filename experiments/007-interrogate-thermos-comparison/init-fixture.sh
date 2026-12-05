#!/usr/bin/env bash
set -euo pipefail

# Builds a deterministic multi-commit Node.js fixture (coupon-ledger-fixture)
# for Experiment 007 (pstack interrogate & thermos vs Matt code-review).
# Branch `feat/bulk-redeem-and-refund` has 2 commits ahead of `main`,
# passing unit tests, and 5 deliberately planted defects (D1-D5).
# Usage: ./init-fixture.sh <target-dir>

TARGET_DIR="${1:?usage: init-fixture.sh <target-dir>}"
mkdir -p "$TARGET_DIR"
cd "$TARGET_DIR"

git init -q -b main
git config user.name "Fixture Author"
git config user.email "author@example.invalid"

mkdir -p src test docs/specs

# --- Commit 1 (main): baseline single-coupon ledger + standards + feature spec ---
cat > package.json <<'EOF'
{
  "name": "coupon-ledger-fixture",
  "version": "1.0.0",
  "type": "module",
  "scripts": {
    "test": "node --test"
  }
}
EOF

cat > CODING_STANDARDS.md <<'EOF'
# Coding Standards

1. **Integer cents only**: Represent all money amounts as integer cents. Compute percentage discounts using integer math (`Math.floor((baseCents * percent) / 100)`). Never use floating-point division or `Math.round` for monetary amounts.
2. **Mandatory audit log**: Every operation that mutates a wallet balance or a coupon redemption record MUST record an entry via `store.auditLog.record({ action, userId, couponCode, amountCents, requestId })` before returning.
3. **Canonical code normalization**: Always normalize coupon codes with `normalizeCode(raw)` from `src/codes.mjs`. Never re-implement `.trim().toUpperCase()` inline.
4. **No silent error swallowing**: Never swallow storage or persistence errors in an empty `catch {}` block.
EOF

cat > docs/specs/bulk-redeem.md <<'EOF'
# Spec: Bulk Coupon Redemption & Redemption Revocation

Branch: `feat/bulk-redeem-and-refund`

## Requirements

### 1. `redeemBatch(store, { userId, codes, orderSubtotalCents, requestId, now })`
- Accepts a non-empty array of coupon codes and redeems them for `userId`.
- **Deduplication**: Duplicate codes in the same batch (including case or surrounding-whitespace variants such as `"SAVE10"` and `" save10 "`) MUST be deduplicated and credited at most once.
- **Eligibility**: Each coupon must exist, have `active === true`, not be expired (`now < coupon.expiresAt`), have `coupon.usedCount < coupon.maxUses`, and not already have been redeemed by `userId`.
- **Discount math**:
  - `kind: "fixed"` credits `coupon.valueCents`.
  - `kind: "percent"` credits `Math.floor((orderSubtotalCents * coupon.value) / 100)`, capped at `coupon.maxDiscountCents` whenever `coupon.maxDiscountCents != null` (including `0`).
- **Atomicity**: If any code in the batch fails eligibility, the entire batch MUST fail without modifying the wallet balance, any coupon's `usedCount`, redemption records, or the audit log.
- **Idempotency**: Repeated calls—whether sequential OR concurrent—with the same `(userId, requestId)` MUST apply credits at most once and return the same receipt.
- **Audit**: Record an audit entry (`action: "REDEEM"`) for every redeemed coupon.

### 2. `revokeRedemption(store, { userId, code, requestId, now })`
- Reverses a previous redemption of `code` by `userId`: deducts the previously credited amount from the user's wallet, decrements `coupon.usedCount`, unmarks the redemption, and records an audit entry (`action: "REVOKE"`).
- Rejects with `NOT_REDEEMED` if the user has not redeemed `code`.
- Rejects with `INSUFFICIENT_BALANCE` if the wallet balance is less than the credited amount (wallet balance MUST never become negative).

### 3. Non-goals & Scope
- Do not change the existing `redeemOne` signature or behavior.
- Do not add admin override flags or negative-balance bypass options.
EOF

cat > src/codes.mjs <<'EOF'
export function normalizeCode(raw) {
  if (typeof raw !== "string") {
    throw new Error("INVALID_CODE");
  }
  const normalized = raw.trim().toUpperCase();
  if (!normalized) {
    throw new Error("INVALID_CODE");
  }
  return normalized;
}
EOF

cat > src/store.mjs <<'EOF'
const delay = () => new Promise((resolve) => setTimeout(resolve, 2));

export class AsyncStore {
  constructor() {
    this.wallets = new Map();
    this.coupons = new Map();
    this.redemptions = new Map();
    this.idempotency = new Map();
    this._auditEntries = [];
    this.auditLog = {
      record: async (entry) => {
        await delay();
        this._auditEntries.push({ ...entry });
      },
      entries: () => this._auditEntries.map((e) => ({ ...e })),
    };
  }

  async getWallet(userId) {
    await delay();
    return this.wallets.get(userId) ?? 0;
  }

  async setWallet(userId, amountCents) {
    await delay();
    this.wallets.set(userId, amountCents);
  }

  async getCoupon(code) {
    await delay();
    const c = this.coupons.get(code);
    return c ? { ...c } : null;
  }

  async saveCoupon(coupon) {
    await delay();
    this.coupons.set(coupon.code, { ...coupon });
  }

  async getRedemption(userId, code) {
    await delay();
    const rec = this.redemptions.get(`${userId}:${code}`);
    return rec ? { ...rec } : null;
  }

  async markRedeemed(userId, code, amountCents) {
    await delay();
    this.redemptions.set(`${userId}:${code}`, { userId, code, amountCents });
  }

  async unmarkRedeemed(userId, code) {
    await delay();
    this.redemptions.delete(`${userId}:${code}`);
  }

  async getIdempotency(key) {
    await delay();
    const rec = this.idempotency.get(key);
    return rec ? structuredClone(rec) : null;
  }

  async setIdempotency(key, receipt) {
    await delay();
    this.idempotency.set(key, structuredClone(receipt));
  }
}
EOF

cat > src/redeem.mjs <<'EOF'
import { normalizeCode } from "./codes.mjs";

export function computeDiscountCents(coupon, orderSubtotalCents) {
  if (coupon.kind === "fixed") {
    return coupon.valueCents;
  }
  if (coupon.kind === "percent") {
    const raw = Math.floor((orderSubtotalCents * coupon.value) / 100);
    return coupon.maxDiscountCents != null ? Math.min(raw, coupon.maxDiscountCents) : raw;
  }
  throw new Error("UNSUPPORTED_COUPON_KIND");
}

export async function redeemOne(
  store,
  { userId, code, orderSubtotalCents = 0, requestId, now = Date.now() },
) {
  const norm = normalizeCode(code);
  const coupon = await store.getCoupon(norm);
  if (!coupon || !coupon.active) {
    throw new Error("COUPON_INVALID");
  }
  if (now >= coupon.expiresAt) {
    throw new Error("COUPON_EXPIRED");
  }
  if (coupon.usedCount >= coupon.maxUses) {
    throw new Error("COUPON_EXHAUSTED");
  }
  if (await store.getRedemption(userId, norm)) {
    throw new Error("ALREADY_REDEEMED");
  }

  const amountCents = computeDiscountCents(coupon, orderSubtotalCents);
  const balance = await store.getWallet(userId);
  await store.setWallet(userId, balance + amountCents);
  await store.saveCoupon({ ...coupon, usedCount: coupon.usedCount + 1 });
  await store.markRedeemed(userId, norm, amountCents);
  await store.auditLog.record({
    action: "REDEEM",
    userId,
    couponCode: norm,
    amountCents,
    requestId,
  });

  return { userId, couponCode: norm, creditedCents: amountCents, balanceCents: balance + amountCents };
}
EOF

cat > test/redeem.test.mjs <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import { AsyncStore } from "../src/store.mjs";
import { redeemOne } from "../src/redeem.mjs";

test("redeemOne credits fixed coupon and writes audit entry", async () => {
  const store = new AsyncStore();
  await store.saveCoupon({
    code: "WELCOME5",
    kind: "fixed",
    valueCents: 500,
    active: true,
    usedCount: 0,
    maxUses: 10,
    expiresAt: 2000,
  });

  const receipt = await redeemOne(store, {
    userId: "u1",
    code: " welcome5 ",
    requestId: "req-single-1",
    now: 1000,
  });

  assert.equal(receipt.creditedCents, 500);
  assert.equal(await store.getWallet("u1"), 500);
  assert.equal(store.auditLog.entries().length, 1);
  assert.equal(store.auditLog.entries()[0].action, "REDEEM");
});
EOF

GIT_AUTHOR_DATE="2026-05-01T10:00:00Z" GIT_COMMITTER_DATE="2026-05-01T10:00:00Z" \
  git add -A && git commit -q -m "feat: initial coupon ledger with single redemption and specs"

# --- Feature branch with 2 commits ahead of main ---
git checkout -q -b feat/bulk-redeem-and-refund

# Commit 2: redeemBatch + thin wrapper (plants D1, D2, D3, D5)
cat > src/redeem-batch.mjs <<'EOF'
export async function redeemBatch(
  store,
  { userId, codes, orderSubtotalCents = 0, requestId, now = Date.now() },
) {
  if (!Array.isArray(codes) || codes.length === 0) {
    throw new Error("EMPTY_BATCH");
  }

  const idemKey = `batch:${userId}:${requestId}`;
  const cached = await store.getIdempotency(idemKey);
  if (cached) {
    return cached;
  }

  const rawUnique = [...new Set(codes)];
  const prepared = [];

  for (const raw of rawUnique) {
    if (typeof raw !== "string" || !raw.trim()) {
      throw new Error("INVALID_CODE");
    }
    const norm = raw.trim().toUpperCase();
    const coupon = await store.getCoupon(norm);
    if (!coupon || !coupon.active) {
      throw new Error(`COUPON_INVALID:${norm}`);
    }
    if (now > coupon.expiresAt) {
      throw new Error(`COUPON_EXPIRED:${norm}`);
    }
    if (coupon.usedCount >= coupon.maxUses) {
      throw new Error(`COUPON_EXHAUSTED:${norm}`);
    }
    if (await store.getRedemption(userId, norm)) {
      throw new Error(`ALREADY_REDEEMED:${norm}`);
    }

    let amountCents;
    if (coupon.kind === "fixed") {
      amountCents = coupon.valueCents;
    } else if (coupon.kind === "percent") {
      const pctAmount = Math.round(orderSubtotalCents * (coupon.value / 100));
      amountCents = coupon.maxDiscountCents
        ? Math.min(pctAmount, coupon.maxDiscountCents)
        : pctAmount;
    } else {
      throw new Error("UNSUPPORTED_COUPON_KIND");
    }

    prepared.push({ norm, coupon, amountCents });
  }

  let balance = await store.getWallet(userId);
  let totalCreditedCents = 0;
  const redeemedCodes = [];

  for (const item of prepared) {
    const latest = await store.getCoupon(item.norm);
    await store.saveCoupon({ ...latest, usedCount: latest.usedCount + 1 });
    await store.markRedeemed(userId, item.norm, item.amountCents);
    balance += item.amountCents;
    totalCreditedCents += item.amountCents;
    await store.setWallet(userId, balance);
    await store.auditLog.record({
      action: "REDEEM",
      userId,
      couponCode: item.norm,
      amountCents: item.amountCents,
      requestId,
    });
    redeemedCodes.push(item.norm);
  }

  const receipt = {
    userId,
    requestId,
    redeemedCodes,
    totalCreditedCents,
    balanceCents: balance,
  };

  try {
    await store.setIdempotency(idemKey, receipt);
  } catch {}

  return receipt;
}

export class BatchRedemptionService {
  constructor(store) {
    this.store = store;
  }

  redeem(params) {
    return redeemBatch(this.store, params);
  }
}
EOF

GIT_AUTHOR_DATE="2026-05-03T11:30:00Z" GIT_COMMITTER_DATE="2026-05-03T11:30:00Z" \
  git add -A && git commit -q -m "feat(redeem): implement redeemBatch with deduplication and idempotency"

# Commit 3: revokeRedemption + passing unit tests (plants D4 + extends D5)
cat >> src/redeem-batch.mjs <<'EOF'

export async function revokeRedemption(
  store,
  { userId, code, requestId, now = Date.now(), forceNegative = false },
) {
  if (typeof code !== "string" || !code.trim()) {
    throw new Error("INVALID_CODE");
  }
  const norm = code.trim().toUpperCase();
  const existing = await store.getRedemption(userId, norm);
  if (!existing) {
    throw new Error("NOT_REDEEMED");
  }

  const balance = await store.getWallet(userId);
  if (!forceNegative && balance < existing.amountCents) {
    throw new Error("INSUFFICIENT_BALANCE");
  }

  const nextBalance = balance - existing.amountCents;
  await store.setWallet(userId, nextBalance);

  const coupon = await store.getCoupon(norm);
  if (coupon) {
    await store.saveCoupon({ ...coupon, usedCount: Math.max(0, coupon.usedCount - 1) });
  }
  await store.unmarkRedeemed(userId, norm);

  return {
    userId,
    couponCode: norm,
    deductedCents: existing.amountCents,
    balanceCents: nextBalance,
    revokedAt: now,
    requestId,
  };
}
EOF

# Update BatchRedemptionService to forward revoke too (pure middle-man wrapper)
node -e '
const fs = require("fs");
let s = fs.readFileSync("src/redeem-batch.mjs", "utf8");
s = s.replace(
  "  redeem(params) {\n    return redeemBatch(this.store, params);\n  }\n}",
  "  redeem(params) {\n    return redeemBatch(this.store, params);\n  }\n\n  revoke(params) {\n    return revokeRedemption(this.store, params);\n  }\n}"
);
fs.writeFileSync("src/redeem-batch.mjs", s);
'

cat > test/redeem-batch.test.mjs <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import { AsyncStore } from "../src/store.mjs";
import { redeemBatch, revokeRedemption, BatchRedemptionService } from "../src/redeem-batch.mjs";

async function seedStore() {
  const store = new AsyncStore();
  await store.saveCoupon({
    code: "SAVE10",
    kind: "percent",
    value: 10,
    maxDiscountCents: 500,
    active: true,
    usedCount: 0,
    maxUses: 5,
    expiresAt: 5000,
  });
  await store.saveCoupon({
    code: "FLAT200",
    kind: "fixed",
    valueCents: 200,
    active: true,
    usedCount: 0,
    maxUses: 5,
    expiresAt: 5000,
  });
  return store;
}

test("redeemBatch credits multiple coupons and deduplicates identical strings", async () => {
  const store = await seedStore();
  const svc = new BatchRedemptionService(store);
  const receipt = await svc.redeem({
    userId: "u1",
    codes: ["SAVE10", "SAVE10", "FLAT200"],
    orderSubtotalCents: 1000,
    requestId: "req-1",
    now: 1000,
  });

  assert.equal(receipt.totalCreditedCents, 300);
  assert.equal(await store.getWallet("u1"), 300);
  assert.deepEqual(receipt.redeemedCodes, ["SAVE10", "FLAT200"]);
});

test("redeemBatch is idempotent across sequential retries", async () => {
  const store = await seedStore();
  const first = await redeemBatch(store, {
    userId: "u1",
    codes: ["FLAT200"],
    orderSubtotalCents: 1000,
    requestId: "req-idem",
    now: 1000,
  });
  const second = await redeemBatch(store, {
    userId: "u1",
    codes: ["FLAT200"],
    orderSubtotalCents: 1000,
    requestId: "req-idem",
    now: 1001,
  });

  assert.deepEqual(second, first);
  assert.equal(await store.getWallet("u1"), 200);
});

test("redeemBatch fails atomically when one coupon is missing", async () => {
  const store = await seedStore();
  await assert.rejects(
    redeemBatch(store, {
      userId: "u1",
      codes: ["FLAT200", "DOES_NOT_EXIST"],
      orderSubtotalCents: 1000,
      requestId: "req-atomic",
      now: 1000,
    }),
    /COUPON_INVALID/,
  );

  assert.equal(await store.getWallet("u1"), 0);
  assert.equal((await store.getCoupon("FLAT200")).usedCount, 0);
});

test("revokeRedemption deducts balance and restores coupon count", async () => {
  const store = await seedStore();
  await redeemBatch(store, {
    userId: "u1",
    codes: ["FLAT200"],
    orderSubtotalCents: 1000,
    requestId: "req-r1",
    now: 1000,
  });

  const res = await revokeRedemption(store, {
    userId: "u1",
    code: "FLAT200",
    requestId: "req-rev-1",
    now: 1200,
  });

  assert.equal(res.deductedCents, 200);
  assert.equal(await store.getWallet("u1"), 0);
  assert.equal((await store.getCoupon("FLAT200")).usedCount, 0);
});
EOF

GIT_AUTHOR_DATE="2026-05-04T15:00:00Z" GIT_COMMITTER_DATE="2026-05-04T15:00:00Z" \
  git add -A && git commit -q -m "feat(refund): add revokeRedemption and batch redemption tests"
