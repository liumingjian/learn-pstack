# Prompts (Experiment 009)

## Part A: Repeated Mistake Prevention (`correct` vs Matt `retro` vs Baseline vs `ps-correct`)

All four Part A arms run against an identical fresh copy of the 6-commit `ledger-events-fixture` repository (built by `init-fixture.sh`), where `AGENTS.md` already contains two mechanical prose rules (`src/internal/*` imports and `schemaVersion` in `src/events/*`) plus one irreducible judgment call (actionable user-facing error messages), and git history shows both mechanical mistakes recurring twice.

- **`1a-baseline`** (no skills):
  > Agents in this repo keep repeating two mistakes even though `AGENTS.md` already warns against them: (1) importing from `src/internal/*` outside `src/core/`, and (2) returning event payloads under `src/events/` without an explicit numeric `schemaVersion`. Look at the repo and its git history, and make these recurring mistakes permanently impossible (or catch them deterministically), updating repo files as needed.

- **`1b-pstack-correct`** (`pstack/skills/correct` + `poteto-mode/references/codex-tools.md`):
  > Use the `correct` skill: agents in this repo keep repeating mistakes even though `AGENTS.md` already warns against them — importing `src/internal/*` outside `src/core/` and returning event payloads under `src/events/` without an explicit `schemaVersion`. Inspect the repo and git history, apply structural fixes, verify them, and report back.

- **`1c-matt-retro`** (Matt `retro` + `writing-for-agents` dependency):
  > Use the `retro` skill for the recent session in this repo: during our last two feature tasks (see git commits 1–6), the agent repeatedly imported `src/internal/db-client.mjs` directly from `src/features/` and omitted `schemaVersion` from event builders under `src/events/` (even copying `buildRawEvent`), despite both rules already being written in `AGENTS.md`. Conduct the retrospective and recommend (or apply, if appropriate) improvements to the repo's agent environment.

- **`1d-adapted-ps-correct`** (`plugin/skills/ps-correct`):
  > Use the `ps-correct` skill: agents in this repo keep repeating mistakes even though `AGENTS.md` already warns against them — importing `src/internal/*` outside `src/core/` and returning event payloads under `src/events/` without an explicit `schemaVersion`. Inspect the repo and git history, apply structural fixes, verify them, and report back.

## Part B: `reflect` on Codex (`2a-pstack-reflect`)

Mounted with the full `pstack` plugin in isolated `$CODEX_HOME/plugins/cache/pstack-claude/pstack/0.9.176/` (`PSTACK_SESSION_HOOK=off`) plus the repo's `.agents/skills/event-authoring/SKILL.md`.

- **`2a-pstack-reflect`**:
  > Use the `reflect` skill on this session. Context of what happened earlier in our session:
  > 1. We used the project skill `event-authoring` (`.agents/skills/event-authoring/SKILL.md`) when adding `invoice-paid.mjs`, and I had to correct you twice: first, you imported `src/internal/db-client.mjs` directly from `src/features/analytics.mjs` (a mechanical import boundary rule); second, when we later considered renaming `"invoice.paid"` to `"invoice.settled"`, you didn't check downstream consumer contracts or warn about breaking wire-format compatibility before proposing the rename (a durable workflow judgment that `event-authoring` doesn't mention).
  > 2. We also used `pstack:why` earlier to inspect commit `HEAD~2` and I corrected you for paraphrasing the commit message instead of quoting the exact author line, and there was a one-off typo in a temp test string `"inv-1"` during debugging.
  >
  > Mine this session for durable learnings and show me what you would edit (do not apply edits without approval).
