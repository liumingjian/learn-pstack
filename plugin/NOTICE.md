# NOTICE

This directory contains curated, adapted skills derived from MIT-licensed upstream pstack sources, governed by [ADR-0002](../docs/adr/0002-curated-plugin-ps-prefix-no-injection.md):

- Every skill uses the `ps-` prefix to prevent name collisions with Matt Pocock's skills and harness built-ins.
- No `SessionStart` hooks, global routing mandates, or `pstack-models.md` sheets are included.
- All upstream copyright notices and MIT license terms are preserved in [LICENSE](LICENSE).

## Provenance

| Skill | Derived From | Upstream Copyright & License | Key Adaptations |
| --- | --- | --- | --- |
| `skills/ps-why/` | `plugins/pstack/skills/why/SKILL.md` (`pstack-claude@v0.9.176`, upstream `cursor/plugins/pstack`) + selected epistemic & code-archaeology rules from pre-`v0.9.140` (`e36d113^`) `why/references/{epistemics,sources/code-archaeology}.md` | (c) 2026 Lauren Tan; port (c) 2026 Michael Denyer (MIT) | Renamed to `ps-why`; stripped stale `poteto-mode/references/*-tools.md` links; explicitly scoped as read-only vs Matt `research`; folded anti-sycophancy, anti-rationalization, contradiction surfacing, and explicit search-coverage reporting into one self-contained skill. |
| `skills/ps-interrogate/` | `plugins/pstack/skills/interrogate/SKILL.md` (`pstack-claude@v0.9.176`, upstream `cursor/plugins/pstack`) | (c) 2026 Lauren Tan; port (c) 2026 Michael Denyer (MIT) | Renamed to `ps-interrogate`; removed `arena` fan-out, `pstack-models.md` multi-model panel, git worktree orchestration, and platform mapping tables; refactored into a self-contained single-thread execution-proven adversarial review skill explicitly scoped as complementary to Matt `code-review`. |
| `skills/ps-correct/` | `plugins/pstack/skills/correct/SKILL.md` + `plugins/pstack/skills/principle-encode-lessons-in-structure/SKILL.md` (`pstack-claude@v0.9.176`, upstream `cursor/plugins/pstack`) | (c) 2026 Lauren Tan; port (c) 2026 Michael Denyer (MIT) | Renamed to `ps-correct`; explicitly scoped against Matt `retro`; replaced the Rule Table with strict post-enforcement prose pruning in `AGENTS.md`/`CLAUDE.md`; emphasized collapsing/hiding internals at Level 1, preferring the repo's existing toolchain at Level 2, verbatim red→green proof on real past mistakes, and flexible commit handling for review-first/sandbox workflows. |
