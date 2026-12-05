# 1 · `setup-pstack` 与 Model Sheet：多角色模型覆盖表与全局写入面

- **Upstream Snapshot**：`v0.9.176`
- **Issue**：#3
- **Reference Source**：Ch [41-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c37697)、Ch [41-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c37697-2)（书中依据 Cursor pstack `0.15.51`）
- **实验**：[004-setup-pstack-model-sheet](../experiments/004-setup-pstack-model-sheet/README.md)（31 项自动化验证：编码/走私防护、`check-sheet.sh` 校验边界、项目级 vs 用户级优先级、多 harness hook 行为与 `codex-session-effort.mjs`）

## 一句话

`setup-pstack` 是 pstack 面向全套 68 个 skill 的**多角色模型路由器配置向导**，把 `models.json` 定义的 12 个子代理角色映射到当前 harness 的真实模型与 reasoning effort，并兼管 `session hook: off` 开关。但实测与源码盘点表明：**全库 68 个 skill 中只有 6 个真正读取这张表**，在 Codex 上还会把模型行直接粘贴进全局 `~/.codex/AGENTS.md`，在 Antigravity 上又受限于 4 档 tier 枚举无法实现跨模型族多样性——**在我们只择优采纳单个 skill 的路线下，这套配置层完全没有必要引入（Verdict: `Skip`）**。

## 设计意图与触发场景

pstack 的核心假设是「不同 frontier 模型各有盲区，按角色分派模型、在评审面板里混用跨厂商模型可以显著提高信噪比」。因为不同用户的订阅套餐、代理网关和运行时暴露的模型 slug 各不相同，pstack 把默认值集中在 `models.json`，再由 `/setup-pstack` 生成一份**用户侧覆盖表（override sheet，`pstack-models.md`）**：

> "Write the current runtime's per-role model override sheet. Each pstack skill names a default model inline; the override sheet adapts those defaults to the models you actually have access to."
> — `upstream/plugins/pstack/skills/setup-pstack/SKILL.md@v0.9.176`

触发场景：首次安装完整 pstack 插件后、升级 pstack 后刷新退役角色/旧 slug、调整全局或单角色模型与 reasoning effort、或在本地/云端开关 `SessionStart` routing hook。

## 实现机制

### 1. `models.json` 单一事实来源与编译期印章

`upstream/plugins/pstack/models.json@v0.9.176` 是整套模型策略的单一事实来源（Single Source of Truth），由 `upstream/tools/generate.mjs` 校验并印章（stamp）到所有消费点：

- **4 个 tier**（Claude Code 基准）：`default: "opus"`、`strongest: "fable"`、`worker: "sonnet"`、`panel: ["opus", "fable", "sonnet", "haiku"]`（同时内置 `codex`、`pi`、`muse` 的默认映射表作为示例/回退）。
- **5 个 effort 等级**：`low`、`medium`、`high`、`xhigh`、`max`，`defaultEffort: "session"`。
- **12 个角色（仅覆盖 6 个 skill）**：

| 所属 Skill（共 6 个 / 68） | 角色名（`pstack-models.md` 键名） | 默认 Tier | 类型 |
| --- | --- | --- | --- |
| `poteto-mode`（6 个角色） | `feature, refactoring` | `worker` (`sonnet`) | 单模型 |
| | `bug-fix`、`perf-issue`、`hillclimb`、`judgment and prose` | `default` (`opus`) | 单模型 |
| | `strongest judgment` | `strongest` (`fable`) | 单模型 |
| `arena`（2 个角色） | `arena runners` | `panel` | Panel 列表（每项起 1 个子代理） |
| | `arena cross-judge pool` | `panel` | 候选池（按顺序挑 1 个与父模型异族的裁判） |
| `swarm`（1 个角色） | `swarm workers` | `default` | 单模型（race/comparison 可按 arm 覆盖） |
| `interrogate`（1 个角色） | `interrogate reviewers` | `panel` | Panel 列表（每项起 1 个对抗评审者） |
| `thermos`（1 个角色） | `thermos reviewers` | `default` | 单模型（双 reviewer 共用） |
| `no-comments`（1 个角色） | `no-comments reviewer` | `default` | 单模型（`comment-sicko`） |

`tools/generate.mjs` 把这些定义同步印进两处：7 个 skill 的 `## Models` 节（`setup-pstack` + 上述 6 个消费 skill），以及 `skills/setup-pstack/scripts/sheet.awk` 中的 `sheet_roles()` 与 `SHEET_EFFORT`。

### 2. Model Sheet 结构与语义

`pstack-models.md` 是纯 Markdown 键值对（不再带 Cursor 的 YAML frontmatter），重跑 `/setup-pstack` 时**整文件覆写**以保持幂等：

- **角色行**：`<role>: <model> [@<effort>]`；panel 角色逗号分隔，每项可单独附 `@<level>`（如 `opus @xhigh, fable @max`）。删掉某一行即退回 skill 内联默认值。
- **继承别名**：`inherit-parent` 与 `auto` 始终合法，表示委派时省略 `model` 参数（沿用父会话模型）；在 panel 列表中仍计入 fan-out 并发数，但永不被选为 `arena cross-judge`。
- **Effort 默认值**：`default effort: session|<level>`。对不带 `@<level>` 的角色生效。
- **Hook 开关**：`session hook: on|off`。缺省或非 `off` 时默认开启。
- **单厂商豁免**：`panel vendors: any`。用于显式允许 `sheet.awk` / `check-sheet.sh` 接受单厂商 panel（见实验 004 A7a/A7b）。

### 3. 查找顺序（全局 vs 项目级）与开关优先级

并非所有 harness 都支持项目级 `.claude/pstack-models.md`。核对 `upstream/plugins/pstack/hooks/session-start.sh@v0.9.176`、`plugins/pstack/pi/config.ts` 与 `setup-pstack/references/runtimes.md` 并经实验 004 Part B 验证：

| 优先级（高 → 低） | Claude Code | Pi | Codex | Antigravity (`agy`) | GitHub Copilot |
| --- | --- | --- | --- | --- | --- |
| 1. 环境变量 | `PSTACK_SESSION_HOOK=off`（仅控 hook） | 不读环境变量（仅读 sheet） | `PSTACK_SESSION_HOOK=off`（仅控 hook） | `PSTACK_SESSION_HOOK=off`（仅控 hook） | `PSTACK_SESSION_HOOK=off`（仅控 hook） |
| 2. 项目级 Sheet | `<repo-root>/.claude/pstack-models.md`（**整表替换**用户级，子目录经 `git rev-parse --show-toplevel` 解析） | `<repo-root>/.claude/pstack-models.md`（**整表替换**用户级） | **不支持**（实验 B4a 证实忽略） | **不支持** | **不支持** |
| 3. 用户级 Sheet | `${CLAUDE_CONFIG_DIR:-~/.claude}/pstack-models.md` | `${PI_CODING_AGENT_DIR:-~/.pi/agent}/pstack-models.md` | `${CODEX_HOME:-~/.codex}/pstack-models.md` | `~/.gemini/config/pstack-models.md` | `${COPILOT_HOME:-~/.copilot}/pstack-models.md` |
| 4. 回退默认 | 各 skill `## Models` 内联默认；hook 保持 **ON** | 同左 | `codex-tools.md` 映射；hook 保持 **ON** | 省略 `Model`（`inherit`）；hook 保持 **ON** | 提示跑 `setup-pstack`；hook 保持 **ON** |

实验 004 还暴露出三个关键实现细节：

1. **项目级是「整表替换」而非「按行合并」**：`session-start.sh claude` 一旦发现 `$root/.claude/pstack-models.md` 存在，就直接覆盖 `$sheet` 变量；模型行也靠文件头一句声明（`In this repository it replaces the user's pstack-models.md; ignore that sheet's lines.`）要求 agent 忽略用户表。
2. **坏文件 Fail-Open**：sheet 无法解码（如损坏 UTF-16LE）时，`read-sheet.sh` 退出码 1，`session-start.sh` 置 `found=0`，**路由注入照常开启**（实验 B8），仅丢弃角色覆盖。
3. **`session hook: off` 与角色行的解析规则不统一**（实验 B9、B10）：角色行由 `sheet.awk` 解析，支持 `sheet_trim()` 去首尾空白与**末行覆盖**；但 `session-start.sh` 第 106 行对开关用的是整文件 `grep -qx 'session hook: off'`——因此**前面残留的一行 `session hook: off` 会盖过末尾新写的 `session hook: on`**，而手写时**多打一个尾随空格（`session hook: off `）会让关闭静默失效**。

### 4. 写入了哪些全局文件（重点：`~/.codex/AGENTS.md` 污染面）

不同 harness 注入上下文的能力差异很大，导致 `setup-pstack` 实际触碰的全局文件各不相同（据 `setup-pstack/SKILL.md` 与 `references/runtimes.md@v0.9.176`）：

| Harness | 写入的 Sheet 文件 | 是否修改全局/项目指令文件 | 原因与副作用 |
| --- | --- | --- | --- |
| **Codex** | `${CODEX_HOME:-~/.codex}/pstack-models.md` | **是：直接向 `<codex-home>/AGENTS.md` 粘贴全部模型行 + `default effort` 行**（Step 7）；skills-only 模式还建议往 `AGENTS.md` 写入 `poteto-mode` 路由指令（`codex-tools.md` L73） | Codex 既没有 `@include` 语法，其 `SessionStart` hook 也**不注入角色行**（实验 B4b 实证 stdout 仅含 `session-start-context.md`），只能靠把配置行硬粘贴进全局 `AGENTS.md` 让模型看到 |
| **Claude Code** | `<config>/pstack-models.md`（或项目 `.claude/pstack-models.md`） | **是：向 `<config>/CLAUDE.md` 追加 `@<config>/pstack-models.md`**（或向仓库根 `CLAUDE.md` 追加 `@.claude/pstack-models.md`） | 移植版放弃了 Cursor/官方 Claude 版自动加载的 `~/.claude/rules/`，改用 `CLAUDE.md` 显式 `@` 引用 |
| **Antigravity (`agy`)** | `~/.gemini/config/pstack-models.md`（受系统保护边界限制，agent 写不了时改为打印内容让用户手存） | **插件模式不修改**（`SessionStart` hook 负责注入角色行）；仅 skills-only 模式建议粘贴进 `AGENTS.md` 或 `GEMINI.md` | `~/.gemini/config/` 位于 Antigravity 系统保护边界内，hook 在边界外读取并经 `agy-context.awk` 白名单过滤后输出到 `injectSteps` |
| **GitHub Copilot** | `${COPILOT_HOME:-~/.copilot}/pstack-models.md` | 插件模式不修改；若 hook 被顶掉则提议追加路由指令到 `~/.copilot/copilot-instructions.md` | `SessionStart` hook 注入校验后的角色行；`pre-tool-use.sh` 甚至在运行时拦截未写入 sheet 的模型派发 |
| **OpenCode 2** | `${XDG_CONFIG_HOME:-~/.config}/opencode/pstack-models.md` | **是：向 `opencode.jsonc` 的 `instructions` 数组追加路径** | 插件读 hook 开关，角色行靠 `instructions` 加载 |
| **Gemini CLI** | `~/.gemini/pstack-models.md` | **是：向 `~/.gemini/GEMINI.md` 追加 `@~/.gemini/pstack-models.md`** | 文档推断，未实测 |

> **多 Harness 用户的核心隐患**：如果本地通过软链把 `~/.codex/AGENTS.md`、`~/.claude/CLAUDE.md`、`~/.gemini/GEMINI.md` 指向同一份个人全局规则文件，执行一次 Codex 上的 `setup-pstack` Step 7 就会把 Codex 专属模型行（或 skills-only 路由表）**直接写进共享规则源**，进而污染所有其他 harness 的每一轮对话。这也是本仓库 ADR-0001 禁止全局安装与运行 `setup-pstack` 的直接原因之一。

### 5. 防御式工程细节与 Codex Effort 辅助脚本

虽然我们不打算采纳 `setup-pstack`，但移植版作者在脚本层做了三处非常扎实的防御工程（全部经实验 004 证实）：

- **统一字节级解码器（`scripts/read-sheet.sh`）**：在 `LC_ALL=C` 下先检测 `ff fe`（Windows PowerShell 5.1 写出的 UTF-16LE）并用 `iconv` 转 UTF-8，去 UTF-8 BOM 与行尾单个 CR，同时把 NUL（`\000`）、STX（`\002`）和多余 CR 全部映射成 `\001`，堵住 `session hook: off\r\r\n` 或 `o\0ff` 的走私绕过（实验 A2–A5）。
- **Antigravity 白名单重建（`hooks/agy-context.awk`）**：不把 sheet 原文透传给 LLM，而是逐行核对 12 个印章角色与 6 个合法值（`inherit`/`inherit-parent`/`auto`/`flash_lite`/`flash`/`pro`），自动剥离 `@<effort>` 后缀并**从白名单重新拼接输出**；非法行只从印章列表报角色名，绝不回显 sheet 中的原始恶意字符串（实验 B6a–B6e）。
- **Codex 活体 Effort 读取（`poteto-mode/scripts/codex-session-effort.mjs`）**：Codex 的 `default effort: session` 无法靠省略 `reasoning_effort` 实现，只能靠此脚本查 `$CODEX_HOME/state_*.sqlite`（`threads.rollout_path`）或 `$CODEX_HOME/sessions/` 匹配 `CODEX_THREAD_ID`，读取当前未结束 turn 的 `turn_context.effort`。遇到已完成 turn、缺少 `CODEX_THREAD_ID` 或 `thread/revert` 导致的多文件歧义时严格 fail-closed 退出 1（实验 C1–C4）。但需注意一个小裂隙：`codex-session-effort.mjs` 接受 8 个等级（含 `none`/`minimal`/`ultra`），而 `models.json` 与 `sheet.awk` 只认 5 个等级，写 `@ultra` 会被 `check-sheet.sh` 拒绝（实验 A8）。

## Book Claims 核对表（Ch 41-1 / 41-2 vs `pstack-claude v0.9.176`）

| # | Book Claim（Cursor pstack `0.15.51`） | `pstack-claude v0.9.176` 实测现状 | 结论 |
| --- | --- | --- | --- |
| 1 | `/setup-pstack` 配置 **9 个角色**（`feature, refactoring` 等 5 个单模型 + 3 个 panel/pool + `swarm workers`）（Ch 41-1） | 增至 **12 个角色**：新增 `strongest judgment`、`thermos reviewers`、`no-comments reviewer`（见 `models.json`） | **已演进** |
| 2 | Cursor 写入 `~/.cursor/rules/pstack-models.mdc`（`alwaysApply: true`）；官方 Claude Code 版写入 `~/.claude/rules/pstack-models.md` 且 **绝不改写 `CLAUDE.md` 或 `AGENTS.md`**（Ch 41-1） | 移植版无 `.mdc` 也未放 `~/.claude/rules/`；Claude Code 写 `<config>/pstack-models.md` 并**向 `CLAUDE.md` 追加 `@` 引用**；Codex 写 `<codex-home>/pstack-models.md` 并**向 `<codex-home>/AGENTS.md` 直接粘贴模型行** | **重大分叉** |
| 3 | 采用 3 档 **Reasoning Budget**（`large` / `medium` / `small`）整体平移 effort、上限 `xhigh`、附带 `# defaults: 3` 与 `# budget:` 迁移逻辑，以及旧 Gemini/Grok slug 自动替换规则（Ch 41-1、41-2） | 彻底重写：去掉 3 档 budget 与 `# defaults: 3`，改为 `default effort: session|<level>`（含 `max`）+ 角色级 `@<level>` 后缀；默认值全由 `models.json` 印章，不再在 prose 里硬编码版本迁移规则 | **重大分叉** |
| 4 | `poteto-agent` 定义文件硬编码 `model: claude-opus-5-5-xhigh-fast`，因此角色设为 `inherit-parent`/`auto` 时必须改派 `generalPurpose`（Ch 41-2） | `agents/poteto-agent.md` 已去掉 `model` 字段，`poteto-mode/SKILL.md` 明确写明 "`poteto-agent` sets no model of its own, so it then runs on the parent model"（不过 `arena/SKILL.md` 仍保留 `general-purpose` 写法） | **已修正（局部残留）** |
| 5 | `setup-pstack` 不含 `SessionStart` 开关，也无项目级 `.claude/pstack-models.md` 覆盖机制（Ch 41-1、41-2） | 移植版新增 `session hook: on|off`、`PSTACK_SESSION_HOOK=off`（应对 `CLAUDE_CODE_REMOTE=true` 云端空 home）以及 Claude Code / Pi 专属的项目级 `.claude/pstack-models.md` 整表覆盖 | **移植版新增** |
| 6 | 仅确认可用后才写入真实 slug，`inherit-parent` 与 `auto` 始终豁免校验；在 panel 列表中仍计入 fan-out 数量，但永不当 `arena cross-judge`（Ch 41-2） | 完全一致，且在 `copilot.md` + `check-sheet.sh` + `pre-tool-use.sh` 上进一步加强了确定性脚本校验 | **一致（已强化）** |
| 7 | 末尾两步分别检查并单次提议生成 verification skill（`/create-verification-skill`）与 formal verification skill（`/create-formal-verification-skill`），拒绝不追问（Ch 41-2） | `setup-pstack/SKILL.md` Step 9、Step 10 原样保留 | **一致** |

## Collision 分析（对 Matt skills 与 Harness 内置配置）

1. **与 Matt `setup-matt-pocock-skills` 无功能重叠，但有指令文件争用**：
   - `setup-matt-pocock-skills`（带 `disable-model-invocation: true`）配置的是**项目级工程约定**：issue tracker（`docs/agents/issue-tracker.md`）、triage labels（`docs/agents/triage-labels.md`）、domain docs（`GLOSSARY.md` + `docs/adr/`），只编辑仓库根的 `CLAUDE.md` 或 `AGENTS.md` 里的 `## Agent skills` 小节，绝不碰用户级全局配置。
   - `setup-pstack` 配置的是**运行时模型分配与 hook 开关**（且没加 `disable-model-invocation: true`），核心触点在**全局配置目录**与全局 `CLAUDE.md` / `AGENTS.md`。两者虽然职责不重叠，但一旦在 Codex 上执行 `setup-pstack`，会把模型行塞进全局 `AGENTS.md`，污染包含 Matt 规则在内的所有会话上下文。
2. **与 Harness 原生模型配置机制冗余/冲突**：
   - **Codex**：原生在 `config.toml`（以及 profiles、CLI `-m` / `-c model_reasoning_effort=...`）管理模型与 effort；`setup-pstack` 额外维护一张独立 Markdown 表 + 粘贴进 `AGENTS.md` + 读 SQLite/JSONL rollout 的 `codex-session-effort.mjs`，维护成本高且容易和 `config.toml` 漂移。
   - **Antigravity**：`invoke_subagent` 的 `Model` 参数只接受 `inherit | flash_lite | flash | pro` 四档枚举，**没有跨厂商模型选择，也没有 reasoning effort 参数**。`agy-tools.md` 自己都明确建议默认全部省略 `Model`（即 `inherit`），并警告不要用 `pro`/`flash`/`flash_lite` 假装跨模型多样性。此时维护 12 角色 model sheet 几乎零收益。

## 回答核心问题：只采纳部分 Skill 时，Model Sheet 是否还必要？

**不需要。** 用源码数据直接算一笔账：

1. **68 个 skill 里有 61 个完全不读 `pstack-models.md`**（24 个 `principle-*` + 37 个独立工作流/工具 skill，包括后续高价值候选 `blast-radius`、`correct`、`deslop`、`unslop`、`statechart`、`create-verification-skill`、`create-formal-verification-skill` 等）。
2. **剩下 6 个读表的 skill 中，`poteto-mode`（独占 6 个角色）已在 Issue #2 判为 `Skip`**，只剩 5 个：`arena`、`interrogate`、`swarm`、`thermos`、`no-comments`。
3. **`check-sheet.sh` 与 `setup-pstack` 强耦合 12 角色全集**（实验 A6 证实只写 2 个角色会直接报 `missing role` 失败），为了 1–2 个精选 skill 引入整套 12 角色向导、全局 `AGENTS.md` 粘贴和 `codex-session-effort.mjs` 得不偿失。
4. **更轻的替代方案**：未来如果在 `Curated Plugin`（ADR-0002）中采纳 `ps-arena`、`ps-interrogate` 或 `ps-thermos` 这类确实需要子代理分派的 skill，直接在 skill 正文里约定「默认沿用当前会话模型（`inherit`），需要多模型对照时由用户在 prompt 中显式点名或按当前 harness 配置派发」即可，零全局文件写入、零额外脚本依赖。

## Verdict：`Skip`

- **判定**：**不采纳 `setup-pstack` 及其全局 `pstack-models.md` 机制**。Stage 1 全部三个系统层组件（#1 `SessionStart hook`、#2 `poteto-mode`、#3 `setup-pstack` & model sheet）均判为 **`Skip`**——这意味着我们彻底验证并确认了 ADR-0001/0002 的架构路线：**跳过 pstack 的全局接管层，直接以独立、无 hook、无全局写入的形态逐个评估 Stage 2–5 的高价值原子能力**。
- **两个值得带走的工程模式**（不是 skill，而是设计手法）：
  1. **Single-Source-of-Truth JSON + 构建期校验印章**（`models.json` + `tools/generate.mjs`）：当多个 skill 文档与脚本共享同一份枚举/配置时，集中定义并脚本生成+CI 校验，避免文档与脚本漂移。
  2. **跨信任边界 Hook 的白名单重建模式**（`read-sheet.sh` + `agy-context.awk`）：外部配置文件进入 LLM 系统提示前，先做字节级规范化（防 BOM/CRLF/NUL/双 CR 走私），再只提取白名单键值对重新拼接，报错也只输出硬编码键名而不回显用户输入——这套防御范式非常值得在所有自研 hook / MCP 工具中复用。
