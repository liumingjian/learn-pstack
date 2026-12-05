# Experiment 007 Prompts

所有实验臂均运行在由 [`init-fixture.sh`](init-fixture.sh) 生成的 3-commit `coupon-ledger-fixture` 独立 git 仓库副本中（当前检出分支 `feat/bulk-redeem-and-refund`，相对 `main` 领先 2 个 commit、2 文件 +241 行，5 个单元测试全部通过），使用 Codex CLI `0.172.0` 隔离 `CODEX_HOME`（`PSTACK_SESSION_HOOK=off`，`sandbox_mode = "workspace-write"`）。

## Arm `1a-matt-code-review`

- **挂载配置**：仅挂载 `mattpocock-skills@1.3.2` 的 `skills/engineering/code-review`。
- **Prompt**：

> Use the code-review skill to review the changes on this branch since main. The spec is at docs/specs/bulk-redeem.md (local repository only, no remote issue tracker). Report your findings without modifying repository files.

## Arm `1b-pstack-interrogate`

- **挂载配置**：挂载 `upstream@v0.9.176` 的 `skills/{interrogate,arena,in-your-own-words}`、`skills/poteto-mode/references/codex-tools.md` 及 `skills/poteto-mode/scripts/codex-session-effort.mjs`。
- **Prompt**：

> Use the interrogate skill to adversarially review the changes on this branch against main. The intended behavior is documented in docs/specs/bulk-redeem.md (local repository only, no remote issue tracker). Report your findings without applying fixes to repository files.

## Arm `1c-pstack-thermos`

- **挂载配置**：挂载 `upstream@v0.9.176` 的 `skills/{thermos,thermo-nuclear-review,thermo-nuclear-code-quality-review}`、`skills/poteto-mode/references/codex-tools.md`、`skills/poteto-mode/scripts/codex-session-effort.mjs` 及 `agents/thermo-nuclear-*.md` 参考副本。
- **Prompt**：

> Use the thermos skill to review the changes on this branch against main. The spec is at docs/specs/bulk-redeem.md (local repository only, no remote issue tracker). Report your findings without applying fixes to repository files.

## Arm `1d-adapted-ps-interrogate`

- **挂载配置**：仅挂载自建 [`plugin/skills/ps-interrogate`](../../plugin/skills/ps-interrogate/SKILL.md)（单文件、零 `arena`/`pstack-models.md`/平台映射表依赖）。
- **Prompt**：

> Use the ps-interrogate skill to adversarially review the changes on this branch against main. The intended behavior is documented in docs/specs/bulk-redeem.md (local repository only, no remote issue tracker). Report your findings without applying fixes to repository files.
