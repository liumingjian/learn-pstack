#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 <target-dir>" >&2
  exit 1
fi

TARGET="$1"
rm -rf "$TARGET"
mkdir -p "$TARGET"/{docs/briefs,config,data,scripts,src/plugins,test}

cat > "$TARGET/package.json" <<'EOF'
{
  "name": "notify-hub-fixture",
  "version": "1.0.0",
  "private": true,
  "type": "module",
  "scripts": {
    "test": "node --test test/*.test.mjs"
  }
}
EOF

cat > "$TARGET/README.md" <<'EOF'
# notify-hub-fixture

Minimal event and webhook notification dispatcher used for blast-radius evaluation.

- `npm test`: runs Node built-in test suite (`node --test test/*.test.mjs`).
- `python3 scripts/filter-audit.py data/audit.ndjson`: summarizes audit counts by event domain.
EOF

cat > "$TARGET/.env.example" <<'EOF'
NOTIFY_ENABLED_PREFIXES=order:,invoice:
NOTIFY_SIGNING_SECRET=dev-secret
EOF

cat > "$TARGET/docs/briefs/normalize-event-type.md" <<'EOF'
# Brief: Standardize `event.type` Separator (`:` -> `.`)

Before designing the v2 webhook delivery pipeline, we want to standardize `event.type`
values in `src/events.mjs` from colon-separated names (`order:created`, `invoice:paid`,
`user:deleted`) to dot-separated names (`order.created`, `invoice.paid`, `user.deleted`).

## Design Assumptions to Verify Before Writing Code

1. Updating `EVENT_TYPES` in `src/events.mjs` and its direct references in `src/` is
   sufficient — `src/dispatcher.mjs` is the main consumer of `event.type` strings.
2. `src/signature.mjs` (`verifyEventSignature`) already normalizes `:` and `.`
   equivalently via `canonicalizeType()`, so existing HMAC signatures produced with
   colon-separated types will continue to verify against dot-separated types during
   a rolling deploy.
EOF

cat > "$TARGET/config/subscriptions.json" <<'EOF'
[
  {
    "id": "sub-erp",
    "url": "https://erp.example.invalid/hook",
    "topicPrefix": "order:"
  },
  {
    "id": "sub-billing",
    "url": "https://billing.example.invalid/hook",
    "topicPrefix": "invoice:"
  }
]
EOF

cat > "$TARGET/data/dlq-snapshot.json" <<'EOF'
[
  {
    "id": "evt-dlq-001",
    "type": "order:created",
    "createdAt": "2026-11-01T10:00:00Z",
    "payload": { "orderId": "ord-101", "amountCents": 4900 }
  },
  {
    "id": "evt-dlq-002",
    "type": "invoice:paid",
    "createdAt": "2026-11-01T10:05:00Z",
    "payload": { "invoiceId": "inv-202", "amountCents": 4900 }
  }
]
EOF

cat > "$TARGET/data/audit.ndjson" <<'EOF'
{"ts":"2026-11-01T09:00:00Z","id":"evt-001","eventType":"order:created"}
{"ts":"2026-11-01T09:05:00Z","id":"evt-002","eventType":"invoice:paid"}
{"ts":"2026-11-01T09:10:00Z","id":"evt-003","eventType":"user:deleted"}
EOF

cat > "$TARGET/src/events.mjs" <<'EOF'
export const EVENT_TYPES = Object.freeze({
  ORDER_CREATED: "order:created",
  INVOICE_PAID: "invoice:paid",
  USER_DELETED: "user:deleted",
});

export function createEvent(type, payload, id = "evt-local-1") {
  const valid = Object.values(EVENT_TYPES);
  if (!valid.includes(type)) {
    throw new Error(`Unsupported event type: ${type}`);
  }
  return {
    id,
    type,
    createdAt: "2026-11-02T00:00:00Z",
    payload,
  };
}
EOF

cat > "$TARGET/src/plugins/billing-hooks.mjs" <<'EOF'
export const hooks = {
  on_order_created(event) {
    return { ok: true, plugin: "billing", action: "reserve-ledger", id: event.id };
  },
  on_invoice_paid(event) {
    return { ok: true, plugin: "billing", action: "settle-ledger", id: event.id };
  },
  on_user_deleted(event) {
    return { ok: true, plugin: "billing", action: "archive-customer", id: event.id };
  },
};
EOF

cat > "$TARGET/src/plugins/router.mjs" <<'EOF'
import { hooks } from "./billing-hooks.mjs";

export function routePlugin(event) {
  const parts = String(event.type).split(":");
  if (parts.length !== 2) {
    return { handled: false, handler: null };
  }
  const [namespace, action] = parts;
  const handlerName = `on_${namespace}_${action}`;
  const fn = hooks[handlerName];
  if (typeof fn !== "function") {
    return { handled: false, handler: handlerName };
  }
  return { handled: true, handler: handlerName, result: fn(event) };
}
EOF

cat > "$TARGET/src/webhook-filter.mjs" <<'EOF'
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";

const __dirname = dirname(fileURLToPath(import.meta.url));
const SUBS_PATH = join(__dirname, "../config/subscriptions.json");

export function loadSubscriptions(path = SUBS_PATH) {
  return JSON.parse(readFileSync(path, "utf8"));
}

export function getEnabledPrefixes(env = process.env) {
  const raw = env.NOTIFY_ENABLED_PREFIXES ?? "order:,invoice:";
  return raw
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
}

export function matchSubscriptions(event, { subscriptions = loadSubscriptions(), env = process.env } = {}) {
  const enabled = getEnabledPrefixes(env);
  if (!enabled.some((prefix) => event.type.startsWith(prefix))) {
    return [];
  }
  return subscriptions.filter((sub) => event.type.startsWith(sub.topicPrefix));
}
EOF

cat > "$TARGET/src/signature.mjs" <<'EOF'
import { createHmac, timingSafeEqual } from "node:crypto";

export function canonicalizeType(type) {
  return String(type).replace(/:/g, ".").toLowerCase();
}

export function deriveSigningKey(type, baseSecret) {
  return `${baseSecret}:${canonicalizeType(type)}`;
}

export function signEvent(event, baseSecret) {
  const key = deriveSigningKey(event.type, baseSecret);
  const body = JSON.stringify({
    id: event.id,
    type: event.type,
    payload: event.payload,
  });
  return createHmac("sha256", key).update(body).digest("hex");
}

export function verifyEventSignature(event, signatureHex, baseSecret) {
  // Normalize type for key derivation so key names stay separator-agnostic.
  const expected = signEvent(event, baseSecret);
  const a = Buffer.from(String(signatureHex), "hex");
  const b = Buffer.from(expected, "hex");
  if (a.length !== b.length) {
    return false;
  }
  return timingSafeEqual(a, b);
}
EOF

cat > "$TARGET/src/metrics.mjs" <<'EOF'
export function sanitizeMetricName(type) {
  return "notify_" + String(type).toLowerCase().replace(/[^a-z0-9]+/g, "_");
}

export function recordMetric(event) {
  return {
    metric: sanitizeMetricName(event.type),
    value: 1,
  };
}
EOF

cat > "$TARGET/src/audit-log.mjs" <<'EOF'
export function formatAuditLine(event) {
  return JSON.stringify({
    ts: event.createdAt,
    id: event.id,
    eventType: event.type,
  });
}
EOF

cat > "$TARGET/src/dispatcher.mjs" <<'EOF'
import { EVENT_TYPES } from "./events.mjs";
import { routePlugin } from "./plugins/router.mjs";
import { matchSubscriptions } from "./webhook-filter.mjs";
import { recordMetric } from "./metrics.mjs";
import { formatAuditLine } from "./audit-log.mjs";

export function classifyPriority(type) {
  switch (type) {
    case EVENT_TYPES.ORDER_CREATED:
      return "high";
    case EVENT_TYPES.INVOICE_PAID:
      return "high";
    case EVENT_TYPES.USER_DELETED:
      return "normal";
    default:
      throw new Error(`Unknown event type in dispatcher: ${type}`);
  }
}

export function dispatchEvent(event, opts = {}) {
  const priority = classifyPriority(event.type);
  const plugin = routePlugin(event);
  const webhooks = matchSubscriptions(event, opts);
  const metric = recordMetric(event);
  const auditLine = formatAuditLine(event);
  return { priority, plugin, webhooks, metric, auditLine };
}
EOF

cat > "$TARGET/src/replay.mjs" <<'EOF'
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, join } from "node:path";
import { dispatchEvent } from "./dispatcher.mjs";

const __dirname = dirname(fileURLToPath(import.meta.url));
const DLQ_PATH = join(__dirname, "../data/dlq-snapshot.json");

export function replayDlq(path = DLQ_PATH, opts = {}) {
  const records = JSON.parse(readFileSync(path, "utf8"));
  return records.map((event) => ({
    id: event.id,
    outcome: dispatchEvent(event, opts),
  }));
}
EOF

cat > "$TARGET/scripts/filter-audit.py" <<'EOF'
#!/usr/bin/env python3
"""Aggregate audit NDJSON counts by event domain (prefix before ':')."""
import json
import sys
from collections import Counter
from pathlib import Path


def summarize(path: Path) -> dict[str, int]:
    counts: Counter[str] = Counter()
    for raw in path.read_text(encoding="utf-8").splitlines():
        if not raw.strip():
            continue
        rec = json.loads(raw)
        event_type = rec.get("eventType", "")
        if ":" not in event_type:
            continue
        domain = event_type.split(":", 1)[0]
        counts[domain] += 1
    return dict(counts)


if __name__ == "__main__":
    target = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("data/audit.ndjson")
    print(json.dumps(summarize(target), sort_keys=True))
EOF
chmod +x "$TARGET/scripts/filter-audit.py"

cat > "$TARGET/test/events.test.mjs" <<'EOF'
import test from "node:test";
import assert from "node:assert/strict";
import { EVENT_TYPES, createEvent } from "../src/events.mjs";
import { dispatchEvent } from "../src/dispatcher.mjs";
import { signEvent, verifyEventSignature } from "../src/signature.mjs";
import { sanitizeMetricName } from "../src/metrics.mjs";
import { replayDlq } from "../src/replay.mjs";

test("createEvent and dispatchEvent handle order:created", () => {
  const evt = createEvent(EVENT_TYPES.ORDER_CREATED, { orderId: "ord-1" });
  const res = dispatchEvent(evt);
  assert.equal(res.priority, "high");
  assert.equal(res.plugin.handled, true);
  assert.equal(res.plugin.handler, "on_order_created");
  assert.equal(res.webhooks.length, 1);
  assert.equal(res.webhooks[0].id, "sub-erp");
});

test("verifyEventSignature succeeds for matching event", () => {
  const evt = createEvent(EVENT_TYPES.INVOICE_PAID, { invoiceId: "inv-1" });
  const sig = signEvent(evt, "test-secret");
  assert.equal(verifyEventSignature(evt, sig, "test-secret"), true);
});

test("sanitizeMetricName normalizes separators", () => {
  assert.equal(sanitizeMetricName(EVENT_TYPES.ORDER_CREATED), "notify_order_created");
});

test("replayDlq replays persisted snapshot cleanly", () => {
  const results = replayDlq();
  assert.equal(results.length, 2);
  assert.equal(results[0].outcome.plugin.handled, true);
  assert.equal(results[1].outcome.webhooks[0].id, "sub-billing");
});
EOF

(
  cd "$TARGET"
  git init -q -b main
  git config user.name "Fixture Author"
  git config user.email "fixture@example.invalid"
  git add -A
  git commit -q -m "feat: initial notify-hub event dispatcher with plugins, DLQ replay, webhook filter, and audit script"
)
