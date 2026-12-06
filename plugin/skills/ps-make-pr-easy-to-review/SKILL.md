---
name: ps-make-pr-easy-to-review
description: "Prepare an existing branch or PR for review without changing code behavior: audit noisy/WIP commits, stale descriptions, mixed generated and core diffs, or hidden behavior changes; propose and (once approved) execute dependency-ordered history cleanup with strict Git tree-identity verification (`HEAD^{tree} == ORIGINAL_TREE`); produce a file-by-file reviewer reading guide; and recommend splitting oversized PRs. Use for 'make this PR easy to review', 'clean up commits', or 'audit PR reviewability'. Use `ps-deslop` to edit out AI code slop and Matt's `pr` skill to draft the PR description body."
---

# Make PR Easy to Review

Improve a PR's reviewability — commit structure, file-reading guidance, and scope hygiene — **without changing code behavior**.

> Scope boundary: use `ps-deslop` when changing code to strip AI slop; use Matt's `pr` skill when drafting the PR body (`Summary` / `Evidence` / `Merge Danger`).

## Workflow

1. **Inspect PR & diff**: resolve the PR from URL or current branch (`gh pr view <pr> --json title,body,headRefName,baseRefName,state,commits`), then inspect `git log <base>..HEAD`, `git diff --stat <base>...HEAD`, generated/mechanical paths, and whether the current PR title/body accurately matches the diff.
2. **Audit reviewability issues**: flag noisy/WIP/fixup commits, stale PR title/description, unrelated changes, generated or mechanical files mixed with core logic, meaningful behavior changes hidden inside "cleanup" or "docs" commits, missing test coverage on edge cases, or unclear entry points.
3. **Check PR size first**: if the PR mixes independent features or is too large to review clearly even with notes, recommend splitting it into smaller PRs instead of polishing around the problem.
4. **Propose before rewriting**: present the audit and proposed commit grouping first. **Only rewrite git history when the user explicitly requests or approves it**, and never force-push without explicit approval.
5. **Apply safe history cleanup & verify content identity** (only after approval):
   - Snapshot original tree and create a local backup ref:
     ```bash
     ORIGINAL_TREE=$(git rev-parse origin/<headRefName>^{tree})  # or HEAD^{tree} if unpushed
     git branch backup/<pr-slug>-pre-cleanup HEAD
     ```
   - Regroup commits in dependency order:
     1. Schema, types, or generated/API definitions
     2. Core logic
     3. Wiring and integration
     4. UI or surface behavior
     5. Tests and documentation
   - Prove bit-for-bit tree identity before any push:
     ```bash
     echo "Original tree: $ORIGINAL_TREE"
     echo "Current tree:  $(git rev-parse HEAD^{tree})"
     git diff origin/<headRefName> --stat
     ```
     Re-run tests and typecheck. **Abort any push if `HEAD^{tree}` differs from `$ORIGINAL_TREE`.**
6. **Provide reviewer guidance**:
   - Give a concise reading order separating **core logic** from **generated or mechanical files**.
   - Call out risky semantics, migration/rollout order, provenance of generated artifacts, and test coverage gaps.
   - If the PR title/body is stale, draft or update it following Matt's `pr` structure (`Summary` visual + `Evidence` + `Merge Danger`) rather than a vague prose summary.

## Guardrails

- Never hide meaningful behavior changes inside a "cleanup" or "docs" commit.
- Never bypass git hooks (`--no-verify`).
- When force-pushing after explicit user approval, always use `--force-with-lease`.
