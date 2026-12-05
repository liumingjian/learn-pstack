import test from "node:test";
import assert from "node:assert/strict";
import { createOrder, transitionOrder, isOrderClosed } from "../src/ledger.js";
import { nextActions, statusLabel } from "../src/status.js";

test("createOrder applies promo discount and tax", () => {
  const order = createOrder({
    id: "ord-1",
    items: [{ sku: "A", priceCents: 5000, qty: 2 }],
    promoCode: "SAVE10",
    taxRate: 0.1,
  });
  assert.equal(order.discountCents, 1000);
  assert.equal(order.totalCents, 9900);
});

test("transitionOrder enforces lifecycle rules", () => {
  const order = createOrder({
    id: "ord-2",
    items: [{ sku: "B", priceCents: 1000, qty: 1 }],
  });
  transitionOrder(order, "paid");
  assert.equal(isOrderClosed(order), false);
  transitionOrder(order, "refunded");
  assert.equal(isOrderClosed(order), true);
  assert.throws(() => transitionOrder(order, "packed"));
});

test("status helpers return expected labels and actions", () => {
  assert.deepEqual(nextActions("pending"), ["pay", "cancel"]);
  assert.equal(statusLabel("shipped"), "Shipped");
});
