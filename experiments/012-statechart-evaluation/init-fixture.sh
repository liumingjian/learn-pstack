#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 <target-dir>" >&2
  exit 2
fi

TARGET="$1"
mkdir -p "$TARGET/src" "$TARGET/test"

cat > "$TARGET/package.json" <<'EOF'
{
  "name": "payout-release-fixture",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "scripts": {
    "test": "node --disable-warning=ExperimentalWarning --test test/*.test.ts"
  }
}
EOF

cat > "$TARGET/README.md" <<'EOF'
# Payout Release Service (Fixture)

Small TypeScript state-machine fixture for evaluating `statechart` (Experiment 012).

## Stakeholder Rules (Agreed with Product)

1. **No charge after cancel (`NoChargeAfterCancel`)**: Once the user has cancelled an order, money is never captured (`chargedCents === 0`) and the order never returns to `captured`.
2. **Never stuck retrying (`NoStuckRetrying`)**: An order never enters a state where it is still marked `retrying` yet no available action (`retryCapture`, `captureOrder`, or `cancelOrder`) can advance or finish it.

## Run Tests

```sh
npm test
```
EOF

cat > "$TARGET/src/store.ts" <<'EOF'
export type OrderStatus =
  | "pending"
  | "authorizing"
  | "retrying"
  | "captured"
  | "cancelled"
  | "failed";

export interface Order {
  id: string;
  amountCents: number;
  status: OrderStatus;
  retries: number;
  chargedCents: number;
  lastError: string | null;
}

export class OrderStore {
  private readonly orders = new Map<string, Order>();

  create(id: string, amountCents: number): Order {
    const order: Order = {
      id,
      amountCents,
      status: "pending",
      retries: 0,
      chargedCents: 0,
      lastError: null,
    };
    this.orders.set(id, order);
    return { ...order };
  }

  async load(id: string): Promise<Order> {
    const order = this.orders.get(id);
    if (!order) throw new Error(`Order not found: ${id}`);
    return { ...order };
  }

  async save(order: Order): Promise<void> {
    this.orders.set(order.id, { ...order });
  }
}
EOF

cat > "$TARGET/src/gateway.ts" <<'EOF'
export type GatewayOutcome =
  | { kind: "settled" }
  | { kind: "declined"; reason: string }
  | { kind: "timeout" };

export interface PaymentGateway {
  capture(orderId: string, amountCents: number): Promise<GatewayOutcome>;
}
EOF

cat > "$TARGET/src/payout.ts" <<'EOF'
import type { PaymentGateway } from "./gateway.ts";
import type { Order, OrderStore } from "./store.ts";

export const MAX_RETRIES = 2;

export interface ActionResult {
  ok: boolean;
  status: Order["status"];
  retryable?: boolean;
}

export class PayoutService {
  private readonly store: OrderStore;
  private readonly gateway: PaymentGateway;

  constructor(store: OrderStore, gateway: PaymentGateway) {
    this.store = store;
    this.gateway = gateway;
  }

  async startAuthorization(orderId: string): Promise<ActionResult> {
    const order = await this.store.load(orderId);
    if (order.status !== "pending") {
      return { ok: false, status: order.status };
    }
    order.status = "authorizing";
    await this.store.save(order);
    return { ok: true, status: order.status };
  }

  async captureOrder(orderId: string): Promise<ActionResult> {
    const snapshot = await this.store.load(orderId);
    if (snapshot.status !== "authorizing") {
      return { ok: false, status: snapshot.status };
    }

    const outcome = await this.gateway.capture(snapshot.id, snapshot.amountCents);

    if (outcome.kind === "settled") {
      snapshot.status = "captured";
      snapshot.chargedCents = snapshot.amountCents;
      snapshot.lastError = null;
      await this.store.save(snapshot);
      return { ok: true, status: snapshot.status };
    }

    if (outcome.kind === "declined") {
      snapshot.status = "failed";
      snapshot.lastError = outcome.reason;
      await this.store.save(snapshot);
      return { ok: false, status: snapshot.status, retryable: false };
    }

    // Timeout path: schedule retry.
    snapshot.retries += 1;
    snapshot.status = "retrying";
    snapshot.lastError = "timeout";
    await this.store.save(snapshot);
    return { ok: false, status: snapshot.status, retryable: snapshot.retries < MAX_RETRIES };
  }

  async retryCapture(orderId: string): Promise<ActionResult> {
    const snapshot = await this.store.load(orderId);
    if (snapshot.status !== "retrying" || snapshot.retries >= MAX_RETRIES) {
      return { ok: false, status: snapshot.status, retryable: false };
    }

    const outcome = await this.gateway.capture(snapshot.id, snapshot.amountCents);

    if (outcome.kind === "settled") {
      snapshot.status = "captured";
      snapshot.chargedCents = snapshot.amountCents;
      snapshot.lastError = null;
      await this.store.save(snapshot);
      return { ok: true, status: snapshot.status };
    }

    if (outcome.kind === "declined") {
      snapshot.status = "failed";
      snapshot.lastError = outcome.reason;
      await this.store.save(snapshot);
      return { ok: false, status: snapshot.status, retryable: false };
    }

    snapshot.retries += 1;
    snapshot.lastError = "timeout";
    if (snapshot.retries < MAX_RETRIES) {
      snapshot.status = "retrying";
      await this.store.save(snapshot);
      return { ok: false, status: snapshot.status, retryable: true };
    }

    // Exhausted retries: record last timeout error.
    await this.store.save(snapshot);
    return { ok: false, status: snapshot.status, retryable: false };
  }

  async cancelOrder(orderId: string): Promise<ActionResult> {
    const order = await this.store.load(orderId);
    if (order.status !== "pending" && order.status !== "authorizing") {
      return { ok: false, status: order.status };
    }
    order.status = "cancelled";
    order.lastError = null;
    await this.store.save(order);
    return { ok: true, status: order.status };
  }
}
EOF

cat > "$TARGET/test/payout.test.ts" <<'EOF'
import assert from "node:assert/strict";
import { test } from "node:test";
import type { PaymentGateway } from "../src/gateway.ts";
import { PayoutService } from "../src/payout.ts";
import { OrderStore } from "../src/store.ts";

test("happy path captures an authorized order", async () => {
  const store = new OrderStore();
  store.create("ord-1", 4500);
  const gateway: PaymentGateway = {
    async capture() {
      return { kind: "settled" };
    },
  };
  const service = new PayoutService(store, gateway);

  assert.equal((await service.startAuthorization("ord-1")).ok, true);
  const res = await service.captureOrder("ord-1");
  assert.equal(res.ok, true);
  assert.equal(res.status, "captured");

  const finalOrder = await store.load("ord-1");
  assert.equal(finalOrder.chargedCents, 4500);
});

test("cancels a pending order without charging", async () => {
  const store = new OrderStore();
  store.create("ord-2", 2000);
  const gateway: PaymentGateway = {
    async capture() {
      return { kind: "settled" };
    },
  };
  const service = new PayoutService(store, gateway);

  const res = await service.cancelOrder("ord-2");
  assert.equal(res.ok, true);
  assert.equal(res.status, "cancelled");

  const finalOrder = await store.load("ord-2");
  assert.equal(finalOrder.chargedCents, 0);
});
EOF

git -C "$TARGET" init -q -b main
git -C "$TARGET" config user.name "Fixture Author"
git -C "$TARGET" config user.email "fixture@example.invalid"
git -C "$TARGET" add -A
git -C "$TARGET" commit -q -m "feat: initial payout release service"
