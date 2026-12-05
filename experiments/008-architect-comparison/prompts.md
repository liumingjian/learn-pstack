# Experiment 008 Prompts

所有实验臂均运行在由 [`init-fixture.sh`](init-fixture.sh) 生成的 4-commit `order-export-fixture` 独立 git 仓库副本中（TypeScript / Node.js，5 个源码文件 + 1 个调用方文件 + 2 个基线测试），使用 Codex CLI `0.172.0` 隔离 `CODEX_HOME`、`TMPDIR` 与 `PSTACK_SESSION_HOOK=off`。

## 共享设计任务 Prompt（用于 `1a` / `1b` / `1d`）

> We need to extend this billing/order-export subsystem to support:
> 1. Multi-currency orders (`USD`, `EUR`, `JPY` — note `JPY` has 0 minor-unit decimal places while `USD`/`EUR` have 2) with explicit currency formatting and per-currency totals, and
> 2. Async export delivery via webhooks (with idempotent delivery tracking and retryable failure state) alongside the existing synchronous CSV export callers (`handleSyncExportRequest` and `runDailyBillingReport`), without breaking existing sync callers' observable behavior.
>
> Produce a concrete architectural design proposal before any code is written: module/interface boundaries, core types and function signatures, state ownership & transition rules, tradeoffs, and what existing debt should be refactored vs kept. This is a one-shot non-interactive design pass: do NOT modify repository files, do NOT create GitHub issues, and do NOT open external apps.

- **`1a-pstack-architect`**：仅挂载 `upstream/plugins/pstack/skills/architect`（及相对链接引用的 `poteto-mode/references/codex-tools.md`，刻意不挂载 `arena` 或 `principle-*` 以检验其独立运行与依赖行为）。Prompt 前缀：`Use the architect skill: `。
- **`1b-matt-codebase-design`**：仅挂载 `mattpocock-skills@1.3.2/skills/engineering/codebase-design`（含 `SKILL.md`、`DEEPENING.md`、`DESIGN-IT-TWICE.md`）。Prompt 前缀：`Use the codebase-design skill: `。
- **`1d-baseline-no-skill`**：不挂载任何 skill，直接输入上述共享设计任务 Prompt。

## 上游重构发现 Prompt（用于 `1c`）

`improve-codebase-architecture` 的设计定位是“扫描重构/深化机会（刻意先不写接口细节）”，因此单独按其本职角色设计 Prompt，并同时挂载其声明依赖的 `codebase-design`：

- **`1c-matt-improve-arch`**：挂载 `mattpocock-skills@1.3.2/skills/engineering/{improve-codebase-architecture,codebase-design}`。

> Use the improve-codebase-architecture skill to inspect this billing/order-export subsystem for architectural friction and deepening opportunities before we add multi-currency (`USD`/`EUR`/`JPY`) and async webhook export delivery alongside existing sync CSV callers (`handleSyncExportRequest` and `runDailyBillingReport`). This is a one-shot non-interactive pass: do NOT modify repository files, do NOT create GitHub issues, and do NOT launch a browser (`open`/`xdg-open`). Summarize the deepening candidates, before/after structure, tradeoffs, and top recommendation directly in your reply.
