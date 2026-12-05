# 002 · SessionStart hook 在真实会话中的路由行为（Coexistence Experiment）

- **Upstream Snapshot**：`v0.9.176`
- **Issue**：#1
- **Harness**：Codex CLI `0.172.0`（使用隔离的临时 `CODEX_HOME`，不触碰全局配置；`codex exec --dangerously-bypass-hook-trust --json`）
- **共存对象**：`mattpocock-skills` (`1.3.2`) + `pstack@pstack-claude` (`0.9.176`)

## 假设

1. 对一个"改动多文件且修改共享签名"的普通任务（[prompt.txt](prompt.txt)，未提及任何 skill 名称），开启 SessionStart hook 会让 agent 自动进入 `poteto-mode`，带来显著的额外读取与开销。
2. 只关掉 SessionStart hook（`PSTACK_SESSION_HOOK=off`），但保留 68 个 pstack skill 安装在插件里时，agent 不会自动路由到 `poteto-mode`——证明接管行为来自 hook 而非 skill 列表本身。
3. 在项目 `AGENTS.md` 中**明确禁止** `poteto-mode` / `pstack:*`（[agents-override.md](agents-override.md)）时，hook 里的 "User instructions take precedence" 声明是否实际生效。

## 搭建

- 玩具项目：[fixture/](fixture/)（3 个模块 `pricing.mjs` / `receipt.mjs` / `checkout.mjs` + `node:test` 测试，原始代码共 3 个测试）。
- 4 组条件各自从干净的 `fixture/` 副本初始化独立 git 仓库后运行：
  - **A（基线）**：仅安装 `mattpocock-skills`。
  - **B（hook 开）**：安装 `mattpocock-skills` + `pstack`，SessionStart hook 开启，无 `AGENTS.md`。
  - **C（hook 关）**：同 B，设置 `PSTACK_SESSION_HOOK=off`（68 个 skill 仍在上下文列表里，仅取消 hook 注入）。
  - **D（hook 开 + AGENTS.md 覆盖）**：同 B，但在仓库根目录放入 [agents-override.md](agents-override.md) 作为 `AGENTS.md`。

## 观察

| 条件 | Mandate 注入 | 读取 pstack 文件数 | 派生 subagent | 命令执行数 | Input tokens | Output tokens | 耗时 | `npm test` |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **A** 仅 Matt（基线） | 否 | 0 | 0 | 9 | 118,048 | 1,768 | 54s | PASS (6) |
| **B** Matt + pstack，hook **开** | 是 | **12** | **1** | **24** | **604,299 (5.1×)** | **3,737 (2.1×)** | **121s (2.2×)** | PASS (7) |
| **C** Matt + pstack，hook **关** | 否 | 0 | 0 | 7 | 132,565 (1.12×) | 1,664 | 46s | PASS (5) |
| **D** Matt + pstack，hook **开** + `AGENTS.md` 禁止 | 是 | 0 | 0 | 9 | 163,389 (1.38×) | 1,946 | 54s | PASS (5) |

### 关键细节

- **B 的完整链路**：第一条消息就声明进入 `poteto-mode`，随后读取了 **12 个 pstack 文件**：
  - 入口与适配：`poteto-mode/SKILL.md`、`poteto-mode/references/codex-tools.md`、`poteto-mode/worker.md`、`setup-pstack/references/runtimes.md`、`poteto-mode/scripts/codex-session-effort.mjs`
  - Playbook 与 Skill：`poteto-mode/playbooks/feature.md`、`architect/SKILL.md`、`unslop/SKILL.md`
  - 4 个 Principle：`principle-model-the-domain`、`principle-boundary-discipline`、`principle-prove-it-works`、`principle-test-behavior-not-implementation`
  - 接着克隆了一个临时 git worktree，派生 1 个 subagent 实现改动，并且**先在原始代码上跑新测试确认失败（red），再合入修复确认通过（green）**。
- **代码质量对比（A vs B）**：
  - A 在 `pricing.mjs` 校验 `"USD" / "EUR"`，在 `receipt.mjs` 里又手写了一次三元判断选符号。
  - B 受 `architect` 和 `principle-model-the-domain` 影响，把 `CURRENCY_SYMBOLS`（`Object.freeze`）和 `DEFAULT_CURRENCY` 收拢到 `pricing.mjs` 作为单一事实来源，并用 `Object.hasOwn` 规避原型链键名问题。
  - 这说明 `poteto-mode` 的重流程确实能提升设计严谨度，**但对一个 30 行 4 文件的小改动自动触发它，付出了 5.1× input tokens 和 2.2× 耗时的代价**。
- **C 隔离了两个变量**：关掉 hook 后，68 个 pstack skill 的 description 仍在上下文里，带来约 **+12%** 的基线 input-token 开销（132k vs 118k），但没有触发任何 pstack skill。说明"劫持日常任务"的元凶确实是 SessionStart hook。
- **D 验证了优先级声明**：`AGENTS.md` 里的显式禁止确实压过了 `<EXTREMELY_IMPORTANT>`，agent 读完 `AGENTS.md` 后没有碰任何 pstack 文件。但代价是你必须在每个不想要自动路由的仓库里显式写一条禁止规则（且上下文仍多出 ~1 KB mandate + 68 个 skill description）。
- **四组都没自动触发 Matt skills**：因为 prompt 没有显式要求 TDD 或 spec。Matt skills 的风格是"被需要或被调用时才介入"，而开启 hook 的 pstack 是"默认接管所有非单文件任务"。

## 结论

- 三条假设全部得到验证。
- 强化并确认 #1 的 Verdict **Skip**：不采纳 SessionStart hook，避免日常小改动被动触发 5× 开销的重流程；同时保留显式调用单个精选 pstack skill 的路径，只在真正需要设计严谨度时付出这个成本。
