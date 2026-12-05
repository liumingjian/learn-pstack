# 3 · 重叠对照：pstack `teach`（含 `how` / `why`）↔ Matt `teach`（及 `research` / `wait-what`）

- **Upstream Snapshot**：`v0.9.176`（`upstream/plugins/pstack/skills/{teach,how,why,unslop}/SKILL.md`，对照 `e36d113` / `v0.9.140` 瘦身前后历史，以及 `poteto-mode/references/{codex-tools,agy-tools}.md`、`poteto-mode/playbooks/{investigation,bug-fix}.md`、`agents/comment-sicko.md`）
- **Matt 对照基线**：`mattpocock-skills` `1.3.2`（`skills/productivity/teach/{SKILL.md,*-FORMAT.md,agents/openai.yaml}`、`skills/engineering/research/SKILL.md`、`skills/productivity/wait-what/SKILL.md`）
- **Issue**：#10
- **Reference Source**：Ch [22](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/031877)（`/how`、`/why`、`/teach` 主章）、Ch [23-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/0bc133)（相邻上下文回溯边界）、Ch [46](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/6a59d6)（Key point 3 实操指南）；书中依据 Cursor pstack `0.15.51`
- **实验**：[006-teach-how-why-comparison](../experiments/006-teach-how-why-comparison/README.md)（Codex CLI `0.172.0` 隔离沙箱 4 组 10 臂：双插件 `teach` 碰撞 + `teach` 1v1 + `why` 4 臂考古对照 + `how` 1v1）
- **Verdict**：
  - `teach` → **`Skip`**（保留 Matt `teach` 为唯一 `teach`；吸收 4 条讲解与提问习惯）
  - `how` → **`Skip`**（不建 `ps-how`；吸收“四件套摸底视角”）
  - `why` → **`Adapt`**（作为首个毕业技能收录进 [`plugin/skills/ps-why/`](../plugin/skills/ps-why/SKILL.md)，零 hook、零外部依赖、MIT 署名）

## 一句话

pstack `teach` 与 Matt `teach` 是**彻底正交的假同名碰撞**：Matt `teach` 是**跨会话、写盘生成 Tufte HTML 课程与测验**的个人学习工作区，而 pstack `teach` 是**只读、反测验、并行编排 `how` + `why` + `unslop`** 的代码库当场讲解器。由于 `pstack-claude` 剥离了 `disable-model-invocation: true` 而 Matt `teach` 在 Codex 上保留 `allow_implicit_invocation: false`，双插件共装会导致连“从零学 Rust”的纯 Matt 请求都被 `pstack:teach` **静默劫持**（实验 `1b` 实证）。拆解三者后，`teach` 耦合过重且小仓即耗 539k tokens、`how` 在 `v0.9.140` 瘦身后只剩一句单 subagent prompt（小仓 2.85× 成本），均判 **`Skip`**；唯有 **`why`** 精准命中 Matt 生态的**只读 Git/PR 代码考古与认识论举证**空白，融合 `v0.9.176` 骨架与 pre-`v0.9.140` `epistemics` 精华适配为 **`ps-why`** 后，实测仅增 +5.9% token（对比 Matt `research` 的 5.09× + 脏盘副作用）即拿齐逐字引用、反迎合、推断标注与未知边界声明，判 **`Adapt`** 成为 `learn-pstack/plugin/` 首个毕业技能。

## 设计意图与并行编排机制

Ch 22 与 Ch 46 将这三个技能定义为“监督比你更聪明的模型”的**理解三件套**：代码只告诉你现在发生了什么，不告诉你为什么长这样；人类把“现行机制”和“历史动机”拆开问，再合并成能挑战、能追问的讲解。

| 技能 | 核心问题 | `v0.9.176` 正文规模 | 是否起 Subagent | 调用方（`v0.9.176`） |
| --- | --- | --- | --- | --- |
| `how` | *"How does X work?"* / *"Where should this live?"* | 28 行（单文件） | 1 个 `readonly: true` `general-purpose` subagent | 用户、`teach` |
| `why` | *"Why does X work this way?"* / 阈值与回归历史 | **16 行（正文仅 1 句）** | **0**（当前线程直查） | 用户、`teach`、`playbooks/investigation.md`、`playbooks/bug-fix.md`、`agents/comment-sicko.md` |
| `teach` | *"Help me really understand X"* | 28 行（单文件） | **2 个并行 subagent**（`how` + `why`） | 仅用户显式调用 |

### `teach` 的并行编排与表达约束（`upstream/plugins/pstack/skills/teach/SKILL.md@v0.9.176`）

1. **三段式编排**：主代理先轻读代码定向 → **并行调用 `how`（查现行实现）与 `why`（查历史动机）**（Codex 通过 `codex-tools.md:96` 映射为 `spawn_agent` fan-out；Antigravity 通过 `agy-tools.md:83` 映射为同一回复中两次 `invoke_subagent`）→ 融合输出（小改动可只跑其一）。
2. **置信度措辞不可抹平**：*"Reword freely for teaching, with one exception. Keep `why`'s confidence language intact (its hedges are findings, not style)."*（L18）——`likely` / `inferred` / `record does not answer` 是证据强度本身，不是文风修饰。
3. **五条反说教教学纪律**（L20–26）：
   - 从对话推断听众目的与已有知识，不先做摸底测验；
   - 先给通俗定义再锚定当前代码，先给 1–2 句最小完整答案，不堆墙文本、不打 `TL;DR` / `the key insight` 标签；
   - **No quizzes. No pacing theater.** 不写 `"Pause"`、不让人复述、不预告“重点来了”；
   - **渐进式拆图**：3 个以上运动部件禁止一次画全图，必须分步重画每次新增 1 个部件（`A→B` → `A→B→C` → 回流边）；空间布局问题调用生图工具画白板草图（Antigravity 映射为 `image-generator`）；
   - 全文过 **`unslop`** 技能（`upstream/plugins/pstack/skills/unslop/SKILL.md`，39 行去 AI 腔词表与句式规则）。

### 关键上游演化发现：`v0.9.140` 大瘦身与遗留映射表漂移

核查 `upstream` git 历史（`e36d113`，`v0.9.140` / sync to Cursor pstack `v0.15.43`）发现一个对评估极其关键的演进断层：

- **瘦身前（`e36d113^`）**：
  - `how` 有 3 个文件（含 `explorer-prompt.md`、`explainer-prompt.md` 与多模型 critics 角色）。
  - `why` 有 **12 个文件、900+ 行**（`SKILL.md` + 79 行 5 级置信度框架 `references/epistemics.md` + `code-archaeology.md` + Linear/Notion/Slack/Sentry/Datadog/Databricks/Incident 7 个 SaaS 数据源 + 并行 investigator/synthesizer 子代理）。
- **瘦身后（`v0.9.140` → `v0.9.176`）**：
  - `how` 被砍成 1 个 28 行文件，核心仅一句起单个 `readonly: true` subagent 的 brief（L24）。
  - `why` 被砍掉 11 个参考文件（删减 946 行），正文压缩成 **1 句话**（L16）：
    > *"Answer from the record, not the code: read the commits and PR discussions that introduced the target and each later change, and other sources if the trail is thin. Cite what the authors wrote, mark your own inferences as inferences, and say what the record does not answer."*
- **实锤移植版文档漂移（Stale Mapping Bug）**：`pstack-claude@v0.9.176` 在 `v0.9.140` 删掉旧 `why` 的多源 MCP 调查器与并行子代理后，**未清理跨平台映射表**：
  - `codex-tools.md:45` 仍将 `why` 列在 `fan-out skills` 中；
  - `codex-tools.md:110` 与 `agy-tools.md:84` 仍写着 *"List MCP servers from the tools Codex/Antigravity exposes to the session, not from `.mcp.json` or `claude mcp list`"*——而 `why/SKILL.md@v0.9.176` 里早已不存在任何 MCP 列表步骤。

## Book Claims 核对表（Ch 22 / Ch 23 / Ch 46 vs `upstream@v0.9.176`）

| Book Claim（Ch 22 / 23 / 46，基于 Cursor pstack `0.15.51`） | `upstream@v0.9.176` 实证状态 | 证据与差异说明 |
| --- | --- | --- |
| `/how`、`/why`、`/teach` 三个 `SKILL.md` 均带 `disable-model-invocation: true`，绝不自动触发（Ch 22） | **已分叉（移植版已移除）** | `pstack-claude` 自 `v0.9.8` 剥离所有公开 skill 的该字段；实验 `1b` 实证这导致 `pstack:teach` 在 Codex 共装时静默劫持 Matt `teach`。 |
| `/how` 启动 1 个 `readonly: true` 的通用子代理探索并一次性写出面向高级工程师的说明，主代理只做轻编辑（Ch 22） | **一致** | `skills/how/SKILL.md:20-28`（`general-purpose` + `readonly: true`）。 |
| `/how` 输出包含 runtime flow、key types 与 points hard to notice 三要素（Ch 22，引用 `03-understand.md`） | **不在 `SKILL.md` 正文内** | 该三要素出自 Cursor pstack 随附指南 `03-understand.md`，`skills/how/SKILL.md@v0.9.176` 仅写了一句笼统的 *"solid mental model"*。 |
| `/why` 从 commits 与 PR 讨论而非代码作答，区分作者原话、推断与记录未回答处（Ch 22） | **一致（已极简化）** | 精确对应 `skills/why/SKILL.md:16` 这一句话；原版 5 级置信度表 `epistemics.md` 已在 `v0.9.140` 删除。 |
| Investigation Playbook、Bug fix Playbook、`/teach`、`/no-comments` 均在流程中调用 `/why`（Ch 22） | **一致** | 已核实 `playbooks/investigation.md:7`、`playbooks/bug-fix.md:9`、`skills/teach/SKILL.md:18`、`agents/comment-sicko.md:26,28`。 |
| `/teach` 并行调用 `/how` 与 `/why`，保留 `/why` 置信度措辞，分步重画流程图（每次加一部件），反测验、反表演（Ch 22 / Ch 46） | **一致** | `skills/teach/SKILL.md:18-26`；实验 `2a` 完整复现了 2-subagent 并行与 3 步渐进 Mermaid 拆图。 |
| Ch 23 涵盖的是跨会话回溯（`/recall`、`/ketchup`、`/ketchup-video`），与 Ch 22 明确分界 | **一致** | `0bc133.html`（Ch 23-1）开篇即声明 Ch 22 管“当前代码如何运行及为何如此”，Ch 23 管“过往会话与工作接续”。 |

## 与 Matt skills 的 Collision 与分工矩阵

### 1. 同名碰撞：比 `tdd` 更危险的「静默劫持」

- **Codex（实验 `1a` / `1b` 实证）**：Matt `teach` 在 `agents/openai.yaml` 显式声明 `allow_implicit_invocation: false`（`SKILL.md` 带 `disable-model-invocation: true`），意味着它只响应显式 `$mattpocock-skills:teach` / `/teach`；而 `pstack:teach` 无此限制。因此当用户在双插件共装下自然语言说 *"Use the teach skill: I want to learn Rust lifetimes..."* 时，**Codex 根本不读 Matt `teach`，直接把请求交给 `pstack:teach` 并在空仓里盲起 2 个 subagent 烧掉 261k tokens**。
- **Antigravity**：技能按裸 `name` 平铺注册，直接同名覆盖冲突。

### 2. 跨生态能力分工对比（pstack 三件套 ↔ Matt `teach` / `research` / `wait-what`）

| 维度 | pstack `teach` | Matt `teach` | pstack `how` | pstack `why` (`v0.9.176`) | Matt `research` | Matt `wait-what` |
| --- | --- | --- | --- | --- | --- | --- |
| **核心定位** | 只读代码库/PR 当场讲透 | 有状态跨会话课程工作区（任意学科） | 单只读 subagent 架构摸底 | 只读 Git/PR/ADR 代码考古 | 后台代理查外部一手资料并写文档 | 上一条回复没听懂时换简化英语重讲 |
| **磁盘副作用** | 零写入 | **重写入**（`MISSION.md`、`lessons/*.html`、`assets/`、`learning-records/`） | 零写入 | 零写入 | **写盘**（往仓库写 `docs/research/*.md`） | 零写入 |
| **测验与学习法** | **明令禁止测验**（防表演、重当场听懂） | **强制测验与间隔检索**（Storage strength > Fluency） | 无 | 无 | 无 | ASD-STE100 + `GLOSSARY.md` |
| **认识论举证** | 继承并强制保留 `why` 置信度措辞 | 要求外部高信任引用 | 无 | **强项**：作者原话 / 推断 / 未知边界 | 要求引用一手源，但不分推断与未知边界 | 无 |
| **实验 006 实测成本** | 539k in / 88.2s / 2 sub | 297k in / 170.7s / 写 `/tmp` HTML | 237k in / 81.6s / 1 sub | **131k in / 45.1s / 0 sub**（`ps-why`: **124k / 36.2s**） | 598k in / 108.9s / 1 sub / 脏盘 | — |

## Sandbox / Coexistence Experiment 摘要

完整实验搭建、10 臂指标与逐组分析见 [experiments/006-teach-how-why-comparison/README.md](../experiments/006-teach-how-why-comparison/README.md)。核心实证：

1. **双插件 `teach` 静默劫持（`1b`）**：空仓里发纯 Matt `teach`（学 Rust 生命周期）请求，模型 0 次读取 Matt `teach`，反而读取 `pstack:{teach,how,why,unslop}` 并起 2 个 subagent（261.7k tokens）。
2. **`teach` 正交性验证（`2a` vs `2b`）**：同一 3 文件代码库，`2a` 并行跑 2 subagent 给出 3 步渐进 Mermaid 图但耗 539k tokens；`2b` 耗时 170.7s 在仓外 `/tmp` 生成了带重试模拟器的交互式 HTML 课 + 3 道测验题 + 1 张一次性大图。
3. **`why` 性价比碾压与 `ps-why` 验证（`3a`/`3b`/`3c`/`3d`）**：
   - Matt `research`（`3c`）在代码考古题上耗 598k tokens（`ps-why` 的 **4.81×**）、108.9s，并往仓库写入 `docs/research/retry-and-batch-constants.md`。
   - 裸基线（`3a`）虽能翻出 commit，但把对 `BATCH_SIZE=25` 的猜测直接写成肯定事实，且未正面反驳用户的错误“30s SLA”假设。
   - 自建适配版 **`ps-why`（`3d`）** 去掉过期平台映射、补回 pre-`v0.9.140` `epistemics` 的逐字引用与反迎合规则后，以 **124.4k input tokens（仅比基线多 +5.9%）、36.15s（比上游 `3b` 更快）、0 subagent、0 写入**，成为唯一同时完成逐字 blockquote 引用、正面证伪预埋假设、`Inference:` 显式标注与完整未知来源清单的实验臂。
4. **`how` 成本与收益（`4a` vs `4b`）**：`4b` 起 1 个只读 subagent 确实多抓出了 4 条运行期隐患（含 `clock` vs `Date.now()` 不一致），但付出 **2.85× input tokens（237k vs 83k）与 2.28× 耗时（81.6s vs 35.8s）**，且该价值源于提问视角而非 `how/SKILL.md` 本身。

## Verdict（分别判定）

### 1. `pstack teach` → **`Skip`**
- 与 Matt `teach` 直接同名且在 Codex 共装下存在静默劫持风险（ADR-0002 默认归 Matt）。
- 强依赖 `how` + `why` + `unslop` + 平台映射 + 生图工具，小仓库即耗 539k tokens，不适合拆成独立重编排 skill。
- **沉淀进知识库的可复用习惯**：① 讲解 3+ 部件系统时要求**渐进式拆图**（分步重画、每次加 1 部件）；② 严禁在改写讲解时抹平证据置信度措辞；③ 反表演与先给 1–2 句最小完整答案；④ 用 **"convince me"** 让 agent 把单向讲解转成可反驳的论证。

### 2. `pstack how` → **`Skip`**
- `v0.9.140` 瘦身后正文仅剩一句单只读 subagent 提示词，性价比在中小仓库为负（2.85× token），在大型仓库可直接按需调用 harness 原生只读子代理（如 Antigravity `research`）。
- **沉淀进知识库的可复用习惯**：改大代码前先索要“runtime flow + key types + ownership/layering + easy-to-miss gotchas”四件套只读摸底。

### 3. `pstack why` → **`Adapt` → [`plugin/skills/ps-why/`](../plugin/skills/ps-why/SKILL.md)**
- **首个毕业进 `learn-pstack/plugin/` 的 Curated Skill**，严格满足 ADR-0002：
  - 命名 `ps-why`，零 `SessionStart` hook，保留 Lauren Tan & Michael Denyer MIT 署名与 [`plugin/NOTICE.md`](../plugin/NOTICE.md)。
  - 精准补齐 Matt 生态的**只读代码考古 + 认识论举证**空白，在 `description` 中明确与 Matt `research` 分界（只读考古用 `ps-why`，查外部文档并落盘 Markdown 用 Matt `research`）。
  - 去除 `upstream@v0.9.176` 中已过期的 `poteto-mode/references/*-tools.md` 死链，融合 pre-`v0.9.140` `epistemics.md`（逐字引用、反迎合、反事后合理化、证据矛盾并列、声明搜索边界与未知）与 `code-archaeology.md`（`git log -S/-G` / `git blame` / `gh pr`），经实验 `3d` 实证优于上游原版且近乎零额外开销。
