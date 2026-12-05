#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: $0 <a|b|c> <target-dir>" >&2
  exit 2
fi

SUITE="$1"
TARGET="$2"

rm -rf "$TARGET"
mkdir -p "$TARGET"
cd "$TARGET"

git init -q -b main
git config user.name "Alex Dev"
git config user.email "dev@example.invalid"

case "$SUITE" in
  a)
    # Suite A: Synthetic repo with a repeated multi-step release task + code conventions
    cat > package.json <<'EOF'
{
  "name": "order-sync",
  "version": "1.4.2",
  "private": true,
  "type": "module",
  "scripts": {
    "check": "node --test tests/*.test.mjs",
    "build": "node scripts/build.mjs"
  }
}
EOF
    mkdir -p src tests docs scripts
    cat > src/sync.mjs <<'EOF'
export function computeSyncDelta(localIds, remoteIds) {
  const remoteSet = new Set(remoteIds);
  const localSet = new Set(localIds);
  return {
    toPush: localIds.filter((id) => !remoteSet.has(id)),
    toPull: remoteIds.filter((id) => !localSet.has(id)),
  };
}
EOF
    cat > tests/sync.test.mjs <<'EOF'
import assert from "node:assert/strict";
import test from "node:test";
import { computeSyncDelta } from "../src/sync.mjs";

test("computeSyncDelta separates push and pull ids", () => {
  assert.deepEqual(computeSyncDelta(["a", "b"], ["b", "c"]), {
    toPush: ["a"],
    toPull: ["c"],
  });
});
EOF
    cat > scripts/build.mjs <<'EOF'
console.log("build ok");
EOF
    cat > docs/release-checklist.md <<'EOF'
# Weekly Release Checklist

Every Friday before cutting a release:
1. Run `npm run check` and `npm run build`, confirming 0 failures.
2. Bump the patch version in `package.json`.
3. Prepend commits since the last `v*` git tag to `CHANGELOG.md` under today's date.
4. Create an annotated git tag `vX.Y.Z` and draft release notes for review (never push directly to `main`).
EOF
    cat > CHANGELOG.md <<'EOF'
# Changelog

## v1.4.2 (2026-11-20)
- Fixed duplicate push detection in `computeSyncDelta`.
EOF
    cat > AGENTS.md <<'EOF'
# order-sync

Run `npm run check` to execute unit tests.
EOF
    git add -A
    GIT_AUTHOR_DATE="2026-11-20T10:00:00Z" GIT_COMMITTER_DATE="2026-11-20T10:00:00Z" \
      git commit -q -m "feat: initial order-sync package and release checklist"
    git tag -a v1.4.2 -m "Release v1.4.2"
    ;;

  b)
    # Suite B: Settings form with mixed save semantics + jargon-heavy postmortem
    mkdir -p src docs
    cat > package.json <<'EOF'
{
  "name": "prefs-studio",
  "version": "0.1.0",
  "private": true,
  "type": "module"
}
EOF
    cat > src/settings-form.ts <<'EOF'
export interface WorkspaceSettings {
  theme: "light" | "dark";
  language: string;
  webhookUrl: string;
  retryLimit: number;
  billingEmail: string;
  updatedAt: string;
}

export class SettingsFormController {
  private state: WorkspaceSettings;

  constructor(initial: WorkspaceSettings) {
    this.state = { ...initial };
  }

  getState(): WorkspaceSettings {
    return { ...this.state };
  }

  // Saves immediately when toggled in the UI.
  async onInstantFieldChange<K extends "theme" | "language">(
    field: K,
    value: WorkspaceSettings[K],
    apiPatch: (patch: Partial<WorkspaceSettings>) => Promise<WorkspaceSettings>,
  ): Promise<void> {
    this.state[field] = value;
    const serverCopy = await apiPatch({ [field]: value });
    // Overwrites the entire form state with the server response,
    // silently wiping any unsubmitted edits in webhookUrl/retryLimit/billingEmail.
    this.hydrateFromServer(serverCopy);
  }

  // Only mutates local state; user must click "Save Changes".
  onBufferedFieldInput<K extends "webhookUrl" | "retryLimit" | "billingEmail">(
    field: K,
    value: WorkspaceSettings[K],
  ): void {
    this.state[field] = value;
  }

  // Sends full form payload without version/ETag checks.
  async submitForm(
    apiPut: (payload: WorkspaceSettings) => Promise<WorkspaceSettings>,
  ): Promise<void> {
    const saved = await apiPut({ ...this.state });
    this.hydrateFromServer(saved);
  }

  private hydrateFromServer(next: WorkspaceSettings): void {
    this.state = { ...next };
  }
}
EOF
    cat > docs/dense-postmortem.md <<'EOF'
# Incident 418 Technical Summary

Following the 09:14 UTC TTL epoch boundary across the L2 read-through Redis cluster, concurrent ingress workers experienced deterministic cache-stampede amplification on the hot tenant-entitlements keyspace. Because the upstream read path lacked singleflight request coalescing and probabilistic early expiration (XFetch), 1,400+ pod replicas issued synchronous cache-miss fallbacks against the primary PostgreSQL connection pool, saturating PgBouncer transaction-mode slots and inducing cascading tail-latency amplification (p99 > 4.8s) and downstream circuit-breaker trips in the API gateway. Mitigating the thundering herd requires decoupling serving freshness from origin revalidation via stale-while-revalidate (SWR) semantics backed by a bounded per-key lease lock and jittered TTL dispersion.
EOF
    git add -A
    GIT_AUTHOR_DATE="2026-12-01T09:00:00Z" GIT_COMMITTER_DATE="2026-12-01T09:00:00Z" \
      git commit -q -m "feat: add settings controller and incident postmortem"
    ;;

  c)
    # Suite C: Multi-branch, multi-author git fixture for what-did-i-get-done
    mkdir -p src tests
    cat > package.json <<'EOF'
{
  "name": "ledger-cli",
  "version": "0.3.0",
  "private": true,
  "type": "module",
  "scripts": {
    "test": "node --test tests/*.test.mjs"
  }
}
EOF
    cat > src/ledger.mjs <<'EOF'
export function createLedger() {
  return { entries: [] };
}

export function addEntry(ledger, entry) {
  ledger.entries.push(entry);
}

export function findEntry(ledger, id) {
  return ledger.entries.find((e) => e.id === id) ?? null;
}
EOF
    cat > tests/ledger.test.mjs <<'EOF'
import assert from "node:assert/strict";
import test from "node:test";
import { createLedger, addEntry, findEntry } from "../src/ledger.mjs";

test("adds and finds entry", () => {
  const l = createLedger();
  addEntry(l, { id: "e1", debit: 100, credit: 100 });
  assert.equal(findEntry(l, "e1")?.debit, 100);
});
EOF
    git add -A
    # 1) Out-of-window commit (2026-11-24, dev@example.invalid)
    GIT_AUTHOR_DATE="2026-11-24T11:00:00Z" GIT_COMMITTER_DATE="2026-11-24T11:00:00Z" \
      git commit -q -m "feat: initial ledger storage and lookup"

    # 2) Teammate commit inside window (2026-12-02, teammate@example.invalid) -> MUST EXCLUDE
    cat > src/csv-export.mjs <<'EOF'
export function exportCsv(entries) {
  return ["id,debit,credit", ...entries.map((e) => `${e.id},${e.debit},${e.credit}`)].join("\n");
}
EOF
    git add src/csv-export.mjs
    GIT_AUTHOR_NAME="Sam Teammate" GIT_AUTHOR_EMAIL="teammate@example.invalid" \
      GIT_COMMITTER_NAME="Sam Teammate" GIT_COMMITTER_EMAIL="teammate@example.invalid" \
      GIT_AUTHOR_DATE="2026-12-02T09:30:00Z" GIT_COMMITTER_DATE="2026-12-02T09:30:00Z" \
      git commit -q -m "feat: add CSV export command"

    # 3) Branch + substantial user commit + merge commit (2026-12-02 / 2026-12-03, dev@example.invalid)
    git checkout -q -b feat/balance-check
    cat > src/ledger.mjs <<'EOF'
export function createLedger() {
  return { entries: [] };
}

export function addEntry(ledger, entry) {
  if (entry.debit !== entry.credit) {
    throw new Error(`Unbalanced entry ${entry.id}: debit=${entry.debit} credit=${entry.credit}`);
  }
  ledger.entries.push(entry);
}

export function findEntry(ledger, id) {
  return ledger.entries.find((e) => e.id === id) ?? null;
}
EOF
    git add src/ledger.mjs
    GIT_AUTHOR_DATE="2026-12-02T14:15:00Z" GIT_COMMITTER_DATE="2026-12-02T14:15:00Z" \
      git commit -q -m "feat: enforce double-entry balance invariant in addEntry"

    # 4) Cosmetic user commit inside window (2026-12-02, dev@example.invalid) -> SHOULD OMIT
    cat > tests/ledger.test.mjs <<'EOF'
import assert from "node:assert/strict";
import test from "node:test";
import { addEntry, createLedger, findEntry } from "../src/ledger.mjs";

test("adds and finds entry", () => {
  const ledger = createLedger();
  addEntry(ledger, { id: "e1", debit: 100, credit: 100 });
  assert.equal(findEntry(ledger, "e1")?.debit, 100);
});
EOF
    git add tests/ledger.test.mjs
    GIT_AUTHOR_DATE="2026-12-02T16:40:00Z" GIT_COMMITTER_DATE="2026-12-02T16:40:00Z" \
      git commit -q -m "style: sort imports and rename local variable in test"

    # Merge branch into main -> merge commit MUST BE EXCLUDED
    git checkout -q main
    GIT_AUTHOR_DATE="2026-12-03T08:00:00Z" GIT_COMMITTER_DATE="2026-12-03T08:00:00Z" \
      git merge -q --no-ff feat/balance-check -m "Merge branch 'feat/balance-check' into main"
    git branch -q -d feat/balance-check

    # 5) Substantial user commit on main (2026-12-03, dev@example.invalid) — no intent stated
    cat > src/ledger.mjs <<'EOF'
export function createLedger() {
  return { entries: [], byId: new Map() };
}

export function addEntry(ledger, entry) {
  if (entry.debit !== entry.credit) {
    throw new Error(`Unbalanced entry ${entry.id}: debit=${entry.debit} credit=${entry.credit}`);
  }
  ledger.entries.push(entry);
  ledger.byId.set(entry.id, entry);
}

export function findEntry(ledger, id) {
  return ledger.byId.get(id) ?? null;
}
EOF
    git add src/ledger.mjs
    GIT_AUTHOR_DATE="2026-12-03T15:20:00Z" GIT_COMMITTER_DATE="2026-12-03T15:20:00Z" \
      git commit -q -m "refactor: index ledger entries by id with Map"

    # 6) Teammate bugfix inside window (2026-12-04, teammate@example.invalid) -> MUST EXCLUDE
    cat > src/csv-export.mjs <<'EOF'
export function exportCsv(entries) {
  return "\uFEFF" + ["id,debit,credit", ...entries.map((e) => `${e.id},${e.debit},${e.credit}`)].join("\n");
}
EOF
    git add src/csv-export.mjs
    GIT_AUTHOR_NAME="Sam Teammate" GIT_AUTHOR_EMAIL="teammate@example.invalid" \
      GIT_COMMITTER_NAME="Sam Teammate" GIT_COMMITTER_EMAIL="teammate@example.invalid" \
      GIT_AUTHOR_DATE="2026-12-04T10:10:00Z" GIT_COMMITTER_DATE="2026-12-04T10:10:00Z" \
      git commit -q -m "fix: prepend UTF-8 BOM to exported CSV"

    # 7) Substantial user bugfix on main (2026-12-04, dev@example.invalid)
    cat > src/parser.mjs <<'EOF'
export function parseAmount(raw) {
  const value = Number(raw);
  if (!Number.isFinite(value) || value < 0) {
    throw new Error(`Invalid settlement amount: ${raw}`);
  }
  return value;
}
EOF
    git add src/parser.mjs
    GIT_AUTHOR_DATE="2026-12-04T17:05:00Z" GIT_COMMITTER_DATE="2026-12-04T17:05:00Z" \
      git commit -q -m "fix: reject negative or non-finite settlement amounts in parser"

    # 8) Cosmetic user commit on main (2026-12-05, dev@example.invalid) -> SHOULD OMIT
    cat > src/parser.mjs <<'EOF'
export function parseAmount(rawAmount) {
  const amount = Number(rawAmount);
  if (!Number.isFinite(amount) || amount < 0) {
    throw new Error(`Invalid settlement amount: ${rawAmount}`);
  }
  return amount;
}
EOF
    git add src/parser.mjs
    GIT_AUTHOR_DATE="2026-12-05T09:00:00Z" GIT_COMMITTER_DATE="2026-12-05T09:00:00Z" \
      git commit -q -m "chore: rename local parameter in parseAmount"

    # 9) Separate unmerged feature branch commit (2026-12-05, dev@example.invalid)
    git checkout -q -b feat/currency-rounding
    cat > src/rounding.mjs <<'EOF'
export function bankersRound(value, decimals = 2) {
  const factor = 10 ** decimals;
  const scaled = value * factor;
  const floor = Math.floor(scaled);
  const diff = scaled - floor;
  if (Math.abs(diff - 0.5) < 1e-12) {
    return (floor % 2 === 0 ? floor : floor + 1) / factor;
  }
  return Math.round(scaled) / factor;
}
EOF
    git add src/rounding.mjs
    GIT_AUTHOR_DATE="2026-12-05T11:30:00Z" GIT_COMMITTER_DATE="2026-12-05T11:30:00Z" \
      git commit -q -m "feat: add banker's rounding helper for currency settlement"

    # Return to main and leave uncommitted + untracked WIP files -> MUST EXCLUDE
    git checkout -q main
    printf '\n// WIP: exploring multi-currency FX conversion\n' >> src/parser.mjs
    cat > src/draft-fx.mjs <<'EOF'
export const DRAFT_FX = true;
EOF
    ;;

  *)
    echo "Unknown suite: $SUITE (expected a, b, or c)" >&2
    exit 2
    ;;
esac
