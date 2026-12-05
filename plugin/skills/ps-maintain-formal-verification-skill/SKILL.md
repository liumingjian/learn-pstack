---
name: ps-maintain-formal-verification-skill
description: "Bring an existing project-local formal verification skill back in sync with production code after merges or refactors (1→N): diffs from `sync commit` to `HEAD`, updates model/harness from code before rerunning, proves updated checks still fail via mutation-kill, and replays counterexamples against real code to separate drift from real bugs. Use for 'is the model still true to the code' or after edits touching formally verified code. Use `ps-create-formal-verification-skill` to create a new formal check (0→1)."
---

# Maintain a Formal Verification Skill

A formal check that passes against an outdated description of the code proves nothing. Bring an existing formal verification skill, harness, or spec back into exact correspondence with the current code and classify every failure honestly.

## Hard Boundaries

- **Edit scope:** modify only the formal verification skill, model, harness, and properties. **Never edit product code** unless explicitly asked.
- **Update from code, never from result:** read the real code diff and align the model/harness *before* rerunning. Never weaken a property or tweak a model just to make a red check turn green.
- **No silent pass:** a green rerun on changed code must still pass a mutation-kill check (*"a check never seen failing proves nothing"*).

## Workflow

1. **Locate & baseline run:** find the project-local formal skill (`SKILL.md`, checker/model files, covered file list, and recorded `sync commit`). Run the check as-is first and record the baseline output (remembering a pass only proves the *old* code description).
2. **Diff from `sync commit` to `HEAD`:** inspect `git diff <sync-commit>..HEAD` on all covered files and search for renamed/moved functions or **new writers/callers** touching the guarded state. Classify each change:
   - *No effect* on modeled behavior or atomicity boundaries.
   - *Code shape changed* (same promise, new control flow/locks/I/O split) → update the model or harness to match current code.
   - *Promise changed on purpose* (backed by commit/PR/ADR evidence) → update the property and cite the evidence.
   - *Promise may be broken* → keep the property intact so the rerun exposes it.
3. **Update from code first:** update the model, harness, covered file list, and bounds strictly from the real code before rerunning.
4. **Rerun & judge:**
   - **On pass:** apply a scratch break to a real guard in the *new* code (in a temporary copy or cleanly reverted via `git checkout -- <file>` — avoid destructive shell `rm -rf`), confirm the check catches it, restore, and confirm `git diff -- <product-paths>` is empty.
   - **On fail:** replay the counterexample step-by-step against the real code to separate harness/model drift from a genuine bug. For a real bug, cite the exact introducing commit and shortest code-level counterexample; leave the finding intact.
5. **Advance `sync commit`:** update the recorded `sync commit` to `HEAD` *only* after correspondence is confirmed (if a non-interactive sandbox blocks writes to `.agents/`, report `blocked` with exact findings and proposed patch).

## Report

State one explicit outcome per formal check — **`in sync`**, **`updated`**, **`bug`** (may pair with `updated`), or **`blocked`** — along with: (1) `sync commit` range inspected, (2) model/harness/property changes made (and evidence for any property change), (3) mutation-kill result (if passing) or replayed counterexample + introducing commit (if failing), and (4) updated `sync commit` and rerun command.
