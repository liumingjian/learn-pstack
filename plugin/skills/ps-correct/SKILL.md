---
name: ps-correct
description: "Turn repeated agent mistakes in this repo into permanent structural prevention. Mines git history, reverts, review comments, and agent rules for repeat classes (2+ occurrences), then fixes each at the highest level that works (architecture > types > lint/CI with actionable error > behavior test > prose last), proves each new check fails on a real past mistake, and prunes superseded prose from AGENTS.md/CLAUDE.md. Use Matt's `retro` for broader session-level environment diagnostics."
---

# Correct (Structural Mistake Prevention)

When agents keep making the same mistake in this repo, stop adding reminders to prose and change the repo so the next agent cannot repeat it.

Assume every contributor is an agent that sees only the files it opened, copies the nearest example, and takes the shortest path that compiles. Design the repo so a change that looks right from one file is right for the whole repo.

## 1. Find Repeat Mistake Classes

Read recent commits, reverts, review comments, agent instruction files (`AGENTS.md` / `CLAUDE.md`), and workaround comments. Group mistakes into classes. **A class counts once it has happened twice** (or once when an existing unenforced prose rule was violated again).

## 2. Fix Each Class at the Highest Level That Works

Pick the highest level on this ladder that stops the mistake:

1. **Architecture.** Give each piece of state one owner and each task one supported way. Collapse or hide internals so the wrong import cannot exist or fails to resolve. Replace hand-synced lists with one source of truth. Delete old ways and dead helpers an agent would copy.
2. **Types, then actionable lint/CI.** Make the bad state unrepresentable in types. If bad code still compiles, add a lint or CI check (preferring the repo's existing toolchain before adding new dependencies) whose error message **names the exact file, type, or function to use instead**. If the bad pattern is already widespread, fail only on newly added occurrences (ratchet/baseline).
3. **Behavior tests.** Assert observable contracts. Fix or delete any test that still passes when behavior breaks or fails when only internals change.
4. **Docs or agent rules (last resort).** Only for irreducible judgment calls that no check can enforce — nothing fails when an agent skips prose.

## 3. Implement, Prove Red→Green, and Wire CI

- Fix the recurring classes now (one commit per class when committing; leave changes uncommitted if the user asked for review first).
- **Prove every new check fails on a real past mistake**: run the check against an actual historical violation (e.g., extracted via `git show <bad-commit>:<path>` or a temporary violation) and observe the exact failure message, then clean up and confirm the check passes on the fixed tree.
- **One command locally and in CI**: wire every new check into the repo's canonical check script (e.g., `npm run check` / `pnpm check`) invoked by CI.
- **Line-level exceptions only**: any necessary escape hatch goes on the offending line with a reason, an expiry date, and a human approver.

## 4. Prune Superseded Prose

Once a structural check is proven, **delete the replaced prose rule** from `AGENTS.md` / `CLAUDE.md` — the check is now the source of truth, and keeping duplicate prose wastes always-loaded context. Retain only irreducible judgment calls (and rules still waiting for an enforcing mechanism).

## 5. Reply Format

For each mistake class, report:

1. **Evidence** (commits, comments, or ignored prose rules showing 2+ occurrences).
2. **Level picked & mechanism built** (and **why a higher level did not work**, if below Level 1).
3. **Red→Green proof** (the exact failing output on a real past mistake + passing output on the fixed tree, and how local + CI invoke it).
4. **Prose pruned vs kept** in `AGENTS.md` / `CLAUDE.md`.
