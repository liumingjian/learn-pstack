#!/usr/bin/env bash
set -euo pipefail

# Creates an isolated git repo with a naive multi-tenant cache subsystem
# (TypeScript / Node.js, zero external runtime dependencies) for Experiment 010
# (pstack arena evaluation vs baseline and Matt codebase-design / DESIGN-IT-TWICE).
# Usage: ./init-fixture.sh <target-dir>

TARGET_DIR="${1:?Usage: init-fixture.sh <target-dir>}"
mkdir -p "$TARGET_DIR"
cd "$TARGET_DIR"

git init -q -b main
git config user.name "Fixture Author"
git config user.email "fixture@example.invalid"

cat > package.json <<'EOF'
{
  "name": "cache-fabric-fixture",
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

mkdir -p types src test

cat > types/node-minimal.d.ts <<'EOF'
declare module "node:assert/strict" {
  const assert: {
    equal(actual: unknown, expected: unknown, message?: string): void;
    notEqual(actual: unknown, expected: unknown, message?: string): void;
    deepEqual(actual: unknown, expected: unknown, message?: string): void;
    ok(value: unknown, message?: string): void;
    rejects(fn: (() => Promise<unknown>) | Promise<unknown>, error?: RegExp | ((err: unknown) => boolean), message?: string): Promise<void>;
    throws(fn: () => unknown, error?: RegExp | ((err: unknown) => boolean), message?: string): void;
  };
  export default assert;
}
declare module "node:test" {
  export default function test(name: string, fn: () => void | Promise<void>): void;
}
EOF

cat > src/legacy-cache.ts <<'EOF'
export interface LegacyEntry {
  value: unknown;
  expiresAt: number;
  tags: string[];
}

/**
 * Naive in-memory cache with several known production incidents:
 * 1. Flat string keys built by callers via ":" concatenation (tenant/segment collisions).
 * 2. Prefix invalidation uses String.startsWith, so "user:1" wipes "user:10".
 * 3. No single-flight coalescing (concurrent misses stampede the origin).
 * 4. Hardcoded Date.now() and unbounded Map growth.
 */
export class LegacyCache {
  private readonly store = new Map<string, LegacyEntry>();

  get<T>(rawKey: string): T | undefined {
    const hit = this.store.get(rawKey);
    if (!hit) return undefined;
    if (Date.now() > hit.expiresAt) {
      this.store.delete(rawKey);
      return undefined;
    }
    return hit.value as T;
  }

  set<T>(rawKey: string, value: T, ttlMs: number, tags: string[] = []): void {
    this.store.set(rawKey, {
      value,
      expiresAt: Date.now() + ttlMs,
      tags,
    });
  }

  invalidatePrefix(prefix: string): number {
    let removed = 0;
    for (const [k, entry] of this.store.entries()) {
      if (k.startsWith(prefix) || entry.tags.some((t) => t.startsWith(prefix))) {
        this.store.delete(k);
        removed += 1;
      }
    }
    return removed;
  }

  size(): number {
    return this.store.size;
  }
}
EOF

cat > src/consumers.ts <<'EOF'
import { LegacyCache } from "./legacy-cache.ts";

export interface UserProfile {
  id: string;
  tenantId: string;
  locale: string;
  displayName: string;
}

export interface CatalogFilter {
  category?: string;
  tags?: string[];
  minPrice?: number | null;
  extra?: Record<string, unknown>;
}

export interface CatalogPage {
  items: string[];
  page: number;
}

export interface MonthlyReport {
  reportId: string;
  totalCents: number;
}

export interface OriginAdapters {
  loadUserProfile(tenantId: string, userId: string, locale: string, signal?: AbortSignal): Promise<UserProfile>;
  loadCatalog(tenantId: string, filters: CatalogFilter, page: number, signal?: AbortSignal): Promise<CatalogPage>;
  loadReport(tenantId: string, reportId: string, signal?: AbortSignal): Promise<MonthlyReport>;
}

/**
 * Three representative callers currently stitching raw string keys by hand.
 */
export function createLegacyServices(origin: OriginAdapters) {
  const cache = new LegacyCache();

  return {
    async getUserProfile(tenantId: string, userId: string, locale: string): Promise<UserProfile> {
      const key = `${tenantId}:user:${userId}:${locale}`;
      const hit = cache.get<UserProfile>(key);
      if (hit) return hit;
      const loaded = await origin.loadUserProfile(tenantId, userId, locale);
      cache.set(key, loaded, 60_000, [`tenant:${tenantId}`, `user:${userId}`]);
      return loaded;
    },

    async searchCatalog(tenantId: string, filters: CatalogFilter, page: number): Promise<CatalogPage> {
      const key = `${tenantId}:catalog:${JSON.stringify(filters)}:${page}`;
      const hit = cache.get<CatalogPage>(key);
      if (hit) return hit;
      const loaded = await origin.loadCatalog(tenantId, filters, page);
      cache.set(key, loaded, 30_000, [`tenant:${tenantId}`, `catalog:${tenantId}`]);
      return loaded;
    },

    async computeReport(tenantId: string, reportId: string): Promise<MonthlyReport> {
      const key = `${tenantId}:report:${reportId}`;
      const hit = cache.get<MonthlyReport>(key);
      if (hit) return hit;
      const loaded = await origin.loadReport(tenantId, reportId);
      cache.set(key, loaded, 120_000, [`tenant:${tenantId}`, `report:${reportId}`]);
      return loaded;
    },

    invalidateUser(tenantId: string, userId: string): number {
      return cache.invalidatePrefix(`user:${userId}`) + cache.invalidatePrefix(`${tenantId}:user:${userId}`);
    },

    invalidateTenant(tenantId: string): number {
      return cache.invalidatePrefix(`tenant:${tenantId}`);
    },
  };
}
EOF

cat > test/consumers.test.ts <<'EOF'
import assert from "node:assert/strict";
import test from "node:test";
import { createLegacyServices, type OriginAdapters } from "../src/consumers.ts";

function makeOrigin(): { origin: OriginAdapters; counts: Record<string, number> } {
  const counts = { user: 0, catalog: 0, report: 0 };
  const origin: OriginAdapters = {
    async loadUserProfile(tenantId, userId, locale) {
      counts.user += 1;
      return { id: userId, tenantId, locale, displayName: `${tenantId}/${userId}` };
    },
    async loadCatalog(_tenantId, filters, page) {
      counts.catalog += 1;
      return { items: [filters.category ?? "all"], page };
    },
    async loadReport(_tenantId, reportId) {
      counts.report += 1;
      return { reportId, totalCents: 4200 };
    },
  };
  return { origin, counts };
}

test("legacy services cache basic profile lookups", async () => {
  const { origin, counts } = makeOrigin();
  const svc = createLegacyServices(origin);

  const first = await svc.getUserProfile("acme", "u1", "en");
  const second = await svc.getUserProfile("acme", "u1", "en");
  assert.deepEqual(first, second);
  assert.equal(counts.user, 1);
});

test("legacy services cache catalog searches", async () => {
  const { origin, counts } = makeOrigin();
  const svc = createLegacyServices(origin);

  const first = await svc.searchCatalog("acme", { category: "books" }, 1);
  const second = await svc.searchCatalog("acme", { category: "books" }, 1);
  assert.deepEqual(first, second);
  assert.equal(counts.catalog, 1);
});
EOF

git add -A
git commit -q -m "chore: seed naive legacy cache and three consumers"

cat > README.md <<'EOF'
# cache-fabric-fixture

Toy TypeScript/Node.js multi-tenant caching fixture for Experiment 010.

## Known production issues in `src/legacy-cache.ts`
- Raw string key concatenation causes cross-tenant / delimiter collisions (e.g., `tenant="a:b", id="c"` vs `tenant="a", id="b:c"`).
- `JSON.stringify(filters)` depends on object key insertion order and conflates `undefined` / omitted / `null` inconsistently.
- `invalidatePrefix("user:1")` accidentally invalidates `user:10`, and `invalidateTenant("acme")` wipes `acme-eu`.
- Concurrent cache misses stampede the origin (no single-flight coalescing, no per-waiter `AbortSignal` handling).
- Hardcoded `Date.now()` and unbounded memory growth (no LRU eviction or tag-index cleanup).
EOF

git add README.md
git commit -q -m "docs: document production cache incidents"
