# 1 · SessionStart hook：pstack 怎么接管会话

- **Upstream Snapshot**：`v0.9.176`
- **Issue**：#1
- **Reference Source**：Ch 7、Ch 9、Ch 41-1（书中依据的是 Cursor pstack `0.15.51`）
- **实验**：[001-session-start-hook-switches](../experiments/001-session-start-hook-switches/README.md)（开关输出）、[002-session-start-hook-behavior](../experiments/002-session-start-hook-behavior/README.md)（Codex 行为对比）

## 一句话

这个 hook **是移植版加的，Cursor 原版没有**。它把原版"你在消息开头写 `/poteto-mode` 才生效"的显式入口，改成了"每次开会话都注入一段 mandate，agent 按条件**自动**路由到 poteto-mode"。你担心的"两套 skill 打架"，根源就在这里。

## 设计意图

移植版 README 写得很直白：

> "This port also adds a SessionStart hook that routes tasks to `poteto-mode`."
> — `upstream/README.md@v0.9.176`

意图是**降低使用门槛**：用户不需要记得输入 `/poteto-mode`，满足条件的任务会自动进入 pstack 的 Playbook 流程。代价是 pstack 从"你叫它才出来"变成了"默认就在场"。

## 实现机制

### 1. 注册（每个 harness 一份配置，调用同一个脚本）

| Harness | 配置文件 | 触发时机 |
| --- | --- | --- |
| Claude Code | `plugins/pstack/hooks/hooks.json` | `startup\|resume\|clear\|compact` |
| Codex | `plugins/pstack/hooks/codex-hooks.json` | 同上，另加 `fork`；用户必须先在 `/hooks` 里 trust 这个 hook |
| Antigravity | `plugins/pstack/hooks.json`（`pstack-routing`） | SessionStart |

三者最后都执行 `hooks/session-start.sh <runtime>`。

### 2. 脚本逻辑（`hooks/session-start.sh`）

1. 按 runtime 找到 model sheet 的位置。Claude Code 默认是 `~/.claude/pstack-models.md`；如果**项目根目录**有 `.claude/pstack-models.md`，就用项目级的替换掉用户级的。
2. 用 `setup-pstack/scripts/read-sheet.sh` 解码 sheet。**解码失败等同于没有 sheet**。
3. 如果 `PSTACK_SESSION_HOOK=off`，或者 sheet 里有一行 `session hook: off`，就什么都不输出，直接退出。
4. 否则输出 mandate：Claude Code 和 Codex 输出 `hooks/session-start-context.md` 的纯文本；Antigravity 输出 JSON `injectSteps`，内容换成 `session-start-agy.md` 的写法。

### 3. 注入的内容（`hooks/session-start-context.md`）

被 `<EXTREMELY_IMPORTANT>` 包住，核心是三条路由条件，满足任意一条就要求调用 `pstack:poteto-mode`：

> "- it touches more than one file, or changes a signature other files call
> - it involves a design or architecture choice
> - it is a bug whose cause is not yet known, or a performance issue"

另外两点很关键：

- **直达入口**：意图已经明确时直接进 `pstack:tdd`、`architect`、`how`、`why`、`arena`、`interrogate`。
- **优先级声明**："User instructions (CLAUDE.md, AGENTS.md, direct requests) take precedence. Other session-start mandates, such as superpowers, still apply."

### 4. 实验验证到的行为（实验 001 & 002）

- **开关行为（实验 001）**：三种开关都有效（环境变量、用户级 sheet、项目级 sheet）；**sheet 坏了就自动恢复注入**（fail-open，默认路由开启）；注入约 1 KB，在 `clear` / `compact` 后重新注入。
- **真实会话行为（实验 002，Codex CLI，4 组对照）**：对同一个 4 文件、改签名的玩具任务，开启 hook 后 agent 立刻路由到 `poteto-mode`，连续读取 12 个 pstack 文件（含 `feature` playbook、`architect`、`unslop`、4 个 principle），派生 1 个 subagent 在临时 worktree 里实现并先跑红再跑绿——总计 **604k input tokens（基线的 5.1×）、121s（2.2×）**。仅设置 `PSTACK_SESSION_HOOK=off`（仍保留 68 个 skill）后，读取 pstack 文件数归零，耗时回到 46s（仅多 ~12% skill 列表开销）。
- **优先级声明实测有效（实验 002 D 组）**：在 `AGENTS.md` 里**明确禁止** `poteto-mode` / `pstack:*` 时，确实压过了 `<EXTREMELY_IMPORTANT>`（0 个 pstack 文件被读取，54s）。但默认没有显式禁止的仓库都会被接管。

## Book Claims

| # | Book Claim | 核对 |
| --- | --- | --- |
| 1 | 📖 (ch. [7](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/55bbdb)) "`/poteto-mode` is active only for the message you attach it to"；要每轮都生效，得在 Cursor 里把它设成 Custom Mode | ⚠️ **移植版不一样**：移植版用 SessionStart hook 把路由变成按条件自动触发，而且会话内一直有效（`upstream/README.md@v0.9.176`；实验 001） |
| 2 | 📖 (ch. [9](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/84aa6e)) 唯一总会加载的是 entry point（调用 `/poteto-mode` 时的 `SKILL.md`），另外只有一个很小的 model sheet 规则文件 | ⚠️ **移植版不一样**：移植版总会加载的是 ① 约 1 KB 的 mandate，② 68 个 skill 的 description，合计约 13.8 KB，这是 harness 列出 skill 时的固有成本。`poteto-mode/SKILL.md` 本身只有被路由到时才加载（`upstream/plugins/pstack/skills/*/SKILL.md@v0.9.176`） |
| 3 | 📖 (ch. 9) 这个设计的弱点是"the agent decides which Principle or Playbook applies" | ✅ **成立，而且移植版更进一步**：连"要不要进 poteto-mode"都交给 agent 按三条模糊条件来判断，比如"touches more than one file"在实际任务里很常见 |
| 4 | 📖 (ch. [41-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c37697)) Claude Code 下 `setup-pstack` 把 sheet 写到 `~/.claude/rules/pstack-models.md`，靠 rules 目录每次会话自动加载 | ⚠️ **移植版不一样**：移植版的 hook 读的是 `${CLAUDE_CONFIG_DIR:-~/.claude}/pstack-models.md`，以及项目级的 `.claude/pstack-models.md`。细节留给 #3 |

## Collision 分析

**和 Matt skills 的冲突**：三条路由条件几乎完全覆盖了 Matt skills 的主场。

| mandate 条件 | 在 Matt skills 里对应的工作流 |
| --- | --- |
| 改动超过一个文件 | `to-spec` → `to-tickets` → `implement` |
| 涉及设计或架构选择 | `codebase-design`、`improve-codebase-architecture`、`grill-with-docs` |
| 原因不明的 bug、性能问题 | `diagnosing-bugs` |
| 直达 `pstack:tdd` | Matt `tdd`（同名） |

"User instructions take precedence"**只有在 AGENTS.md / CLAUDE.md 明确写了相反要求时才起作用**（实验 002 D 组已证实：明确禁止 `poteto-mode` 可以压过 `<EXTREMELY_IMPORTANT>`，但默认没有显式禁止的仓库都会被接管）。同时实验 002 也说明：开启 hook 的 pstack 是"默认接管所有多文件任务"，而 Matt skills 是"显式调用或强信号触发"，两者默认共存时，注意力与控制权会明显向 pstack 倾斜。

**和 harness 的冲突**：Antigravity 版本要求 agent 用 `read_file` 读 skill，并且走 `agy-tools.md` 的映射，等于又多了一层"把 Claude 的概念翻译成 Antigravity 的"规则。

## Verdict：**Skip**（不采纳 hook）

- 不采纳 SessionStart hook，也不采纳任何"自动路由"的写法。这和 ADR-0002 一致。
- 需要 pstack 的流程时，按**原版的方式显式调用**（以后是 `ps-poteto-mode`，或者直接调用某个 `ps-*` skill）。这正好回到 Cursor 原版的设计："只对你附上它的那条消息生效"。
- 值得借鉴的是**这三条路由条件本身**：它们说清了"什么样的任务值得走重流程"。这可以作为 Matt skills 的参考：用来判断一个任务该直接做，还是先走 `to-spec`。

## 后续观察点

- 实验 002 已用 Codex 验证了 hook 的路由行为与 `AGENTS.md` 覆盖效果，但样本仅为 1 个小型 JS 玩具任务。
- B 组虽然花了 5.1× token，但产出的代码结构（单一 `CURRENCY_SYMBOLS` 事实来源 + `Object.hasOwn` 校验 + 先红后绿验证）确实比基线更严谨——说明重流程的价值在**高复杂度任务**而非日常小改，更应该由人显式触发（留待 #2 `poteto-mode` 深入拆解）。
