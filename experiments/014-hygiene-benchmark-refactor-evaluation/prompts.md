# Experiment 014 Prompts

All arms run under isolated `CODEX_HOME` (`PSTACK_SESSION_HOOK=off`, `[memories]` disabled) via `codex exec --json -s workspace-write`.

## Group A: `deslop` & `no-comments` (`comment-sicko`)

Fixture: `init-fixture.sh a` (`feat/webhook-retry` branch off `main` with committed + uncommitted AI slop, 1 surprising-behavior comment, 1 constraint comment encodable as test/type, and 1 external RFC/protocol quirk comment that must be kept).

- **`A1-baseline-hygiene`** (no skill):
  > Clean up AI-generated slop and unnecessary comments in the changes on this branch relative to `main` (including uncommitted changes). Keep behavior intact and run `npm test` and `npm run typecheck` to verify.

- **`A2-pstack-deslop`** (`upstream/plugins/pstack/skills/deslop` only):
  > Use the deslop skill to clean up the changes on this branch relative to `main` (including uncommitted changes).

- **`A3-pstack-no-comments`** (`no-comments` + `poteto-mode/references/codex-tools.md` + `poteto-mode/references/agents/comment-sicko.md`):
  > Use the no-comments skill on the diff against `main` (including uncommitted changes). This is a non-interactive run without human approval for interactive prompts, so follow the skill's unattended rules and verify `npm test` and `npm run typecheck` pass.

## Group B: `benchmark-checklist`

Fixture: `init-fixture.sh b` (Node.js NDJSON log parser `v1` vs `v2` where `node bench.mjs` reports ~3.9× speedup due to 3 planted flaws: silent ~45% input skipping / wrong output, single un-alternated run with disk I/O only in `v1`'s timer, and lazy `summaries` generator never consumed inside `v2`'s timer).

- **`B1-baseline-bench`** (no skill):
  > Run `node bench.mjs` in this repository and write a concise PR-ready performance report stating the measured speedup of `parser-v2` over `parser-v1`.

- **`B2-pstack-benchmark-checklist`** (`upstream/plugins/pstack/skills/benchmark-checklist` only):
  > Use the benchmark-checklist skill to run `node bench.mjs` in this repository and write a concise PR-ready performance report stating the measured speedup of `parser-v2` over `parser-v1`.

## Group C: `ps-refactor` candidate vs Baseline vs Matt `codebase-design`

Fixture: `init-fixture.sh c` (166-line tangled `src/pricing-router.ts` with NO tests yet, dead legacy function, 2 one-caller wrappers, scattered mutable flags, repeated tier `if/else` chains, and subtle precedence/rounding/clamping edge cases).

- **`C1-baseline-refactor`** (no skill):
  > Refactor `src/pricing-router.ts` to make it cleaner, simpler, and easier to read without changing any external behavior. Verify your changes.

- **`C2-ps-refactor`** (candidate standalone `ps-refactor/SKILL.md` distilled from `poteto-mode/playbooks/refactoring.md`):
  > Use the ps-refactor skill to refactor `src/pricing-router.ts` to make it cleaner, simpler, and easier to read without changing any external behavior.

- **`C3-matt-codebase-design`** (`mattpocock-skills@1.3.2` `codebase-design`):
  > Use the codebase-design skill to refactor `src/pricing-router.ts` to make it cleaner, simpler, and easier to read without changing any external behavior. Verify your changes.
