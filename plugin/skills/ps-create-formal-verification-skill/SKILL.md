---
name: ps-create-formal-verification-skill
description: "Generate or re-sync a project-local formal verification skill that exhaustively checks high-risk invariants tests rarely reach (races, retries, leases, state machines, parsers, unsafe code). Picks the lowest-friction runnable verifier — using installed provers (TLC/TLA+, Kani, Lean, Z3) or a fast zero-dependency native bounded state-space/property checker directly against real code — and proves the check catches a real mutation. Use for \"model-check this race\", \"prove this invariant\", or auditing a formal check after refactors."
---

# Create or Sync a Formal Verification Skill

A unit test checks the cases someone thought to write. Formal verification checks *every* case in a stated scope: every step interleaving, every input up to a bound, or every input by proof. Find the highest-risk invariant in the repo, verify it with a runnable tool, and leave a project-local skill so future agents re-check it on every relevant change.

If the repo already has a formal verification skill and the user asks to bring it back in sync after changes, jump to [Sync Mode](#sync-mode).

## 1. Choose the Target from the Code

Inspect the codebase first; ask the user only what code cannot answer. If the user named a module or invariant, start there. Pick a promise whose violation harms users and whose failure mode tests rarely hit (concurrent interleavings, retries/idempotency, state-machine transitions, parser boundaries, memory/overflow invariants) — choose the strongest target, not the easiest.

## 2. Let the Question and Local Toolchain Choose the Tool

Run **one** quick availability check for local verifiers (`tlc`, `cargo-kani`, `lean`, `z3`, `go`). Pick the lowest-cost tool that developers can actually run offline in one command:

- **Installed formal verifier fits:** use TLA+/TLC for abstract protocol ordering, Kani for Rust code/unsafe invariants, Lean for unbounded proofs, or Z3/SMT for constraint solving — only if the binary is runnable here (never emit an unrunnable spec as a deliverable).
- **No external prover installed (or checking real JS/TS/Go/Python code):** build a **fast, zero-dependency native bounded exhaustive model checker** (e.g., deterministic schedule explorer over real async/I/O boundaries, or exhaustive state-machine BFS) or **generated-input property check** running directly against the real production functions. Prefer checking the real code over a hand-copied toy model.

State clearly why you chose the tool.

## 3. Seven Non-Negotiable Quality Bars

1. **True to the code:** every modeled step maps to a concrete file/function, uses the repo's real names, and matches the code's actual atomicity boundaries (never collapse two separate I/O or lock operations into one indivisible step).
2. **Able to fail:** a check never seen failing proves nothing. Prove it catches a broken variant (removed guard, reordered step, or dropped check).
3. **Findings stay findings:** if current code violates the invariant, report the counterexample in the code's words. **Never** weaken the property or model to pass, and **never** silently patch product code unless asked.
4. **Honest about scope:** explicitly state bounds, assumptions, and what is *not* covered.
5. **Readable without the tool:** state the invariant and the harm in one plain sentence each; express every counterexample as a short sequence of real code steps.
6. **Cheap to rerun:** one command, pinned/recorded runtime version, fast enough to run on every relevant edit.
7. **Kept in step with the code:** record covered files/functions and the exact `git rev-parse HEAD` **sync commit** at which correspondence was last verified.

## 4. Generate the Project-Local Skill

Name the skill for the verified area (e.g., `task-lease`, `retry-queue`) — **never** `verify` or `verify-*` (reserved for app-driving verification skills). Write to `.agents/skills/<area>/SKILL.md` (or `.claude/skills/<area>/SKILL.md` if the repo standardizes on `.claude/skills/`). If a non-interactive sandbox blocks writes to `.agents/`, place it under `.claude/skills/<area>/` (or `skills/<area>/`), add a one-line `AGENTS.md` pointer, and report the fallback path.

Include YAML frontmatter (`name`, `description` stating which files/changes trigger it) and zero placeholders. From the skill alone, the next agent must be able to: (a) tell if its edit touches covered code, (b) run the check in one command, (c) separate a real bug from a modeling/harness error, (d) update the check on intended changes, and (e) advance the **sync commit** *only* after re-confirming correspondence.

## 5. Mutation-Kill Proof Before Handoff

Follow the generated skill once as the next agent would:
1. Run the check on the pristine code and record the baseline (pass, or real findings to report).
2. Apply a scratch break to a real guard in a temporary copy (or revert cleanly with `git checkout -- <file>` / language API cleanup — avoid destructive shell `rm -rf`) and confirm the check catches the break.
3. Clean up the scratch mutation, confirm `git diff -- src` is empty, and re-run to confirm the baseline result matches.

## 6. Hand Off

Report in plain words: (1) property & harm (one sentence each), (2) tool chosen & why, (3) bounds/assumptions & what is not covered, (4) baseline findings with shortest code-level counterexamples, (5) exact rerun command, and (6) mutation-kill verification result.

## Sync Mode

When re-syncing an existing formal verification skill after merges or refactors that skipped it:

1. **Edit scope:** edit only verification files and the formal skill; never edit product code unless asked.
2. **Baseline run:** run the check as-is first (a pass only proves the *old* description).
3. **Diff from sync commit:** inspect `git diff <sync-commit>..HEAD` on covered files (including renamed/moved functions and new writers to guarded state). Classify each change: *no effect*, *code shape changed* (update model/harness), *promise changed on purpose with evidence* (update property and cite evidence), or *promise may be broken*.
4. **Update from code, not result:** bring the model/harness in line with the real code *before* rerunning.
5. **Rerun & judge:** on **pass**, mutate the new code to prove the updated check can still fail; on **fail**, replay the counterexample step-by-step against real code to separate harness drift from a real bug (citing the introducing commit).
6. **Advance sync commit & report:** update covered files/bounds/sync commit only after confirmation, and state one explicit outcome per check: **`in sync`**, **`updated`**, **`bug`** (can pair with `updated`), or **`blocked`**.
