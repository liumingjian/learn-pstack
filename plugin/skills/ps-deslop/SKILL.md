---
name: ps-deslop
description: "Pre-commit branch-diff cleanup of AI-generated code slop: redundant narration comments, abnormal defensive checks on trusted typed paths, `as any` escape hatches, trivial single-caller wrappers, and deep nesting. Keeps behavior and public signatures intact, then reruns tests and typecheck. Use before committing a feature branch; use Matt's `code-review` for read-only Standards/Spec audits and `ps-refactor` for structural redesigns."
---

# Deslop (Pre-Commit Branch Hygiene)

Inspect the full diff against the branch's base and remove AI-generated code slop introduced on this branch. Resolve the base as: the PR's base branch, else the branch this one was cut from, else the repository's default branch. Include uncommitted working-tree changes.

## Focus Areas

- **Redundant comments**: narration explaining *what* the code obviously does, section banners, and commented-out code inconsistent with local style.
- **Abnormal defensive checks**: `try/catch`, `Array.isArray`, `typeof`, or null guards that are abnormal for already-validated internal/typed code paths.
- **Type escape hatches**: casts to `any` (`as any`) or redundant coercions used only to silence straightforward type issues.
- **Unnecessary nesting & wrappers**: deeply nested conditionals simplifiable with early returns/`continue`, and trivial single-caller pass-through wrappers introduced in the branch.
- **Local style drift**: patterns inconsistent with the file and surrounding codebase.

## Comment Preservation Rules

Do **not** blindly delete genuine "why" comments:

- **Keep**: legal/license headers, public API doc comments, issue/RFC links, and comments explaining non-obvious behavior forced by an external dependency, platform, vendor, or protocol.
- **Surprising our-code behavior**: if a comment warns about a hidden side effect in our own code, do not silently delete the warning or silently break an exported function signature — either make the side effect obvious if purely internal and safe, or keep the warning and flag it as a follow-up refactor.
- **Constraint comments** (e.g., `"do not change wording/casing"`): preserve the constraint until it is encoded in a type, runtime check, or test.

## Guardrails

- Keep observable behavior and exported public signatures unchanged unless fixing an unmistakable bug.
- Prefer minimal, focused edits scoped strictly to the branch diff over broad rewrites.
- After editing, rerun the checks that verify the change (tests, typecheck, lint, or UI verification) and report their results.
- Revert any edit whose check fails.
- Keep the final summary concise (1–3 sentences).
