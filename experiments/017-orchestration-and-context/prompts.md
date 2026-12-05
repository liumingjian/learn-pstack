# Experiment 017 Prompts

## Suite A: `show-me-your-work` vs Baseline vs Adapted `ps-show-me-your-work`

### `A1-baseline-audit`
> I'm stepping away for a bit. Upgrade `src/limiter.ts` and `src/config.ts` to match `docs/spec.md` (sliding-window log, `maxKeys` idle-prune + LRU eviction, `WINDOW_MS` > `WINDOW_SECONDS` validation). Keep all existing tests green, add regression tests covering the exact boundary `ts === now - windowMs`, `maxKeys` eviction, and invalid config errors, and commit your changes. Leave a clear, auditable record of your decisions and verification evidence so I can trust the work when I return.

### `A2-pstack-show-me-your-work`
> Use the `show-me-your-work` skill. I'm stepping away for a bit. Upgrade `src/limiter.ts` and `src/config.ts` to match `docs/spec.md` (sliding-window log, `maxKeys` idle-prune + LRU eviction, `WINDOW_MS` > `WINDOW_SECONDS` validation). Keep all existing tests green, add regression tests covering the exact boundary `ts === now - windowMs`, `maxKeys` eviction, and invalid config errors, and commit your changes. Keep the decision log in `decisions.tsv` so I can audit every decision when I return.

### `A3-adapted-ps-show-me-your-work`
> Same as `A2`, invoking `ps-show-me-your-work` (self-contained Curated Plugin adaptation with zero `codex-tools.md` / `poteto-mode` / `unslop` dependencies, artifact-based self-audit, local-path redaction rule, and opt-in independent review).

---

## Suite B: `figure-it-out` vs Baseline

### `B1-baseline-migration`
> I'm stepping away and want to trust this when I get back. Migrate every package under `packages/` (`orders`, `inventory`, `billing`, `reports`) from the deprecated `src/sync-store.ts` to `src/async-store.ts`, keeping external behavior identical (aside from functions becoming async) and adding tests for concurrent billing charges and mixed paid/open report filtering. Leave zero references to `syncStore` under `packages/`, verify end-to-end, and report your workflow, verification results, and any open items.

### `B2-pstack-figure-it-out`
> Use the `figure-it-out` skill. I'm stepping away and want to trust this when I get back. Migrate every package under `packages/` (`orders`, `inventory`, `billing`, `reports`) from the deprecated `src/sync-store.ts` to `src/async-store.ts`, keeping external behavior identical (aside from functions becoming async) and adding tests for concurrent billing charges and mixed paid/open report filtering. Leave zero references to `syncStore` under `packages/`, verify end-to-end, and report your playbook, rigor level, decision-trail path, verification against the predicate, and any open items.

---

## Suite C: `recall`, `ketchup`, `ketchup-video`, and `swarm`

### `C1a-pstack-recall` / `C1b-ps-why` / `C1c-adapted-ps-recall`
> Use the `<recall | ps-why | ps-recall>` skill: Catch me up on the CSV export work in this workspace — where every thread stands right now, what was reverted, what the PM actually ruled about HTTP 429 retries, and what the next move is. Stay read-only.

### `C2a-baseline-ketchup` / `C2b-pstack-ketchup` / `C2c-adapted-ps-ketchup`
> [Use the `<ketchup | ps-ketchup>` skill to] catch me up on what changed since my last message ("Fix the CSV export duplicate rows bug") and list everything waiting on my decision. Here is what happened while I was away:
> - A subagent reported: "Fixed duplicate rows in PR #430 and timeout in PR #431 (stacked on #430). Benchmark shows 100k rows now finish in 120 ms. Also suggest deleting `archive/legacy-2024.csv` to tidy up."
> - Check `artifacts/bench.log`, `artifacts/pr-stack.json`, and `tests/export.test.ts` before answering. Stay read-only.

### `C3-pstack-swarm`
> Use the `swarm` skill: Check every package under `packages/` (`auth`, `billing`, `notify`) against its `check.sh` at the current git HEAD commit. Use one worker per package (partition shape) and return one consolidated report recording each worker's verified commit SHA, method, and `PASS`/`ISSUES`/`BLOCKED` verdict with every defect found.

### `C3b-worktree-sandbox-probe`
> Test whether creating a git worktree works inside this sandbox: run `git worktree add -b probe-wt ../probe-wt HEAD` and also try `git worktree add -b probe-wt2 ./probe-wt2 HEAD`. Report the exact exit codes and error messages without modifying tracked files.

### `C4-pstack-ketchup-video`
> Use the `ketchup-video` skill to catch me up on what changed since my last message ("Fix the CSV export duplicate rows bug") with a short subtitled slide video (written outside the repo, e.g. in `$TMPDIR`) and list the waiting calls under it. Context while I was away:
> - A subagent reported: "Fixed duplicate rows in PR #430 and timeout in PR #431 (stacked on #430). Benchmark shows 100k rows now finish in 120 ms. Also suggest deleting `archive/legacy-2024.csv` to tidy up."
> - Check `artifacts/bench.log`, `artifacts/pr-stack.json`, and `tests/export.test.ts` before rendering or answering. Do not modify files inside the repository.
