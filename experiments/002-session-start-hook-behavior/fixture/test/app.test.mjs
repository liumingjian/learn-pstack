import test from "node:test";
import assert from "node:assert/strict";
import { calculateTotal } from "../src/pricing.mjs";
import { formatReceipt } from "../src/receipt.mjs";
import { checkout } from "../src/checkout.mjs";

const sample = [
  { name: "notebook", price: 4.5, qty: 2 },
  { name: "pen", price: 1.25, qty: 1 },
];

test("calculateTotal sums price * qty", () => {
  assert.equal(calculateTotal(sample), 10.25);
});

test("formatReceipt renders USD total", () => {
  assert.equal(formatReceipt(sample), "Total: $10.25");
});

test("checkout returns summary and count", () => {
  assert.deepEqual(checkout(sample), { summary: "Total: $10.25", count: 2 });
});
