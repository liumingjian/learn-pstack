# 5 · 元引导与提示词微工具：`automate-me`、`poteto-help`、`bro`、`in-your-own-words`、`reframe`、`sharpen` 与 `what-did-i-get-done`

- **Upstream Snapshot**：`v0.9.176`（commit `73c7013`，涉及 `upstream/plugins/pstack/skills/{automate-me,poteto-help,bro,in-your-own-words,reframe,sharpen,what-did-i-get-done}/SKILL.md`、`upstream/plugins/pstack/skills/poteto-help/references/{prompting,recipes}.md`，以及 `upstream/NOTICE.md`、`upstream/tools/forks.json`、`upstream/tools/generate.mjs`、`upstream/plugins/pstack/skills/poteto-mode/references/{codex-tools,agy-tools}.md`）
- **Matt 与 Harness 对照基线**：`mattpocock-skills`（`writing-for-agents` + `SKILL-MECHANICS.md`、`grilling`、`domain-modeling`）、Antigravity 内置 `automation` / `agy-customizations`、Stitch `enhance-prompt`
- **Issue**：#26
- **Reference Source**：
  - Ch [26](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/e5f103)（`/automate-me` 与 `/make-bot-ui`）
  - Ch [37](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c22a83)（`/unslop`、`/bro` 与 `/technical-writing`）
  - Ch [42-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c8e874) & Ch [42-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c8e874-2)（`/poteto-help` 及其 `prompting.md` / `recipes.md`）
  - Ch [43](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/69c698)（开工前三件套：`/in-your-own-words`、`/sharpen`、`/reframe`）
  - Ch [23-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/0bc133) & Ch [23-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/0bc133-2)（上下文回顾谱系参照：`/recall`、`/ketchup`、`/ketchup-video`）
- **实验**：[018-meta-and-micro-prompts](../experiments/018-meta-and-micro-prompts/README.md)（Codex CLI `0.172.0` 隔离沙箱三组 16 臂实测）
- **单项 Verdict 总览**：
  - `sharpen` → **`Adapt`**（`plugin/skills/ps-sharpen/SKILL.md`）
  - `reframe` → **`Adapt`**（`plugin/skills/ps-reframe/SKILL.md`）
  - `automate-me` → **`Skip`**（吸收“工作区限定 + 多时间片交叉验证 + 反泛泛规则过滤”思想）
  - `poteto-help` → **`Skip`**（强耦合完整 pstack 目录；抽取 `references/prompting.md` 提示词心法进知识库）
  - `bro` → **`Skip`**（6 行 3 句微技能，实测零/负增量，纯常驻槽税）
  - `in-your-own-words` → **`Skip`**（6 行 1 句微技能，实测零增量，保留为工作心法即可）
  - `what-did-i-get-done` → **`Skip`**（来自 `cursor-team-kit`，过滤 WIP/合并有效但有未合并分支盲区且单仓极简，一句话/git alias 更轻）

## 一句话

这批 7 个 skill 把 **“什么值得进 Curated Plugin，什么只配写进个人知识库”** 的分界线切得极清：**结构化认知框架（`sharpen`、`reframe`）哪怕只有 15 行、零外部依赖，也能在实测中把空泛套话扭转为读一手源码、可验证、可消歧的工程输出，改写为 `ps-sharpen` / `ps-reframe` 后还比原版再省 22%–39% token；而 1–3 句口令型微技能（`bro`、`in-your-own-words`）在 `pstack-claude` 剥离 `disable-model-invocation: true` 后白占每轮上下文却产出 0 增量；强耦合全套目录的元技能（`automate-me`、`poteto-help`）和极简单仓脚本型技能（`what-did-i-get-done`）则在 Matt `writing-for-agents` 与原生 harness 能力面前失去独立安装价值**。

---

## 一、七项源码剖析、版权溯源与依赖拓扑（`v0.9.176`）

### 1. 共性架构发现：`pstack-claude` 对 `disable-model-invocation: true` 的系统性剥离

审读 `upstream/tools/generate.mjs:194-195, 625-642` 发现一个对评估本批技能至关重要的移植层机制：
- **Cursor pstack** 原版在几乎所有非自动路由技能（含本批全部 6 个 pstack 源技能：`automate-me`、`poteto-help`、`bro`、`in-your-own-words`、`reframe`、`sharpen`）的 frontmatter 都设置了 `disable-model-invocation: true`，使其成为纯用户手动调用技能、**零常驻上下文负载**（对照 Matt `writing-for-agents/SKILL-MECHANICS.md` 的 *Context load vs Cognitive load* 模型）。
- **`pstack-claude`** 自 `v0.9.8` 起由生成器**强行删除所有公开技能的 `disable-model-invocation: true`**（仅将 `principle-*` 转为 `user-invocable: false`）。这意味着在 `pstack-claude` 中，哪怕是正文只有 1 句话的 `in-your-own-words` 和 3 句话的 `bro`，其 description 也会在**每一轮对话中常驻上下文并参与触发竞争**——这直接放大了低密度微技能的上下文税。

### 2. 元引导双雄：`automate-me` 与 `poteto-help`

| 技能 | 行数 | 版权溯源（`upstream/NOTICE.md`） | 外部依赖面 | 核心机制 |
| --- | ---: | --- | --- | --- |
| **`automate-me`** | 111 | `cursor/plugins/pstack @ e46364b`（`(c) 2026 Lauren Tan`, MIT） | **极重**：4 份平台映射（`codex-tools.md` / `agy-tools.md` 等）、`reflect/scripts/claude-project-dir.mjs`、`poteto-mode`（子代理推理级别与模板形状）、`plugin-dev:skill-development`、`unslop`、`AskUserQuestion` | 并非通用的“任务自动化向导”（其 `When not to use` 明确排除了单任务/窄流程技能），而是**个人 `-mode` 技能生成器**：按工作区隔离切分近 2–4 周会话历史为 3 个时间片，派并行子代理挖掘重复 2+ 片的偏好信号，辅以 1–2 轮多选题，套用 `poteto-mode` 形态起草 `<handle>-mode/SKILL.md` 并走 worktree + PR 落地。 |
| **`poteto-help`** + `references/{prompting,recipes}.md` | 149 + 51 + 51 | `cursor/plugins/pstack @ 2cbf585`（`(c) 2026 Lauren Tan`, MIT）+ `tools/forks.json:39-44` `port-feature` fork（`(c) 2026 Michael Denyer`, MIT） | **全目录强耦合**：索引全套 ~34 个 pstack 技能、22 个 Playbook、24 条 Principle、`setup-pstack/references/runtimes.md`、`poteto-mode` 与多平台映射 | pstack 官方导航台：先判别 5 类诉求（安装配置 / 用 `poteto-mode` 开工 / 选技能 / 排障 / 二次定制）并检查模型表与验证技能状态，**对“怎么用”类问题绝不直接开工**，而是先读目标技能源文件再返回“结论 + 一段可直接发送的提示词 + 源码链接”。其两个附属文件反而是宝藏——`references/prompting.md`（51 行）把高效向 agent 提需求凝练为 7 条通用铁律，`references/recipes.md`（51 行）提供 5 类场景的提示词模板。 |

### 3. 提示词微工具四件套：`bro`、`in-your-own-words`、`sharpen`、`reframe`

四个技能全部**零外部依赖**（不引用平台映射、模型表或兄弟技能），均源自 `cursor/plugins/pstack`（`(c) 2026 Lauren Tan`, MIT），但信息密度呈现截然两极：

- **`bro`**（6 行，正文 3 句 27 词，`@ 4612556`，`tools/forks.json:21-26` 仅扩充 description 触发词）：要求模型不用术语、像人对话一样简短重述上一条回复。
- **`in-your-own-words`**（6 行，正文仅 1 句 18 词，`@ 99743e9`）：正文几乎逐字重复自己的 frontmatter description——要求模型在动手前用自己的话复述用户目标与要解决的问题。
- **`sharpen`**（15 行，正文 10 行，`@ 99743e9`）：在重写提示词前强制回答 4 个深化问题（顶级专家会做而我没问的事、最原始的一手材料、具体方法与工具、独立于双方主观判断的外部检验标准），再产出“**更深但不扩大范围**（deeper, not bigger）”的重写版提示词，并把“**可由实验/原型决断的技术选择**”与“**必须留给人拍板的产品/偏好选择**”一刀切开。
  - *细节隐患*：原版 `SKILL.md` 正文未显式写出“只返回提示词、不要直接改文件或开工”（该约束只写在 `poteto-help` 和 README 里）。
- **`reframe`**（15 行，正文 10 行，`@ ca782ed`）：面向“说不出专业术语、只能用大白话描述痛点”的前置认知工具。强制从用户真实文件和描述出发，先对模糊描述做 **2–3 个候选问题消歧（附区分信号）**，再按架构杠杆排序教授 **8–12 个专业术语**（含义、对应描述片段、**经打开核验的真实项目/论文链接**、能用来向 agent 提什么要求），借用 **2–3 个邻域学科的同构解法并明示类比失效边界**，补齐漏提风险，最后用新术语重写描述。要求“核验不了的引用一律删掉”。
  - *细节隐患*：原版未写离线/无网降级规则——在禁止外网的沙箱里容易反复重试或被迫保留未验链接。

### 4. `what-did-i-get-done`（31 行，零依赖，源自 `cursor-team-kit`）

- **来源与移植**：按 `upstream/NOTICE.md:16, 38`，与 `deslop` 同属 `cursor/plugins/cursor-team-kit @ e46364b`（`(c) 2026 Cursor`, MIT，`LICENSE-cursor-team-kit`），被 `pstack-claude` 原样搬入，**无任何 `forks.json` 修改**，也未被 Zenn *Cursor pstack* 一书收录。
- **工作流与护栏**：解析时间窗为具体日期 → 按当前 `git config user.email` 读取窗口内提交 → 排除合并提交与未提交变更 → 过滤格式/导入/微重命名等纯表面改动 → **严禁臆测意图或动机，只做功能性描述** → 输出含真实日期范围的极简状态更新（附 2–5 条主要变更）。
- **设计盲区**：未明确是仅看当前分支 `HEAD` 还是跨 `--all` 分支扫描，也未规定如何区分“已合入主干的已交付变更”与“仍在未合并功能分支上的提交”。

---

## 二、Book Claims 核对

| # | Book Claim（基于 Cursor pstack `0.15.51`） | 核对结果 | 证据（`upstream@v0.9.176` / 实验 018） |
| :---: | --- | --- | --- |
| 1 | 📖 Book Claim (ch. [26](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/e5f103) / [37](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c22a83) / [42-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c8e874) / [43](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/69c698)) `automate-me`、`poteto-help`、`bro`、`in-your-own-words`、`sharpen`、`reframe` 均设置 `disable-model-invocation: true`，仅在用户显式输入命令时运行 | ⚠️ **differs in port** | `upstream/tools/generate.mjs:625-642` 在构建阶段移除了所有公开技能的 `disable-model-invocation: true`；在 `v0.9.176` 中这 6 个技能的 frontmatter 均只有 `name` 与 `description`，会常驻模型触发目录。 |
| 2 | 📖 Book Claim (ch. [26](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/e5f103) / [42-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c8e874-2)) `poteto-help` 选技能表收录 `/make-bot-ui` 与 `/no-prose`；`/automate-me` 写 `.cursor/skills/<handle>-mode/SKILL.md` 并调用 Cursor `create-skill` | ⚠️ **differs in port** | `upstream/plugins/pstack/skills/@v0.9.176` **未包含** `make-bot-ui` 与 `no-prose`（`tools/forks.json:41` 明示剔除 `make-bot-ui`）；`automate-me` 改写为 `.claude/skills/` + `plugin-dev:skill-development` + `claude-project-dir.mjs`，再由 `codex-tools.md` / `agy-tools.md` 二次打补丁。 |
| 3 | 📖 Book Claim (ch. [26](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/e5f103)) `automate-me` 仅扫描当前工作区历史（绝不跨项目读私聊）、要求 2+ 时间片交叉验证并丢弃单次噪音，且对单一窄流程明确退回普通技能而非 `-mode` 技能 | ✅ **confirmed** | `automate-me/SKILL.md:36-47, 94, 107-110` 完全吻合；实验 018 `A2` 实测未泄露无关项目会话、剔除了 11/20 单次长文例外、并把周五发布流程拆出为独立技能。 |
| 4 | 📖 Book Claim (ch. [42-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c8e874) / [42-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c8e874-2)) `poteto-help` 对“怎么用”问题绝不直接开工，读目标文件后给出答案、可复制提示词和源码链接 | ✅ **confirmed**（含移植分叉） | 实验 018 `C3` 实测严守不改代码、参考 `prompting.md` / `recipes.md` 返回提示词与 GitHub 链接；但在端口版中，链接与安装命令已重写为 `pstack-claude` 多 runtime 体系（`forks.json:39-44`）。 |
| 5 | 📖 Book Claim (ch. [43](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/69c698)) `/sharpen` 不直接执行任务，仅通过 4 问深化提示词并分离实验可决项与人类决策项；`/reframe` 做问题消歧、8–12 排序术语、邻域类比与引用核验并可串接 `/sharpen` | ✅ **confirmed**（细微缺口） | 实测 `B1b` 与 `B2b` 均保持只读（`dirty=False`）且严格兑现全部步骤；但 `sharpen/SKILL.md` 正文并未显式写“不执行任务”（仅靠语境暗示），`reframe/SKILL.md` 未写离线降级条款，改写版 `ps-sharpen` / `ps-reframe` 已补齐。 |
| 6 | 📖 Book Claim (ch. [37](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c22a83) / [43](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/69c698)) `/bro`（3 句）与 `/in-your-own-words`（1 句）作为独立技能存在 | ✅ **confirmed**（实测性价比低） | 源码行数与内容完全吻合，但实验 018 `B3` / `B4` 证明两者相对直接一句话提问均为 0 增量，剥离 `disable-model-invocation` 后徒增常驻触发槽成本。 |

---

## 三、Collision 分析（vs Matt skills 与多 Harness）

| 评估对象 | Matt skills / Harness 对应 | Collision 与互补判断 | 多 Harness 摩擦 |
| --- | --- | --- | --- |
| **`automate-me`** | Matt `writing-for-agents`（`SKILL.md` + `SKILL-MECHANICS.md`）<br>Antigravity `agy-customizations` & `automation`（定时任务）<br>Codex 内置 `skill-creator` | **重度重叠 + 范式不合**：日常开发以 `AGENTS.md` / `GEMINI.md` 承载跨会话常驻习惯、以独立 skill 承载窄流程、以 harness 原生定时自动化跑周期任务；再维护一套 `poteto-mode` 风格的 `<handle>-mode` 反而制造平行配置层。 | **高摩擦**：硬编码 `claude-project-dir.mjs`、`.claude/skills/`、`plugin-dev:skill-development`、`unslop`、`poteto-mode` 与 4 份平台映射。 |
| **`poteto-help`** | 无直接对应（属 pstack 自带说明书路由器） | **强耦合冲突**：一旦按 ADR-0002 只采用 Curated Plugin 子集而非整包 pstack，`poteto-help` 的导航表几乎处处失效，还会推荐未安装的 `/poteto-mode`、`/setup-pstack` 与兄弟技能。 | **高摩擦**：依赖完整 pstack 目录树与 `setup-pstack/references/runtimes.md`。 |
| **`bro`** / **`in-your-own-words`** | 直接自然语言提问（零安装） | **触发槽税**：两者各仅 6 行（27 词 / 18 词），任何现代模型对一句话自然语言指令的执行质量已与挂技能持平，常驻 description 只会稀释其他真正有价值的技能触发精度。 | 零依赖，但不值得占技能槽。 |
| **`sharpen`** | Matt `grilling`（多轮交互式设计树拷问）<br>Stitch `enhance-prompt`（专攻 UI/DESIGN.md 界面提示词） | **精准互补、零 Collision**：`grilling` 适合多轮交互对话厘清未定设计；`enhance-prompt` 仅用于 UI 界面生成；`ps-sharpen` 是一次性只读**工程任务提示词深化器**（先读源码、4 问挖深、分离原型验证与人工拍板），在派发复杂实现或无人值守任务前极具价值。 | **零摩擦**（纯指令、0 子代理、跨 Claude Code / Codex / Antigravity 通用）。 |
| **`reframe`** | Matt `domain-modeling`（整理项目内部 `GLOSSARY.md` 与 ADR） | **阶段互补、零 Collision**：`domain-modeling` 沉淀项目内部统一语言；`ps-reframe` 解决**开工前“我甚至不知道业内管这类问题叫什么”**的外部术语发现与跨学科借词，其输出的重写描述可直接喂给 `ps-sharpen`。 | **极低摩擦**（补上离线引用降级条款后，在离线与联网沙箱均可稳定运行）。 |
| **`what-did-i-get-done`** | 无直接对应（Matt `pr` 仅写单个 PR 描述） | **无 Collision，但收益过薄**：仅覆盖单仓 `git log` 时间窗汇总，与跨仓/PR 状态聚合相比过于单薄，且用一句话提示或本地 git alias 即可达到同等效果。 | **零摩擦**（纯 git 只读命令）。 |

---

## 四、Sandbox Experiment 摘要（Experiment 018）

完整夹具脚本、Prompt 与 16 臂明细见 [experiments/018-meta-and-micro-prompts/README.md](../experiments/018-meta-and-micro-prompts/README.md)。核心定量对照如下：

| 组别与臂 | Wall (s) | Input Tokens（相对组基线） | 回复词数 | 决定性实证观察 |
| --- | ---: | ---: | ---: | --- |
| `A1` Baseline Automate | 66.08 | 211,817 (`1.00×`) | 506 | 选对 `AGENTS.md` + release skill + 定时自动化，但未挖历史、规则全靠猜测 |
| `A2` `pstack:automate-me` | 86.14 | 213,891 (`1.01×`) | 260 | 精准挖出 3 份工作区历史、剔除 11/20 单次噪音且未跨项目泄密；**但追查 4 个缺失兄弟技能失败，产出需手动唤起的 `alex-mode`** |
| `A3` Matt `writing-for-agents` | 75.93 | **68,380 (`0.32×`)** | 417 | **省 68% token、零外部依赖**，按 Context Load 原则给出最干净的 `AGENTS.md` + `disable-model-invocation: true` 发布技能方案 |
| `B1a` Baseline Sharpen | 15.32 | 20,259 (`1.00×`) | 300 | **未读 `src/settings-form.ts`**，泛泛虚构 React `component re-renders`；未区分实验与人工决策 |
| `B1b` `pstack:sharpen` | 35.19 | 105,308 (`5.20×`) | 301 | 读源码命中 `hydrateFromServer` 覆写 bug，输出 4 项深化分析、确定性测试方法与原型/人工决策分界，`dirty=False` |
| `B1c` **改写 `ps-sharpen`** | 38.63 | **64,307 (`3.17×`)** | 334 | **比原版省 39% token**，精确定位 4 个方法名与 6 条红绿回归用例，显式分离实验可决项与人工产品决策，`dirty=False` |
| `B2a` Baseline Reframe | 17.21 | 41,263 (`1.00×`) | 247 | 仅列 8 个无排序泛术语；**0 问题消歧、0 邻域类比、0 漏提风险、0 核验引用** |
| `B2b` `pstack:reframe` | 90.45 | 262,955 (`6.37×`) | 794 | 3 候选问题消歧 + 10 排序术语与真实文档链接 + 3 邻域类比（含失效边界）+ 5 漏提不变量 + 架构级重写，`dirty=False` |
| `B2c` **改写 `ps-reframe`** | 78.20 | **204,157 (`4.95×`)** | 923 | **比原版省 22% token、快 14%**，附精确行号与状态转换表、直指 `keepDirtyOnReinitialize` 模式、6 项漏提风险，`dirty=False` |
| `B3a` / `B3b` `in-your-own-words` | 11.98 / 13.84 | 41,103 / 41,820 (`1.02×`) | 133 / 115 | **内容与结构近乎一致**，挂载 6 行微技能带来 +15.5% 耗时且无实质增益 |
| `B4a` / `B4b` `bro` | 14.34 / 16.57 | 40,772 / 41,100 (`1.01×`) | 64 / 70 | **零/负增益**：基线保留了 `4.8 seconds` 精确指标，`bro` 反而模糊掉数字且耗时 +15.5% |
| `C1` Baseline Done | 21.92 | 65,221 (`1.00×`) | 63 | 正确过滤作者/窗口/样式提交并标出未合并分支，**但泄露了未提交 WIP（`multi-currency FX`）与合并措辞** |
| `C2` `pstack:what-did-i-get-done` | 23.26 | 85,328 (`1.31×`) | 48 | **100% 剔除 WIP、合并、队友、窗口外与样式提交**，但把未合并分支提交混作已交付项未标分支状态 |
| `C3` `pstack:poteto-help`（独立） | 61.72 | **220,066** | 154 | 严守不改代码并给出提示词，但**耗 220k token 追查 4 个缺失兄弟技能**，证实不可脱离全包独立安装 |

---

## 五、单项 Verdict 与 Curated Plugin 落地

### 1. `sharpen` → Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-sharpen/SKILL.md`）

- **版权溯源**：源自 `cursor/plugins/pstack @ 99743e9`（`(c) 2026 Lauren Tan`, MIT）。
- **理由**：以 15 行零依赖成本实现了决定性的行为扭转——强迫模型在重写提示词前先读真实源码、挖出顶级从业者才会查的一手证据/工具/外部校验，并明确划分“原型实验决断 vs 人工拍板”。与 Matt `grilling`、Stitch `enhance-prompt` 零碰撞。
- **改写要点**：更名 `ps-sharpen`（ADR-0002）；显式补上**严格只读/严禁改文件或直接开工**护栏与**先读一手上下文**步骤；在 description 中写明与 `ps-reframe`、Matt `grilling`、Stitch `enhance-prompt` 的分工。复验 `B1c` 不仅保持全部深化质量，还比原版节省 **39% token**。

### 2. `reframe` → Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-reframe/SKILL.md`）

- **版权溯源**：源自 `cursor/plugins/pstack @ ca782ed`（`(c) 2026 Lauren Tan`, MIT）。
- **理由**：实验 018 Suite B 中收益跨度最大的技能——把单薄的 8 行术语清单升级为包含候选问题消歧、按架构影响排序的 10 项术语与可执行问法、3 个跨学科类比及失效边界、6 项漏提不变量和架构级重写描述的完整前置框架，且可直接串接 `ps-sharpen`。与 Matt `domain-modeling` 阶段互补、零碰撞。
- **改写要点**：更名 `ps-reframe`；显式加入**严格只读**约束；新增**离线/无网降级条款**（无网时删掉未核验 URL 而非编造或死循环抓取，并单行说明）；在 description 中界定与 `ps-sharpen` 和 Matt `domain-modeling` 的协作关系。复验 `B2c` 较原版省 **22% token** 且快 14%。

### 3. `automate-me` → Verdict：**`Skip`**

- **版权溯源**：源自 `cursor/plugins/pstack @ e46364b`（`(c) 2026 Lauren Tan`, MIT）。
- **理由**：重度依赖 `poteto-mode`、`plugin-dev:skill-development`、`unslop`、`claude-project-dir.mjs` 与 4 份平台映射；目标产物（需手动唤起的个人 `-mode` 技能）不如 `AGENTS.md` + 用户触发任务技能 + harness 原生定时自动化自然；实测 `A3` Matt `writing-for-agents` 以 1/3 token 给出更干净的落地方案。
- **已吸收的设计思想**：工作区隔离的会话历史挖掘（绝不跨项目 glob）、2+ 时间片交叉确认再沉淀规则（过滤单次例外）、拒绝泛泛空话（仅写具体非默认规则）。

### 4. `poteto-help`（含 `references/{prompting,recipes}.md`）→ Verdict：**`Skip`**

- **版权溯源**：源自 `cursor/plugins/pstack @ 2cbf585`（`(c) 2026 Lauren Tan`, MIT）+ `pstack-claude` `port-feature` fork（`(c) 2026 Michael Denyer`, MIT）。
- **理由**：与完整 pstack 目录强绑定，独立挂载会追查缺失兄弟技能（`C3` 耗 220.1k token）并推荐未安装的 `/poteto-mode`；本仓库采用 **Curated Plugin** 路线，导航职责应由极简文档/README 承担，无需常驻路由技能。
- **已吸收的提示词心法（源自 `references/prompting.md`）**：
  1. **Put in / Leave out**：给目标、可判对错的完成检查、要看的真证据、已知线索与硬约束；**不写**“具体怎么做”、手写技能串联顺序，且在 agent 复述问题前先**扣住自己的归因猜测**以防锚定偏差。
  2. **Design before the plan**：不要接受第一版抽象方案；先让原型回答开放问题（共享包/API 先写 README/教程再倒推实现），设计敲定后再拆带检查点的计划。
  3. **Before stepping away & Steer in one line**：离开前给可重复判定的完成谓词、独立 worktree、预答停顿点、决策日志与卡死退出条件；跑偏时用一句话重申目标或点出工程原则纠偏。

### 5. `bro` & `in-your-own-words` → Verdict：**`Skip`**

- **版权溯源**：`bro` 源自 `cursor/plugins/pstack @ 4612556`（`(c) 2026 Lauren Tan`, MIT，含 `pstack-claude` description 触发词微调）；`in-your-own-words` 源自 `cursor/plugins/pstack @ 99743e9`（`(c) 2026 Lauren Tan`, MIT）。
- **理由**：正文仅 1–3 句，实验 018 `B3` / `B4` 证实两者相对一句自然语言要求 **零正向增益**（`bro` 甚至丢失了关键延迟数字），却因端口版剥离 `disable-model-invocation: true` 而每轮白占触发槽。作为操作习惯记入个人知识库远比装技能划算。

### 6. `what-did-i-get-done` → Verdict：**`Skip`**

- **版权溯源**：源自 `cursor/plugins/cursor-team-kit @ e46364b`（`(c) 2026 Cursor`, MIT，`LICENSE-cursor-team-kit`），原样搬入无 fork。
- **理由**：虽在排除未提交 WIP 与合并噪音上优于无 skill 基线（`C2` vs `C1`），但存在“把未合并分支提交混作已交付项”的盲区，且仅限单仓 `git log` 摘要，逻辑极薄（31 行），不值得在 **Curated Plugin** 中独占一个技能槽。吸收其核心纪律（限定作者邮箱、排除合并提交与未提交 WIP、过滤纯样式改动、只述功能不臆测动机，并补上显式标注未合并分支）为日常提示习惯或本地脚本即可。
