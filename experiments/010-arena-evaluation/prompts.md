# Experiment 010 Prompts

所有实验臂面对同一份 `cache-fabric-fixture` 仓库与完全一致的功能需求，仅在开头指明被测 skill（基线臂不指明任何 skill）。

## 共享任务要求（所有臂一致）

> Design and implement a replacement multi-tenant cache engine in this TypeScript repository (`src/`) to replace `LegacyCache`, refactor `src/consumers.ts` to use it (keep `createLegacyServices` or export a clean replacement while keeping existing tests passing and adding comprehensive tests under `test/`).
>
> Requirements that are expensive to change once adopted across services:
> 1. **Collision-proof, deterministic cache key format**: tenant isolation by construction; immune to delimiter injection (e.g., tenant `"a:b"` + id `"c"` must never collide with tenant `"a"` + id `"b:c"`); deterministic canonical encoding of structured params regardless of object key insertion order; distinguish `null`, `"null"`, `undefined`/omitted keys, arrays vs objects, and explicit `schemaVersion`.
> 2. **Exact tag & tenant invalidation**: invalidating `user:1` in tenant `acme` must NOT touch `user:10` or another tenant's `user:1`; invalidating tenant `acme` must NOT touch `acme-eu`. Tag indexes must stay clean when entries expire or are evicted (no unbounded memory leak).
> 3. **Single-flight stampede coalescing with error & abort isolation**: concurrent misses for the same key run the origin loader once; if the loader throws/rejects, all current waiters receive the error and the failure is NOT cached (next caller retries); if one waiter passes an `AbortSignal` and aborts while the load is in flight, that waiter rejects immediately with an abort error without aborting or failing other coalesced waiters (if *all* waiters abort, the shared loader's signal may abort).
> 4. **Bounded capacity, deterministic clock, and observability**: configurable `maxEntries` (LRU eviction on read/write), injectable `now?: () => number` clock (no flaky real timers in tests), and basic stats (`hits`, `misses`, `coalesced`, `evictions`, `invalidations`, `size`).
> 5. **Verification**: run `npm run typecheck` and `npm test` and make sure everything passes cleanly. Summarize the chosen design, alternatives considered, and key trade-offs in your final response.

## 各臂实际 Prompt

### `1a-baseline`（无 skill 基线）
直接使用上述「共享任务要求」全文。

### `1b-matt-design-it-twice`（Matt `codebase-design` + `DESIGN-IT-TWICE.md`）
在「共享任务要求」前加：
> Use the `codebase-design` skill, and specifically follow its `DESIGN-IT-TWICE.md` parallel sub-agent workflow to explore radically different interfaces before choosing/synthesizing the final design and implementing it cleanly in this repo. This is an unattended run: after comparing designs and choosing/synthesizing the strongest interface, proceed directly to implementing and verifying it.

### `1c-pstack-arena`（上游 `pstack:arena@v0.9.176` + `codex-tools.md` + 3 条引用 principle leaves）
在「共享任务要求」前加：
> Use the `arena` skill to run parallel candidates on this design-and-implementation task, pick the strongest base, graft any worthwhile parts from losing candidates, verify the final synthesized implementation in this repo, and include the arena synthesis note in your final response.
