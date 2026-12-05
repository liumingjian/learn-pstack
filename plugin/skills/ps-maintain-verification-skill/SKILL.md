---
name: ps-maintain-verification-skill
description: "Audit and update an existing project-local verification skill (`verify`) and Feature Map after app changes: checks source parity single-agent-first (fanning out only on large 8+ feature maps), runs one serial live pass driving every mapped feature, triages doc drift vs harness gap vs product regression, and never edits product code. Use for 'audit the verify skill' or keeping a repo's verification skill honest (1→N). Use `ps-create-verification-skill` when a repo has no verification skill yet."
---

# Maintain a Verification Skill

Keep an existing project-local `verify` skill and its `features/` map honest as the app evolves.

## Hard Boundaries

- **Edit scope:** modify only the verification skill directory (`.agents/skills/verify/`, `.claude/skills/verify/`, or the repo's documented verification skill path). **Never edit product code.**
- **Never mask a regression:** if the app is broken, report a product regression — never rewrite the feature map or weaken a journey to make a run look green.
- **No concurrent app driving:** reading source may be parallelized on large maps, but only the coordinator launches and drives the live app, serially.

## Workflow

1. **Locate & check index parity:** find the project's `verify` skill (`SKILL.md`, helper scripts, and `features/`). Confirm `features/README.md` lists every feature file on disk and no listed file is missing.
2. **Source & recent-change check (single-agent by default):** compare each mapped feature against current source (routes, CLI commands, flags, selectors, seed preconditions) and scan recent git history for new user-facing surfaces missing from the map. Stay single-agent on small/medium repos; spawn read-only subagents only when the map has **8+ features** (avoiding redundant re-reads).
3. **Serial live pass:** start the app via the skill's own launch path and drive every mapped feature live, holding three invariants:
   - Run `doctor` before the first drive and immediately after any failure.
   - Confirm captured proof artifacts survive cleanup.
   - Leave zero leaked processes or scratch data (even after a failed run).
4. **Three-way triage:** classify every finding before editing:
   - **Doc drift** (wrong or missing user-POV step, renamed flag/route, stale precondition) → update the feature map or `SKILL.md`.
   - **Harness gap** (app works, but helper script or selector cannot drive it) → fix the helper and **re-drive live** to prove the fix.
   - **Product regression** (real app behavior is broken) → record concrete evidence and report to the user; do **not** edit product code or docs to hide it.
   - If a non-interactive sandbox blocks writes to `.agents/skills/verify/`, preserve full evidence and report `blocked` with the exact proposed diff or patch path.

## Report

State one explicit outcome — **`clean`**, **`changed`** (every fix re-verified live), or **`blocked`** (exact blocker stated) — followed by a concise summary of: (1) features checked and live-driven, (2) doc/harness fixes applied and re-verified, (3) product regressions or unmapped surfaces for follow-up, and (4) cleanup/evidence verification.
