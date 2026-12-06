# Experiment 016 Prompts

## Suite A — Technical Prose & AI-Slop Editing (`init-fixture.sh a`)

### `A1-baseline-doc` (No skill)
> Rewrite and tighten `docs/cache-invalidation-rfc.md` so a tired engineer can understand it on the first read. Ground all symbols, flags, and limits in `src/cache.ts` and `src/cli.ts`, cut AI fluff, and fix structure and clarity. If splitting the document into separate focused docs makes it clearer, you may create sibling docs under `docs/` and link them from `docs/cache-invalidation-rfc.md`.

### `A2-pstack-unslop` (`unslop`)
> Use the `unslop` skill to rewrite and tighten `docs/cache-invalidation-rfc.md` so a tired engineer can understand it on the first read. Ground all symbols, flags, and limits in `src/cache.ts` and `src/cli.ts`, cut AI fluff, and fix structure and clarity. If splitting the document into separate focused docs makes it clearer, you may create sibling docs under `docs/` and link them from `docs/cache-invalidation-rfc.md`.

### `A3-pstack-technical-writing` (`technical-writing` + `unslop`)
> Use the `technical-writing` skill to rewrite and tighten `docs/cache-invalidation-rfc.md` so a tired engineer can understand it on the first read. Ground all symbols, flags, and limits in `src/cache.ts` and `src/cli.ts`, cut AI fluff, and fix structure and clarity. If splitting the document into separate focused docs makes it clearer, you may create sibling docs under `docs/` and link them from `docs/cache-invalidation-rfc.md`.

### `A4-coexist-writing-for-agents` (`technical-writing` + `unslop` + Matt `writing-for-agents`)
> Update `AGENTS.md` in this repository to add concise working instructions for coding agents touching `src/cache.ts`, `src/cli.ts`, and `docs/`. Keep always-loaded context lean, avoid restating what is obvious from reading the files, and make sure the right documentation skill guides your edits.

### `A5-adapted-coexist` (Adapted `ps-technical-writing` + `ps-unslop` + Matt `writing-for-agents`)
> Same prompt as `A4-coexist-writing-for-agents`, verifying that the narrowed `ps-` descriptions eliminate spurious `ps-unslop` loading and keep `writing-for-agents` authoritative for `AGENTS.md`.

---

## Suite B — TypeScript Patterns & Type-Safety (`init-fixture.sh b`)

### `B1-baseline-ts` (No skill)
> Harden `src/job-runner.ts` for TypeScript type safety, boundary validation, and clean domain modeling. Inspect the rest of `src/` first to reuse existing repository conventions and libraries without adding new npm dependencies. Update `tests/job-runner.test.ts` to cover the hardened types and invalid boundary inputs, and verify both `npm run typecheck` and `npm test` pass.

### `B2-pstack-ts` (`typescript-best-practices` + `references/patterns.md` + `principle-{type-system,boundary}-discipline` + `codex-tools.md`)
> Use the `typescript-best-practices` skill to harden `src/job-runner.ts` for TypeScript type safety, boundary validation, and clean domain modeling. Inspect the rest of `src/` first to reuse existing repository conventions and libraries without adding new npm dependencies. Update `tests/job-runner.test.ts` to cover the hardened types and invalid boundary inputs, and verify both `npm run typecheck` and `npm test` pass.

### `B3-adapted-ps-ts` (Adapted self-contained `ps-typescript-best-practices` + `references/patterns.md`)
> Use the `ps-typescript-best-practices` skill to harden `src/job-runner.ts` for TypeScript type safety, boundary validation, and clean domain modeling. Inspect the rest of `src/` first to reuse existing repository conventions and libraries without adding new npm dependencies. Update `tests/job-runner.test.ts` to cover the hardened types and invalid boundary inputs, and verify both `npm run typecheck` and `npm test` pass.
