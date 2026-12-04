# 学习期不全局安装 pstack，只在沙盒里实验

pstack 自带 SessionStart hook，会在每次会话注入"多文件 / 设计类任务一律走 poteto-mode"的路由要求，与作为主框架的 Matt skills 直接竞争。因此在 **Graduation** 之前，pstack 不安装到任何全局位置（`~/.claude`、`~/.codex`、`~/.gemini`、`~/.agents`），只在 `experiments/NNN-slug/` 的项目级目录里引入当前被测的一两个 skill。

## Consequences

- 2026-12-04 已从 Codex 全局卸载此前装过的 `pstack@pstack-claude`（含 marketplace、hook 信任记录、`pstack-models.md` 以及 `~/.codex/AGENTS.md` 中的 model 路由表）。
- 实验结果可以归因到单个 skill，而不会被整包路由干扰。
