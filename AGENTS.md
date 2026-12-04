# learn-pstack

Public study repo for [pstack-claude](https://github.com/michael-denyer/pstack-claude). Read `README.md` for the goal and learning path, `GLOSSARY.md` for vocabulary, and `docs/adr/` before changing how the repo works.

## Hard rules

- **Public repo.** Never write private project names, employer details, internal hostnames, credentials, or absolute local paths (`/Users/...`). Experiments use fictional or public toy projects.
- **No global pstack install** (ADR-0001). Never install pstack, or copy pstack skills, into `~/.claude`, `~/.codex`, `~/.gemini`, or `~/.agents`. Never run `npx open-pstack` or `/plugin install pstack` without `--dry-run`.
- **Upstream is read-only.** Never edit files under `upstream/`. Cite upstream as `upstream/<path>@<tag>`.
- **Write notes in Chinese.** Keep skill names, command names, and quoted upstream text in English.

## Layout and conventions

- `notes/<stage>-<topic>.md`: one **Skill Note** per skill or tight group. Start each note with the **Upstream Snapshot** tag it is based on.
- `experiments/NNN-slug/`: one **Sandbox Experiment** each, self-contained. Put pstack skills under the experiment's project-level dirs only (e.g. `experiments/NNN-slug/.claude/skills/`). Each experiment has a `README.md` with: hypothesis, setup, harness used, steps, observations, conclusion.
- `docs/upstream-sync/YYYY-MM-DD-<old>-to-<new>.md`: one entry per **Upstream Sync**; cover only skills already studied or in progress.
- `plugin/`: the **Curated Plugin**. Only **Verdict** Adopt/Adapt skills, renamed `ps-<name>`, no SessionStart hooks (ADR-0002).

## Agent skills

### Issue tracker

GitHub Issues via `gh` on `liumingjian/learn-pstack`. One issue per skill (or group) tracks **Graduation**. See `docs/agents/issue-tracker.md`.

### Triage labels

Default vocabulary. See `docs/agents/triage-labels.md`.

### Domain docs

Single context: `GLOSSARY.md` + `docs/adr/`. See `docs/agents/domain.md`.
