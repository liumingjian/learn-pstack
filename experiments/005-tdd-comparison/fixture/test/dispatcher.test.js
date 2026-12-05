import test from "node:test";
import assert from "node:assert/strict";
import { createDispatcher } from "../src/dispatcher.js";

test("delivers a notification once and records it in history", async () => {
  const delivered = [];
  const dispatcher = createDispatcher({
    transport: {
      async deliver(event) {
        delivered.push(event);
      },
    },
    clock: () => 1_000,
  });

  const result = await dispatcher.send({
    id: "evt-1",
    recipient: "alice@example.com",
    message: "Welcome",
  });

  assert.deepEqual(result, { status: "delivered", attempts: 1, id: "evt-1" });
  assert.equal(delivered.length, 1);
  assert.deepEqual(dispatcher.getHistory(), [
    {
      id: "evt-1",
      recipient: "alice@example.com",
      message: "Welcome",
      deliveredAt: 1_000,
    },
  ]);
});

test("skips duplicate event ids after delivery", async () => {
  let calls = 0;
  const dispatcher = createDispatcher({
    transport: {
      async deliver() {
        calls += 1;
      },
    },
    clock: () => 2_000,
  });

  const event = {
    id: "evt-2",
    recipient: "bob@example.com",
    message: "Receipt",
  };

  const first = await dispatcher.send(event);
  const second = await dispatcher.send(event);

  assert.equal(first.status, "delivered");
  assert.deepEqual(second, { status: "duplicate", attempts: 0, id: "evt-2" });
  assert.equal(calls, 1);
  assert.equal(dispatcher.getHistory().length, 1);
});
