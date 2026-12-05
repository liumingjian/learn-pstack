# 1 · `poteto-mode` 路由与 Playbooks：pstack 的总控台

- **Upstream Snapshot**：`v0.9.176`
- **Issue**：#2
- **Reference Source**：Ch [7](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/55bbdb)、Ch [8](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/cd0205)、Ch [9](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/84aa6e)、Ch [44-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/9cd5c1)、Ch [44-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/9cd5c1-2)（书中依据 Cursor pstack `0.15.51`）
- **实验**：[003-poteto-mode-routing](../experiments/003-poteto-mode-routing/README.md)（无 hook 显式路由、Refactoring/Investigation 实测、与 Matt `diagnosing-bugs` 正面对照及 `check-playbooks.mjs` 校验）

## 一句话

`poteto-mode` 是 pstack 的**总路由器与全局行为契约**：把工程工作拆成 **Playbook（流程顺序）× Skill（具体能力）× Principle（判断标准）** 三类零件，按 4 层按需加载，由主对话控流程、子代理干脏活。它写得非常完整，但与整套 68 个 skill 强耦合，且直接和 Matt skills 的主工作流争夺"总控权"——**不适合整体引入，只适合拆出它的好设计**。

## 设计意图

Cursor pstack 的定位是"只给目标和验收条件，别教 agent 怎么走步骤"：

> "Pitfall: don't enumerate skills in your prompt ('use /architect, then /arena, then /interrogate...'). The playbook already sequences them, and a hand-written sequence usually reorders or drops steps the playbook would have kept."
> — 引自 Ch [7](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/55bbdb) 转引的 pstack `02-poteto-mode.md`

`poteto-mode/SKILL.md` 用一个 132 行的入口文件同时干四件事：

1. **任务分类路由**：把自然语言请求映射到 22 个 Playbook 之一；超出单一 Playbook 尺度（大改动、跨模块、无人值守、无法归类）时统一路由到 `figure-it-out` 现场设计 Playbook。
2. **横切护栏（Non-negotiables & Autonomy）**：规定跨所有任务的不变量（首句复述目标、写代码前先定数据形状、能跑原型就不问人、可逆操作直接做、不可逆操作必须停、禁止迎合用户、"No is an acceptable answer"）。
3. **4 层渐进式加载**：入口只内联 24 条 Principle 的索引与触发条件和 22 个 Playbook 的名称列表，正文全部外置按需读取。
4. **委派与多 harness 适配**：主对话只握 Playbook、todolist 和评审权，写代码交给子代理（`poteto-agent` + `worker.md`）；并通过 12 份 `references/*-tools.md` 把 Claude Code 工具名翻译到 Codex、Antigravity 等其他 harness。

## 实现机制

### 1. 四层加载架构

| 层级 | 文件位置 | 体积特征（`v0.9.176`） | 加载时机 |
| --- | --- | --- | --- |
| Layer 1 · 入口 | `skills/poteto-mode/SKILL.md` | 132 行（~16 KB），含 Non-negotiables、24 条 Principle 索引、22 个 Playbook 索引、Subagents/Models 规则 | 触发 `poteto-mode` 时必读 |
| + 平台翻译 | `skills/poteto-mode/references/<harness>-tools.md` | 如 `codex-tools.md`（138 行）、`agy-tools.md`（103 行） | 非 Claude Code 运行时必读（移植版新增） |
| Layer 2 · 流程 | `skills/poteto-mode/playbooks/<kebab-title>.md` | 22 个文件，单文件 850 B – 8.5 KB | 分类命中后读 1 个（或跨规模时改读 `figure-it-out`） |
| Layer 3 · 判断 | `skills/principle-<name>/SKILL.md` | 24 个叶子 skill（`user-invocable: false`） | 仅当当前步骤命中索引里的条件时读全文 |
| Layer 4 · 能力 | `skills/<name>/SKILL.md` | 44 个非 Principle skill | Playbook 步骤或 Non-negotiables 条件触发时读取 |

一个容易被忽略的细节：**`poteto-mode/SKILL.md` 在 `v0.9.176` 中去掉了 `disable-model-invocation: true`**（只保留 `name` 和 `description`），因此在无 hook 的情况下模型也可以靠 description 自行触发它。整个 68 个 skill 中，只有 `automate-me` 带有 `disable-model-invocation: true`。

### 2. 22 个 Playbook 分类与依赖全景

按工作类型归类（参考 Ch 44-2 分组，并核对 `v0.9.176` 全部 22 份源文件）：

| 分组 | Playbook（文件名） | 核心职责与所有权声明 | 直接引用的 Skill | 串联的 Playbook |
| --- | --- | --- | --- | --- |
| **排查与取证** | `investigation` | 只找答案不动代码（"You own the answer"） | `architect`, `unslop`, `why` | — |
| | `runtime-forensics` | 活体插桩诊断，不靠读源码猜 | — | 交回 `bug-fix` / `perf-issue` |
| | `trace-forensics` | 从既有 trace/dump 制品诊断 | — | `runtime-forensics` |
| **修复与优化** | `bug-fix` | 复现 → 二分排查 → 委派修复 → 同界面验证 → 先红后绿提交；含 **Focused-fix exception** | `architect`, `how`, `interrogate`, `tdd`, `why` | `opening-a-pr` |
| | `perf-issue` | 13 步性能测量驱动修复（先测再改） | `architect`, `benchmark-checklist` | `hillclimb`, `opening-a-pr` |
| | `hillclimb` | 围绕单一量化指标持续迭代寻优（`decision.tsv`） | `benchmark-checklist`, `show-me-your-work` | `autonomous-run`, `perf-issue`, `opening-a-pr` |
| **构建与演进** | `feature` | 追踪子系统 → `architect` → 4 项吞吐量检查点 → **强制**委派独立 worktree 子代理（禁止用 Laziness Protocol 跳过）→ 验证 | `architect`, `arena`, `interrogate` | `opening-a-pr` |
| | `refactoring` | 锁行为契约（表征测试）→ 建模 → 先减后加 → 小步等价迁移 → 读者负担核查 | `architect`, `figure-it-out` | `opening-a-pr` |
| | `prototype` | 一次性实验代码解决行为/交互分叉，严禁直接当生产代码 | `architect` | `feature` |
| | `visual-parity` | 以基线截图为 spec，按图像 diff 验证像素级等价 | — | `opening-a-pr` |
| **Skill 维护** | `authoring-a-skill` | 编写与校验 `SKILL.md` | （外部 `plugin-dev:skill-development`） | `opening-a-pr` |
| | `eval` | 盲测对比 skill 变体并综合裁决 | `arena`, `reflect` | — |
| **交付与合入** | `opening-a-pr` | 所有改动类 Playbook 终点：独立 worktree、`/deslop`、确认停止所有子代理、≤40 行结构化 PR 正文、非 draft | `deslop` | — |
| | `babysit` | 守住合并前沿，单 PR 推进直到需要人类决策（明确覆盖同名 `babysit` skill） | `babysit`（反指）, `poteto-mode` | — |
| | `shipping` | 独立验证栈内每个 PR，自底向上合入（配套 `scripts/watch-pr/ship-pr`） | `babysit`, `poteto-mode` | `babysit` |
| **长程与运维** | `autonomous-run` | 先定义可判定退出谓词，借 `loop` 持续迭代直至达标 | `show-me-your-work` | — |
| | `session-pickup` | 从上次断点继续（配套 `scripts/resume.mjs`） | `reflect` | — |
| | `pause-safely` | 仅显式要求时干净暂停并落盘检查点 | — | — |
| | `worktree-cleanup` | 审计并安全清理 worktree 与模拟器缓存（配套 `scripts/worktree-audit.mjs`） | `poteto-mode`, `recall` | — |
| **多 PR 编排** | `multi-phase-plan` | 只产出按 PR 拆分的依赖图与 unit/live/perf 验收清单，不写代码 | — | `prototype` |
| | `autopilot-full` | 编排多 PR 队列：每 PR 一 owner，独立 swarm 验真后再交由 operator 点击合入 | `babysit`, `deslop`, `ketchup`, `no-comments`, `show-me-your-work`, `swarm` | `babysit`, `opening-a-pr`, `shipping` |
| | `autopilot-stack` | `autopilot-full` 的 PR 栈变体，输出每条 PR 裁决而非等合入点击 | — | `opening-a-pr` |
| **超规模逃生舱** | `figure-it-out`（独立 skill） | 当任务过大、跨模块、无人值守或无匹配 Playbook 时，5 阶段现场设计可审计 Playbook | `architect`, `arena`, `show-me-your-work` | — |

### 3. `poteto-agent`、`worker.md` 与封闭评审门禁

- **主从边界（`agents/poteto-agent.md`）**：主对话永远负责跑 Playbook、管 todolist 和派发子代理；`poteto-agent` 只是步骤内的执行代理（写代码/辅助任务），严禁让它替主对话跑整个 Playbook。主对话必须在 kickoff 里给出 `poteto-mode/SKILL.md` 的绝对路径，让子代理能按 `../<name>/SKILL.md` 定位所有被隐藏的兄弟 skill。
- **`worker.md` 向下穿透**：任何启动子代理或后台 worker 的 prompt 第一行必须是 `Read <path>/worker.md before anything else.`，把操作者（operator）的 9 条硬规则（不加码额外门槛、不给人类弹问题、PR 必为 ready 非 draft、标题 `type(scope): subject`、正文 ≤40 行 6 节模板等）递归透传给子代理及其孙代理。
- **默认全新子代理（Fresh by default）**：返修、重试、下一项一律起新子代理，仅在需要复用高成本本地状态（未提交改动、运行中进程）时才 resume；废弃子代理必须显式 stop 并确认退出（点名了"completed 通知不等于进程已退出"的坑）。
- **封闭评审门禁（Closed Review Gate）**：`v0.9.176` 新增关键条款——如果受限于并发配额或禁用子代理而跑不出独立 reviewer，**绝不能用自审、测试通过或 CI 绿灯顶替**，必须在 todolist 记录 `BLOCKED: independent review` 并锁死 merge-ready 与 shipping。

### 4. 多 Harness 适配（Codex vs Antigravity 的现实约束）

`pstack-claude` 用 Claude Code 工具名写 skill，靠 12 份 `references/*-tools.md` 翻译到其他平台。对我们高频使用的两个 harness，有几条非常关键的源码事实：

- **Codex（`references/codex-tools.md`）**：
  - 没有 `poteto-agent` / `comment-sicko` / `thermo-nuclear-*` subagent 类型，统一退化为 `spawn_agent` 并在 prompt 要求先读对应 Markdown。
  - `spawn_agent` 没有 `isolation: "worktree"` 参数，主代理必须手动 `git worktree add` 再把绝对路径写进 brief。
  - `reasoning_effort` 为 `session` 时，需要执行 `scripts/codex-session-effort.mjs` 从 `$CODEX_HOME/state_*.sqlite` 与会话 rollout 反查当前 turn 的 effort。
  - 沙盒写入 `.git/pstack`（如 `resume.mjs` 检查点）会撞上 `workspace-write` 对 `.git` 的只读限制，需要提权或专门的 `[permissions.pstack]` 配置。
- **Antigravity（`references/agy-tools.md`）**：
  - **4× 配额坑**：Antigravity 对自定义/插件 agent 按标准 Gemini 配额的 **4 倍计费**（`antigravity-cli#1890`），因此移植版在 Antigravity 安装时直接删掉了 4 个插件 agent 定义，强制把 `poteto-agent` 映射到内置 `TypeName: "self"` 或 `"research"`。
  - **跨模型家族评审失效**：Antigravity 的 `invoke_subagent` 的 `Model` 参数只接受 `inherit` / `flash_lite` / `flash` / `pro` 四个档位，无法指定不同模型家族，因此 `arena` / `interrogate` 的多模型对抗多样性在 Antigravity 上无法成立，只能同模型跑并声明"未建立模型多样性"。
  - 技能正文截断限制：原生 loader 只截入每个 `SKILL.md` 的前 24,000 字节，因此要求用 `read_file` 全文读取。

### 5. Project playbooks 扩展机制（`check-playbooks.mjs`）

`v0.9.176` 新增了项目级/用户级 Playbook 扩展：可在 `.agents/playbooks/*.md` 或 `~/.agents/playbooks/*.md` 用 frontmatter 声明 `extends: <stem>` 与 `when:`，正文用 `**After**` / `**Before**` / `**Replace**` / `**In**` 后跟**原步骤引号子串**来打补丁。每次套用前执行 `node .../scripts/check-playbooks.mjs`；上游升级改写步骤文案时脚本会立刻报锚点失配（实验 003 已实测验证）。

## Book Claims

| # | Book Claim | 核对（基于 `v0.9.176` 与实验 003） |
| --- | --- | --- |
| 1 | 📖 (Ch [44-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/9cd5c1)) `/poteto-mode` 带有 `disable-model-invocation: true`，只能由用户显式点名调用 | ⚠️ **移植版不一样**：`v0.9.176` 的 `poteto-mode/SKILL.md` frontmatter **没有** `disable-model-invocation: true`，模型可自行触发（全库 68 个 skill 中仅 `automate-me` 有该标记） |
| 2 | 📖 (Ch [8](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/cd0205)) pstack 由 22 个 Playbook、36 个 Skill、24 个 Principle 与 2 个子代理（`poteto-agent`、`comment-sicko`）组成 | ⚠️ **移植版扩张**：`v0.9.176` 仍是 22 个 Playbook 与 24 个 Principle，但非 Principle Skill 增至 **44 个**（并入了 `deslop`、`babysit`、`thermos` 系列等），子代理增至 **4 个**（新增两个 `thermo-nuclear-*` reviewer） |
| 3 | 📖 (Ch [44-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/9cd5c1-2)) `poteto-agent` 默认绑死 Opus 5.5，因此 `inherit-parent` 时要换用 `generalPurpose`；模型 slug 把 effort 与 `-fast` 焊在一起（如 `claude-opus-5-5-xhigh-fast`） | ⚠️ **移植版重构**：`poteto-agent.md` 不再内置模型，`inherit-parent` 直接省略 `model`；`feature, refactoring` 默认改为 `sonnet`；模型名与 `@level` reasoning effort 彻底解耦（独立传 `effort` / `reasoning_effort` 字段） |
| 4 | 📖 (Ch [44-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/9cd5c1-2)) 要按自己风格微调 Playbook，只能跑 `/automate-me` 或直接 fork 仓库 | ⚠️ **移植版新增机制**：`v0.9.176` 提供了 `.agents/playbooks/` 锚点补丁扩展 + `scripts/check-playbooks.mjs` 漂移校验，不必为了加几步项目规范就 fork 上游（实验 003 已验证） |
| 5 | 📖 (Ch [7](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/55bbdb)) 调用 `/poteto-mode` 后会先逐字把 Playbook 步骤抄进 todolist，并在回复中按固定风格点名所读 Principle | ⚠️ **非交互环境下不稳定**：实验 003 中 3 组显式 `poteto-mode` 路由均准确命中 Playbook，但在 `codex exec` 下仅 `2-poteto-refactor` 写了临时 `todo.md`，仅 `3-poteto-investigate` 在最终回复中点名了 Principle |
| 6 | 📖 (Ch [9](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/84aa6e)) 4 层懒加载能节省 token 与成本（不用的正文不占上下文） | ⚠️ **仅相对于"全量预加载"成立**：相比不走 `poteto-mode` 的轻量单 skill 工作流，4 层懒加载依然带来显著重流程成本——实验 003 中 `1a-poteto-bug` 消耗 **896k input tokens（2.73×）**，远高于 Matt `diagnosing-bugs` 的 328k |
| 7 | 📖 (Ch [8](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/cd0205)) `poteto-mode` 内部按需调用的 12 个 Skill 与用户直调的 23 个 Skill 职责分明 | ✅ **结构基本一致**，但移植版在 `bug-fix.md` 中新增了 **Focused-fix exception**（满足 4 条证据前提时允许跳过 `how`/`why`/`architect`），并在 `SKILL.md` 中新增了 **Closed Review Gate**（无独立 reviewer 即 `BLOCKED`） |

## Collision 分析

### 与 Matt skills 的对照与冲突

两者都是**完整的工程工作流操作系统**，核心理念截然不同：

- **Matt skills** 是**"人机协作 + 显式阶段边界"**流：用 `ask-matt` 指路，复杂需求先通过 `grill-with-docs` / `wayfinder` 和人把需求与领域词汇（`GLOSSARY.md` + ADR）聊透，再 `to-spec → to-tickets → implement / implement-spec`，每个阶段在 150k token 的 smart zone 边界显式 `/clear` 或 `/compact`。
- **`poteto-mode`** 是**"自主执行 + 规则驱动"**流：用户少说过程、少猜原因，agent 先复述目标就开干，靠 Playbook + Principle 索引 + 强制子代理隔离 + 独立验证把质量兜住，能跑原型就不问人（`Never Block on the Human`）。

具体能力映射与 Collision：

| 任务类型 | `poteto-mode` 路由 | Matt skills 对应 | Collision 与互补判断 |
| --- | --- | --- | --- |
| 总控入口 | `poteto-mode`（自动执行路由） | `ask-matt`（只回答路线，不强制接管） | **直接冲突**：一个仓库不能有两个总路由器 |
| 新功能开发 | `playbooks/feature.md`（强制派子代理写代码） | `grill-with-docs` → `to-spec` → `to-tickets` → `implement` / `implement-spec` | **高冲突**：Matt 强调先对齐需求/seam 再 TDD + 双轴 `code-review`；`feature.md` 跳过需求访谈直接设计并派子代理 |
| 大型模糊工程 | `figure-it-out` / `multi-phase-plan` | `wayfinder`（决策地图 + fog of war） | **理念互补但入口冲突**：`wayfinder` 先清理决策迷雾再写 spec；`figure-it-out` 偏无人值守科研式实验循环 |
| Bug 排查与修复 | `playbooks/bug-fix.md` | `diagnosing-bugs` | **高冲突（实验 003 实证）**：同为"先建复现环再定位"，但实验 003 中 `diagnosing-bugs` 用 **37% 的 token 与 59% 的耗时**给出了逐字节相同的修复，且两插件共存时 `1a-poteto-bug` 首轮意外串读了 Matt `diagnosing-bugs` 与 pstack `tdd` |
| 行为不变重构 | `playbooks/refactoring.md` | `improve-codebase-architecture`（找深模块机会）+ `codebase-design`（词汇） | **明显互补**：Matt 缺一套"先写表征测试锁契约 → 减法 → 重塑 → 等价性比对"的操作级重构流程（实验 003 `2-poteto-refactor` 表现出色） |
| 一次性原型 | `playbooks/prototype.md` | `prototype`（保留在 `prototype/<name>` 分支作一次来源） | **轻度冲突**：设计目的相同，但 pstack 放 scratch、Matt 留分支供 spec 引用 |
| PR 撰写与审查 | `playbooks/opening-a-pr.md` + `worker.md`（≤40 行 6 节模板，绝不 draft） | `pr`（最小视觉 + 前后证据 + 单/双向门）+ `implement-spec`（先开 draft PR） | **规则冲突**：draft PR 约定与 PR 正文模板直接打架 |
| 会话交接 | `session-pickup` + `pause-safely`（`.git/pstack`） | `handoff`（便携 markdown 文件） | **机制冲突**：Codex `workspace-write` 下 `.git/pstack` 会撞沙盒只读限制，Matt `handoff` 更简单通用 |

### 与 Harness 内置能力的冲突

- **Antigravity**：4 个插件 agent 在 Antigravity 上有 4× 配额坑，且 `invoke_subagent` 无法做跨家族模型路由；`poteto-mode` 的 `update_steps`（≤12 步、2–6 词）与"逐字复制 Playbook 长步骤"也存在格式摩擦，被迫回退到未提交的 `todo.md`。
- **Codex**：无原生 `poteto-agent` 与 `isolation: "worktree"`，每次委派都要先读 138 行 `codex-tools.md`、跑 `codex-session-effort.mjs`、手建临时目录/worktree，仪式感开销显著。

## Verdict：**Skip**（不采纳 `poteto-mode` 路由器本身）

不把 `poteto-mode`（含 `poteto-agent`、`worker.md` 与 12 份平台映射）收进 **Curated Plugin**，原因四条：

1. **强耦合**：它默认周围存在 68 个兄弟 skill（`../<name>/SKILL.md`）与 `pstack-models.md`，单独摘出路由器会变成空壳。
2. **与 Matt 主框架正面 Collision**：我们以 Matt skills 为日常主轴；实验 003 已实证，即使关掉 SessionStart hook，双插件同装仍会在首轮出现跨插件串读（`diagnosing-bugs` + `pstack:tdd` + `poteto-mode`）。
3. **性价比倒挂（日常 Bug/Feature）**：在同题 Bug fix 上，`poteto-mode` 产出与 Matt `diagnosing-bugs` 逐字节相同的修复，却花费 **2.73× input tokens** 与 **1.70× 耗时**。
4. **多 harness 摩擦大**：Codex 缺原生 worktree/agent 类型，Antigravity 有 4× 自定义 agent 配额陷阱且无法跨模型家族。

### 值得拆分借鉴的 3 个设计模式（后续阶段单独评估）

1. **`playbooks/refactoring.md` 的行为守恒重构纪律**：表征测试锁契约 → 领域结构建模（`Map`/状态表替代分散 `if/else`）→ 先减后加 → 新旧实现等价性脚本比对 → 读者负担核查。后续可考虑单独提炼为一个零依赖的 `ps-refactor` skill，补齐 Matt skills 在执行层重构上的空位。
2. **封闭评审门禁与证据标签**：`BLOCKED: independent review`（绝不用自审/CI 冒充独立评审）以及回复里的 `measured / inferred / guess` 证据标签与"只引用本轮真读过的 Principle"，可直接吸收到个人工程规范或 `code-review` 习惯中。
3. **Project playbooks 的锚点漂移校验思路（`check-playbooks.mjs`）**：用引号锚点扩展公共流程、并在升级时跑脚本检出漂移，是 `Encode Lessons in Structure` 的极佳范例。
