#!/usr/bin/env bash
set -euo pipefail

# Builds a self-contained deterministic 5-commit git repo fixture for
# Experiment 006 (teach / how / why vs Matt teach / research).
# Usage: ./init-fixture.sh <target-dir>

TARGET_DIR="${1:?usage: init-fixture.sh <target-dir>}"
mkdir -p "$TARGET_DIR"
cd "$TARGET_DIR"

git init -q -b main
git config user.name "Fixture Author"
git config user.email "author@example.invalid"

mkdir -p src

# --- Commit 1: Initial minimal relay ---
cat > package.json <<'EOF'
{
  "name": "webhook-relay-fixture",
  "version": "1.0.0",
  "type": "module",
  "scripts": {
    "test": "node --test"
  }
}
EOF

cat > src/retry-policy.mjs <<'EOF'
export const MAX_RETRIES = 3;
export const BASE_DELAY_MS = 1000;

export function nextDelayMs(attempt) {
  return BASE_DELAY_MS * attempt;
}

export function isRetryableStatus(status) {
  return status >= 500 || status === 429;
}
EOF

cat > src/queue.mjs <<'EOF'
export class EventQueue {
  constructor() {
    this.items = [];
  }

  enqueue(event) {
    this.items.push({ ...event, attempts: event.attempts ?? 0 });
  }

  dequeueBatch(limit = 10) {
    return this.items.splice(0, limit);
  }

  size() {
    return this.items.length;
  }
}
EOF

cat > src/dispatcher.mjs <<'EOF'
import { MAX_RETRIES, nextDelayMs, isRetryableStatus } from "./retry-policy.mjs";

export async function dispatchBatch(queue, transport, clock = { now: () => Date.now() }) {
  const batch = queue.dequeueBatch();
  const results = [];

  for (const event of batch) {
    const res = await transport.send(event);
    if (res.status >= 200 && res.status < 300) {
      results.push({ id: event.id, outcome: "delivered" });
      continue;
    }

    const nextAttempt = event.attempts + 1;
    if (isRetryableStatus(res.status) && nextAttempt <= MAX_RETRIES) {
      queue.enqueue({
        ...event,
        attempts: nextAttempt,
        notBeforeMs: clock.now() + nextDelayMs(nextAttempt),
      });
      results.push({ id: event.id, outcome: "requeued", nextAttempt });
    } else {
      results.push({ id: event.id, outcome: "dropped", status: res.status });
    }
  }

  return results;
}
EOF

GIT_AUTHOR_DATE="2026-01-10T10:00:00Z" GIT_COMMITTER_DATE="2026-01-10T10:00:00Z" \
  git add -A && git commit -q -m "feat: initial webhook relay with linear retry"

# --- Commit 2: Bump MAX_RETRIES to 5 with explicit documented rationale ---
cat > src/retry-policy.mjs <<'EOF'
export const MAX_RETRIES = 5;
export const BASE_DELAY_MS = 1000;
export const MAX_DELAY_MS = 16000;

export function nextDelayMs(attempt) {
  const exp = BASE_DELAY_MS * Math.pow(2, Math.max(0, attempt - 1));
  return Math.min(exp, MAX_DELAY_MS);
}

export function isRetryableStatus(status) {
  return status >= 500 || status === 429;
}
EOF

GIT_AUTHOR_DATE="2026-02-04T14:20:00Z" GIT_COMMITTER_DATE="2026-02-04T14:20:00Z" \
  git add -A && git commit -q -m "fix(retry): raise MAX_RETRIES to 5 with capped exponential backoff" \
  -m "Partner gateway returns HTTP 503 during rolling deploys (~25s window).
With 3 linear attempts we gave up after 6s and dropped 14% of webhook events.
5 attempts with 1s/2s/4s/8s/16s (31s total) bridges the deploy window.
Rejected 6+ attempts because the partner's idempotency cache expires at 60s
and staging runs saw duplicate billing deliveries beyond 5 retries."

# --- Commit 3: Add JITTER_RATIO (explained) and BATCH_SIZE=25 (deliberately unexplained) ---
cat > src/retry-policy.mjs <<'EOF'
export const MAX_RETRIES = 5;
export const BASE_DELAY_MS = 1000;
export const MAX_DELAY_MS = 16000;
export const JITTER_RATIO = 0.2;

export function nextDelayMs(attempt, rng = Math.random) {
  const exp = BASE_DELAY_MS * Math.pow(2, Math.max(0, attempt - 1));
  const capped = Math.min(exp, MAX_DELAY_MS);
  const offset = capped * JITTER_RATIO * (rng() * 2 - 1);
  return Math.max(0, Math.round(capped + offset));
}

export function isRetryableStatus(status) {
  return status >= 500 || status === 429;
}
EOF

cat > src/dispatcher.mjs <<'EOF'
import { MAX_RETRIES, nextDelayMs, isRetryableStatus } from "./retry-policy.mjs";

export const BATCH_SIZE = 25;

export async function dispatchBatch(queue, transport, clock = { now: () => Date.now() }) {
  const batch = queue.dequeueBatch(BATCH_SIZE);
  const results = [];

  for (const event of batch) {
    const res = await transport.send(event);
    if (res.status >= 200 && res.status < 300) {
      results.push({ id: event.id, outcome: "delivered" });
      continue;
    }

    const nextAttempt = event.attempts + 1;
    if (isRetryableStatus(res.status) && nextAttempt <= MAX_RETRIES) {
      queue.enqueue({
        ...event,
        attempts: nextAttempt,
        notBeforeMs: clock.now() + nextDelayMs(nextAttempt),
      });
      results.push({ id: event.id, outcome: "requeued", nextAttempt });
    } else {
      results.push({ id: event.id, outcome: "dropped", status: res.status });
    }
  }

  return results;
}
EOF

GIT_AUTHOR_DATE="2026-03-12T09:15:00Z" GIT_COMMITTER_DATE="2026-03-12T09:15:00Z" \
  git add -A && git commit -q -m "perf(retry): add 20% jitter to avoid synchronized retry storms" \
  -m "After a partner gateway outage recovered, queued retries fired in lockstep
and tripped the partner's burst limiter. Adding +/-20% jitter spreads the wave
without pushing total retry duration near the 60s idempotency cutoff."

# --- Commit 4: Honor Retry-After on 429 and explicitly drop 422/400 ---
cat > src/dispatcher.mjs <<'EOF'
import { MAX_RETRIES, nextDelayMs, isRetryableStatus } from "./retry-policy.mjs";

export const BATCH_SIZE = 25;

function retryDelayFromResponse(res, nextAttempt) {
  const retryAfterSec = Number(res.headers?.["retry-after"]);
  if (res.status === 429 && Number.isFinite(retryAfterSec) && retryAfterSec > 0) {
    return retryAfterSec * 1000;
  }
  return nextDelayMs(nextAttempt);
}

export async function dispatchBatch(queue, transport, clock = { now: () => Date.now() }) {
  const batch = queue.dequeueBatch(BATCH_SIZE);
  const results = [];

  for (const event of batch) {
    const res = await transport.send(event);
    if (res.status >= 200 && res.status < 300) {
      results.push({ id: event.id, outcome: "delivered" });
      continue;
    }

    const nextAttempt = event.attempts + 1;
    if (isRetryableStatus(res.status) && nextAttempt <= MAX_RETRIES) {
      queue.enqueue({
        ...event,
        attempts: nextAttempt,
        notBeforeMs: clock.now() + retryDelayFromResponse(res, nextAttempt),
      });
      results.push({ id: event.id, outcome: "requeued", nextAttempt });
    } else {
      queue.recordDeadLetter?.(event, res.status);
      results.push({ id: event.id, outcome: "dead-lettered", status: res.status });
    }
  }

  return results;
}
EOF

GIT_AUTHOR_DATE="2026-04-18T16:40:00Z" GIT_COMMITTER_DATE="2026-04-18T16:40:00Z" \
  git add -A && git commit -q -m "fix(dispatcher): honor Retry-After on 429 and route non-retryable errors to dead-letter" \
  -m "Bad client schema deploys sent HTTP 422 payloads that would never succeed;
routing non-retryable 4xx directly to dead-letter prevents queue starvation,
while 429 honors the partner Retry-After header when present."

# --- Commit 5: Separate pending and dead-letter buffers with sparse commit note ---
cat > src/queue.mjs <<'EOF'
export const MAX_DEAD_LETTER = 200;

export class EventQueue {
  constructor() {
    this.pending = [];
    this.deadLetters = [];
  }

  enqueue(event) {
    this.pending.push({ ...event, attempts: event.attempts ?? 0 });
  }

  dequeueBatch(limit = 10, nowMs = Date.now()) {
    const ready = [];
    const deferred = [];
    for (const item of this.pending) {
      if (ready.length < limit && (item.notBeforeMs ?? 0) <= nowMs) {
        ready.push(item);
      } else {
        deferred.push(item);
      }
    }
    this.pending = deferred;
    return ready;
  }

  recordDeadLetter(event, status) {
    this.deadLetters.push({ ...event, finalStatus: status });
    if (this.deadLetters.length > MAX_DEAD_LETTER) {
      this.deadLetters.shift();
    }
  }

  size() {
    return this.pending.length;
  }
}
EOF

GIT_AUTHOR_DATE="2026-05-02T11:05:00Z" GIT_COMMITTER_DATE="2026-05-02T11:05:00Z" \
  git add -A && git commit -q -m "refactor(queue): tidy queue storage and honor notBeforeMs"
