# NOTICE

This directory contains curated, adapted skills derived from MIT-licensed upstream pstack sources, governed by [ADR-0002](../docs/adr/0002-curated-plugin-ps-prefix-no-injection.md):

- Every skill uses the `ps-` prefix to prevent name collisions with Matt Pocock's skills and harness built-ins.
- No `SessionStart` hooks, global routing mandates, or `pstack-models.md` sheets are included.
- All upstream copyright notices and MIT license terms are preserved in [LICENSE](LICENSE).

## Provenance

| Skill | Derived From | Upstream Copyright & License | Key Adaptations |
| --- | --- | --- | --- |
| `skills/ps-why/` | `plugins/pstack/skills/why/SKILL.md` (`pstack-claude@v0.9.176`, upstream `cursor/plugins/pstack`) + selected epistemic & code-archaeology rules from pre-`v0.9.140` (`e36d113^`) `why/references/{epistemics,sources/code-archaeology}.md` | (c) 2026 Lauren Tan; port (c) 2026 Michael Denyer (MIT) | Renamed to `ps-why`; stripped stale `poteto-mode/references/*-tools.md` links; explicitly scoped as read-only vs Matt `research`; folded anti-sycophancy, anti-rationalization, contradiction surfacing, and explicit search-coverage reporting into one self-contained skill. |
