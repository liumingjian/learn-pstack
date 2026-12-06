---
name: ps-show-me-your-work
description: "Keep a compact, append-only TSV decision trail (what, why, evidence pointer, result) for long-running, multi-phase, or unattended work so a human can audit decisions after stepping away. Self-contained and harness-agnostic; independent subagent review is opt-in."
---

# Show Me Your Work (Decision Trail)

Keep one canonical, append-only decision log so a reviewer returning to the diff can verify *why* each choice was made, what was tried or reverted, and where the proof lives.

## 1. Format

Use a single 6-column TSV file (`references/decision-log-template.tsv`). Keep every cell single-line. Evidence must be a concrete pointer, never prose.

Columns:
- **ts**: ISO8601 UTC timestamp (`YYYY-MM-DDTHH:MM:SSZ`).
- **phase**: Workstream or phase name (e.g. `baseline`, `harness`, `billing`, `verify`, `audit`).
- **decision**: What was chosen, changed, or reverted (one plain sentence).
- **why**: Plain-spoken reason — no jargon tags or filler.
- **evidence**: Resolvable pointer (`commit <sha>`, `PR #N`, `path/file.ts:42`, test command/output path, screenshot/artifact path). Never paste paragraphs, and **never write machine-local absolute paths** (such as home-directory, temp-directory, or raw local session rollout paths) into a log that may be committed.
- **result**: Concrete outcome or predicate state (`10/10 tests pass`, `reverted`, `INCONCLUSIVE`, `blocked`, `open`).

Example:
```tsv
ts	phase	decision	why	evidence	result
2026-05-24T09:02:00Z	frame	counted 4 packages calling syncStore and captured baseline tests	need exact scope and before/after reference before editing	commit 3a9f1c2, tests/app.test.ts	baseline 2/2 green; 4 callers
2026-05-24T09:45:00Z	billing	switched chargeAccount to asyncStore.update instead of get+set	concurrent charges share one balance and lost updates under Promise.all	packages/billing/index.ts:6, tests/app.test.ts:40	10 concurrent charges sum to 100
2026-05-24T10:10:00Z	reports	reverted Array.filter(async ...) attempt and awaited per-key reads	async predicate returned truthy Promises and leaked unpaid orders	packages/reports/index.ts:7	reverted; mixed paid/open test green
```

## 2. Logging Rows

Use the bundled helper script relative to this skill directory:

```bash
<skill-dir>/scripts/log.sh <logfile> <phase> <decision> <why> <evidence> <result>
```

`scripts/log.sh` creates parent directories and writes the header on first use, stamps UTC `ts`, strips tabs/newlines/CR, neutralizes spreadsheet formula prefixes (`=`, `+`, `-`, `@`, `"`), and uses atomic `perl` `syswrite` (with `printf` fallback) so parallel writers cannot interleave rows.

What to log:
- Decision forks, units completed with verification outcomes, pivots or reverts with their triggers, blockers surfaced, and gates added or fixed.
- For iterative loops, one row per iteration. Skip trivial or self-evident steps.

Multi-run boundary (`start` row):
- A *run* is one conversation/agent session. When a new chat or replacement agent appends to an existing log, its **first row** must use phase `start`, naming the `ts` range of prior rows written by earlier runs and identifying the new run (e.g. `agent-id` or session label) in `evidence`. Use phase `start` for nothing else.

## 3. Storage & Rules

- **Local by default**: Keep the log at `decisions.tsv` in the working directory (or `.audit/<task-slug>.tsv` when several efforts run concurrently) and leave it uncommitted unless the change is large or unattended enough that a PR reviewer needs the trail.
- **Strictly append-only**: Never edit or delete prior rows — even inaccurate ones. Correct a wrong decision or bad evidence pointer by appending a new row that explicitly supersedes the earlier timestamp/row.
- **Prefer reproducible evidence**: Point to committed tests, verification scripts, and git SHAs over ad-hoc manual notes.

## 4. Artifact Audit Before Handback

Before replying, verify your own run's rows (from the first row or this run's `start` row onward) against live repository state (`git status`, `git log`, actual files/line numbers, and test/script outputs):

1. Every logged row corresponds to a real decision or check that actually ran.
2. Every evidence pointer resolves and supports the claimed result (no nonexistent commits, lockfiles, or untested claims).
3. No major pivot, revert, or blocker that shaped the outcome is missing.

If any row is inaccurate or incomplete, **append** a superseding row stating what actually happened with a valid pointer.

## 5. Independent Review (Opt-In)

Do **not** automatically spawn a reviewer subagent on routine tasks. Run an independent subagent audit only when the user explicitly requests one or for high-stakes unattended/multi-phase runs:
- Have the reviewer inspect `decisions.tsv` and the diff/test artifacts for weak evidence, skipped verification, premature/risky choices, or coverage gaps.
- When an independent review runs, end your reply with an `Attention` section starting with `reviewed by <model>` (explicitly noting `same-family review` if cross-family models are unavailable on the host), followed by specific row flags or `No flags`.

Review tip for humans: GitHub renders committed `.tsv` files as tables; in a terminal, run `column -s$'\t' -t decisions.tsv`.
