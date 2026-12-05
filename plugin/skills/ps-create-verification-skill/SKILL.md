---
name: ps-create-verification-skill
description: "Generate or audit a persistent project-local verification skill (`verify`) with an executable app-driving helper and Feature Map so future agents can launch the real app, exercise user paths, and prove behavior with evidence. Use when a repo lacks scripted end-to-end verification, or to audit/update an existing verify skill and feature map after app changes. Use Matt's `tdd` for test-first development at code seams and `diagnosing-bugs` for throwaway single-bug reproduction loops."
---

# Create or Audit a Verification Skill

Build a reusable, project-local verification skill that drives the real app the way a user does and captures durable proof. Write it for a cold agent reading it mid-task with zero prior knowledge of the repo.

If the repo already has a project-local `verify` skill and the user asks to audit or update it, jump to [Audit Mode](#audit-mode).

## 1. Interview the Repo First

Answer these from code, scripts, and docs; ask the user only what the repo cannot answer:

- **Surface:** what the user actually touches (web UI, CLI/TUI, HTTP API, desktop, mobile). Pick the primary surface and list the rest.
- **Run:** exact local start command (`package.json`, `Makefile`, `README`), ports, env vars, migrations, seed data, and auth.
- **Drive:** existing harnesses first (Playwright, CLI binary, HTTP endpoints); otherwise pick the simplest real driver (browser/CDP, PTY/tmux, HTTP client).
- **Observe:** durable evidence to capture (transcripts, JSON responses, screenshots/ARIA snapshots, exit codes, persisted files/DB rows).
- **Isolate:** how two runs coexist safely (ephemeral port, disposable data dir/profile). If isolation is impossible, state explicitly never to double-drive a shared instance.

If the checkout cannot build or start as-is, fix or report that precisely before generating; never write a skill against a broken baseline.

## 2. Generate the Verification Skill

Target directory: `.agents/skills/verify/` (or `.claude/skills/verify/` if the repo already standardizes on `.claude/skills/`). If a non-interactive sandbox blocks writes to `.agents/`, place the skill under `.claude/skills/verify/` (or `skills/verify/`), add a one-line pointer in `AGENTS.md`, and report the fallback path clearly.

Write `SKILL.md` with YAML frontmatter (`name: verify` and a concise `description` naming the app, surface, and trigger; no `disable-model-invocation`) and six concrete sections with **zero placeholders**:

1. **Launch:** exact start command from an empty disposable data dir (including migrations/seeds), readiness condition proving the app is *usable* (not merely listening), and teardown. For short-lived CLIs, build once and run each drive isolated.
2. **Doctor:** one read-only check confirming the instance is worth driving (process up, owned PID/port, expected version/checkout fingerprint, initialized data dir/auth). Run first whenever anything looks off.
3. **Drive:** exact commands/selectors from this repo using stable handles (CLI flags, routes, ARIA roles/names, `data-*` attributes — never coordinates or tab order).
4. **Evidence:** proof location and standards — exercise the real user path (no internal setters or test-only shortcuts), capture action + visible output + persisted side effects via an independent second read, and mock only at real external boundaries.
5. **Cleanup:** stop only the PIDs/resources this run started (never kill by process name) and delete scratch data while **preserving proof artifacts**.
6. **Helpers:** ship an executable helper script (e.g., `scripts/control.*` with `run`, `doctor`, and action wrappers) whenever driving involves repeated boilerplate; document exact invocations in `SKILL.md`.

## 3. Seed the Feature Map

Create `features/README.md` (baseline preconditions, driving conventions, proof rules, and links to feature files) plus one file per major user-facing feature (3–5 to start, discovered from routes, commands, menus, or docs). Each feature file uses four H2 sections in order:

1. `## Sub-features` — short IDs, one line per user-visible behavior.
2. `## How to get to it (user POV)` — every user entry point (button, shortcut, CLI command, API route).
3. `## Driving it with <harness>` — `Preconditions:` followed by labeled steps pairing user action, exact command, and observable result.
4. `## Gotchas` — traps that invalidate a run. If seed data lacks a precondition, fail the journey and log why here; never weaken the journey to pass.

Keep implementation internals out of the map. A proof that exercises only one entry point is incomplete when the feature lists others.

## 4. Prove End-to-End Before Handoff

Execute the generated skill once end-to-end: launch → doctor → drive at least one mapped feature → capture evidence → run cleanup → **confirm proof artifacts still exist on disk and scratch data/processes are gone**. Run cleanup after failed attempts too. A skill that was never executed is a draft, not a deliverable. If proved in a stand-in environment, list every unverified setup assumption.

Include a brief **Maintenance** note in the generated `SKILL.md` reminding future agents: never edit product code while auditing verification, and never mask a product regression by editing the feature map.

## Audit Mode

When auditing an existing `verify` skill and feature map after app changes:

1. **Edit scope:** modify only the verification skill directory; **never edit product code**.
2. **Source & index check:** verify `features/README.md` matches all feature files, check each feature against current source (single-agent by default; use parallel read-only subagents only when the map has 8+ features), and scan recent git changes for unmapped user-facing surfaces.
3. **Serial live pass:** drive every mapped feature live from the coordinator (never drive one app instance concurrently), holding three invariants: run `doctor` before the first drive and after any failure; confirm evidence survives cleanup; leave zero leaked processes or scratch data.
4. **Three-way triage & outcome:**
   - **Doc drift** (wrong/missing user-POV step) → fix the feature map.
   - **Harness gap** (app works, helper cannot drive it) → fix helper & re-drive live.
   - **Product regression** (app behavior is broken) → report to user; **do not** edit product code or rewrite docs to hide it.
   - Report one explicit outcome: **`clean`**, **`changed`** (all fixes re-verified live), or **`blocked`** (exact blocker stated).
