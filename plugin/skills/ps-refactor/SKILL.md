---
name: ps-refactor
description: "Behavior-preserving structural refactoring workflow for focused-to-medium code cleanups: pin characterization tests first, replace scattered conditionals with domain tables/types, subtract dead code and wrappers before adding, move in small green steps, prove old-vs-new equivalence, and verify reader-load reduction. Use when refactoring existing code with zero behavior change (especially when test coverage is thin or missing). Use Matt's `improve-codebase-architecture` to discover *where* to deepen and `codebase-design` when designing a new module interface or seam."
---

# Behavior-Preserving Refactoring

**You own the contract. Structure changes; behavior does not.** Distinct from adding a feature or fixing a bug.

- If cleanup reveals a real bug or missing feature, note it separately and ship the structural refactor against the pinned contract first.
- If the whole subsystem needs a greenfield redesign, say so explicitly and route to design (`codebase-design`) instead of sneaking a redesign into a refactor.

## Workflow

1. **Pin the behavior contract first.** Trace the target code and every caller to enumerate its observable contract (happy paths, precedence rules, rounding/clamping edge cases, rejection/error reasons, side effects). **Before modifying any production code**, write and run a characterization test suite or equivalence harness that passes against the current implementation. Typecheck and lint are **not** a behavior pin.
2. **Name the missing domain structure.** Identify the data structure that deletes branches or invalid states — for example, a policy table/map, discriminated union, lookup registry, state transition table, or pure helper instead of scattered booleans and nested `if/else` chains. Keep boring local code when it is already clear; reject abstractions that add indirection without removing branches or mutable state.
3. **Subtract before you add.** Delete dead code, single-caller pass-through wrappers, and redundant mutable flags first, then build on the simpler base. Check callers before deleting any exported symbol; keep public exports intact unless confirmed dead and unreferenced. Prefer the smallest change that reaches the target shape and revert speculative cleanup.
4. **Move in small, behavior-preserving steps.** Keep the characterization pin green after each structural move. When an internal API changes shape, migrate every caller and delete the legacy path in the same wave — no compatibility shims or parallel old-and-new paths.
5. **Prove equivalence on the real artifact.** Re-run the full characterization suite (plus existing tests, typecheck, and CLI/runtime smoke checks) against the refactored code. For branch-heavy logic, run an old-vs-new equivalence check across edge-case combinations, not just "it compiles".
6. **Confirm the reader-load delta.** Judge the diff on two axes: layers a reader must trace between question and answer, and mutable/hidden state they must hold in their head. If the diff does not measurably lower reader load (flatter control flow, fewer mutable variables/branches, clearer domain structure), revert it.

## Report

Summarize concisely:
- **Pin**: characterization tests or equivalence harness created and confirmed green *before* production edits.
- **Subtracted & reshaped**: dead code/wrappers removed and the domain structure introduced.
- **Equivalence proof**: exact commands run, test/combination counts, and smoke outputs.
- **Reader-load delta**: concrete before/after change (mutable variables, branch/nesting depth, LOC) plus any out-of-scope bugs/issues noted separately.
