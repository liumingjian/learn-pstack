# 3 · 重叠对照：pstack `architect` ↔ Matt `codebase-design` / `improve-codebase-architecture` / `domain-modeling` / `to-spec`

- **Upstream Snapshot**：`v0.9.176`（`upstream/plugins/pstack/skills/{architect,arena}/SKILL.md`，对照 `e36d113` / `v0.9.140` 瘦身前后历史及被删的 `references/{design-red-flags,rationale-template,runner-prompt}.md`，以及 `tools/forks.json`、`plugins/pstack/models.json`、`poteto-mode/references/{codex-tools,agy-tools}.md`、`poteto-mode/playbooks/{feature,bug-fix,refactoring,perf-issue}.md`）
- **Matt 对照基线**：`mattpocock-skills` `1.3.2`（`skills/engineering/codebase-design/{SKILL.md,DEEPENING.md,DESIGN-IT-TWICE.md}`、`skills/engineering/improve-codebase-architecture/{SKILL.md,HTML-REPORT.md}`、`skills/engineering/domain-modeling/SKILL.md`、`skills/engineering/to-spec/SKILL.md`）
- **Issue**：#12
- **Reference Source**：Ch [25-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/2df1db)（`/architect` 主节）、Ch [25-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/2df1db-2)（`/arena` 与并行设计分工）、Ch [48](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/f87769)（Key point 9–10：用骨架定设计、遇重复 workaround 推翻重来）；书中依据 Cursor pstack `0.15.51`
- **实验**：[008-architect-comparison](../experiments/008-architect-comparison/README.md)（Codex CLI `0.172.0` 隔离沙箱 4 臂对照：`pstack architect` vs Matt `codebase-design` vs Matt `improve-codebase-architecture` vs 无 skill 基线）
- **Verdict**：**`Skip`**（不收录进 `plugin/`；日常设计以 Matt `codebase-design` + `improve-codebase-architecture` + `domain-modeling` + `to-spec` 为主框架，吸收 `pstack architect` 独有的 4 条代码优先与编码期对账/推翻习惯）

## 一句话

`pstack architect` 的核心哲学是**“用代码骨架而非散文做设计，并在编码期持续校验、遇重复补丁即推翻”**——但经过 `v0.9.140`（`e36d113`）大瘦身后，其正文已压缩为 **3 句话**（删光了最精华的 3 份参考文档，大设计外包给 `arena`），且移植版保留的 `forks.json` 契约对账条款甚至出现了指向“已不存在的草图与 rationale 文档”的悬空引用。对照 Matt 工程套件可见：**`improve-codebase-architecture`（上游扫描发现）、`domain-modeling`（领域术语与 ADR）、`to-spec`（散文式 Issue 规格）均与 `architect` 阶段互补**，唯有 **`codebase-design`（Deep Modules 共享词汇 + `DEEPENING.md` 依赖分层 + `DESIGN-IT-TWICE.md` 并行双设计）与 `architect` 高度重叠，且存在显式术语冲突（`codebase-design` 严禁说 `boundary`，强制说 `seam`）与隐式触发 Collision**。实验 008 实证：`pstack architect@v0.9.176` 虽最省 token（+9%）且是唯一在单线程内对比了两种异构方案的臂，却产出了更浅的 **10 模块**结构与歧义联合返回类型；而 Matt `codebase-design` 直接收敛出全场最深的 **6 模块**结构与清晰重载契约。因此判 **`Skip`**，保留 Matt 为唯一设计主框架，仅将 `architect` 的 4 条高频习惯沉淀为工程规则。

## 设计意图、演化断层与依赖链

### 1. `v0.9.176` 正文解剖（20 行、仅 3 句实质指令）

打开 `upstream/plugins/pstack/skills/architect/SKILL.md`（`v0.9.176`），去掉 frontmatter 与 4 行跨平台映射链接后，正文只有三段话：

1. **核心单线程循环（L16）**：动手写代码前先追踪改动波及的所有系统，画出**两种不同形状的骨架**（types、signatures、module boundaries），按三条准绳择优——**每块状态只有一个 owner、每件事只有一种做法、调用方需要知道的最少**；若实现阶段同类 workaround 反复出现，直接重新设计而非打补丁。
2. **大设计升级出口（L18）**：面对大型或存在分歧的设计，不再独自画草图，转交 **`arena`** 技能跑多模型并行竞标与嫁接。
3. **移植版 policy fork（L20，`tools/forks.json` 自 `v0.9.34` 维护，`upstream: "not-proposed"`）**：在每个实现单元结束或向下一个 worker 交接契约前，必须将已接受的偏离与保存的设计草图及 rationale 对账并记录批准来源；保留未接受的改动与分歧可见，绝不为了事后合理化已写代码而修改草图。

> [!NOTE]
> **实锤移植版悬空引用（Fork–Slimdown Drift）**：`v0.9.140` 删去了 `architect` 原有的 Phase A–E 与 `references/rationale-template.md`，不再规定草图和 rationale 写在哪里、长什么样；但 `pstack-claude` 将 `v0.9.34` 的 policy fork 原封不动保留为 L20，导致正文里出现 *"compare accepted deviations with the saved sketch and rationale"* 的悬空指代。同类演进残留也出现在 `figure-it-out/SKILL.md:35`，仍写着 *"run the **architect** skill (it runs **arena**)"*（无视了 `v0.9.140` 已把 `arena` 改为条件触发）。

### 2. `v0.9.140`（`e36d113`）大瘦身前后对比

核查 `upstream/` git 历史（`e36d113`，同步 Cursor pstack `v0.15.43`），`architect` 经历了与 `how` / `why` 同步的剧烈瘦身：

| 维度 | `v0.9.140` 之前（`e36d113^`） | `v0.9.140` → `v0.9.176` |
| --- | --- | --- |
| **文件数与体量** | 4 个文件（100 行 `SKILL.md` + 3 份 `references/*.md`） | **1 个文件、20 行**（3 句实质指令） |
| **阶段结构** | 5 个显式阶段（带 todolist）：`Ground` → `Sketch` → `Agree (opt-in)` → `Implement` → `Scrap` | 压缩为一段连续散文，无显式阶段清单 |
| **默认是否调 `arena`** | **每次必调**（`models.json` 专设 `architect runners` 面板角色） | **仅大型或有分歧时调**（`architect runners` 角色已在 `models.json` 与 `setup-pstack/SKILL.md:40` 正式退役） |
| **依赖链** | `how` + `why` + `arena` + 可选 `interrogate` + 10 余条 `principle-*` 叶子技能 | 仅条件依赖 `arena` + 平台映射（`codex-tools.md` / `agy-tools.md`） |
| **被删去的核心资产** | ① `design-red-flags.md`（8 条面向 LLM 代理失效模式的结构红旗）<br>② `rationale-template.md`（1 页调用方优先 rationale 模板）<br>③ `runner-prompt.md`（10 条代码优先骨架纪律） | 全部删除；仅将其中 3 条原则浓缩进 L16 一句话 |

其中被 `v0.9.140` 删掉的 `references/design-red-flags.md` 极具洞见——它明确把**未来维护者建模为“只看自己打开的文件、照抄最近示例、走最短能编译路径”的 LLM 代理**，据此列出 8 条红旗：Shallow module、Information leakage、Temporal decomposition、Pass-through method、**Split ownership**、**Two ways to do one task**、**Importable internals**、**Hand-synced list**。后四条正是传统架构书较少明言、却在 AI 编程仓库中最容易反复腐化的根源。

### 3. 调用链与 `arena` 跨平台依赖约束

- **谁调用 `architect`（`v0.9.176`）**：`poteto-mode` Non-negotiables（跨函数边界必调）、`playbooks/feature.md`（第 2 步必调）、`playbooks/bug-fix.md`（第 3 步跨函数边界或涉及接口/安全/并发/事务时调用，受 focused-fix exception 豁免）、`playbooks/refactoring.md`（第 3 步跨函数边界）、`playbooks/perf-issue.md`（第 3 步）、`figure-it-out`（不可逆单向门决策）、`no-comments`（第 3 步需重塑代码形态时）。
- **触发 `arena` 后的实际代价与平台退化**：
  - `arena` 执行 6 阶段（`Frame` → `Fan out` 多模型并行候选 → `Cross-judge` 跨家族/跨厂商只读裁判 → `Pick a base` → `Graft` 手工嫁接 → `Verify`），依赖 `models.json` / `pstack-models.md` 中的 `arena runners` 与 `arena cross-judge pool`（默认 4 个别名槽位 `opus`/`fable`/`sonnet`/`haiku` 及各平台对应 panel 配置）。
  - **在单厂商 / 受限多模型运行时退化明显**：`agy-tools.md:48,79` 明确说明 Antigravity 的 `invoke_subagent` 仅支持 `inherit`/`pro`/`flash`/`flash_lite` 档位而无法指定不同模型家族，因此 **Phase C 跨家族裁判必须跳过**，且无法建立模型多样性；`codex-tools.md:65,104` 同样规定当只有单一模型家族可用或 `spawn_agent` 不暴露 `model` 参数时，必须报告多样性降级并跳过跨家族裁判。

## Book Claims 核对表（Ch 25-1 / Ch 25-2 / Ch 48 vs `upstream@v0.9.176`）

| Book Claim（Ch 25 / Ch 48，基于 Cursor pstack `0.15.51`） | `upstream@v0.9.176` 实证状态 | 证据与差异说明 |
| --- | --- | --- |
| `/architect` 跨函数边界或转移职责归属时触发，画两套不同形状的骨架并按“调用方知情最少 / 状态单一所有权 / 任务单一做法”择优（Ch 25-1） | **一致** | `skills/architect/SKILL.md:16`、`poteto-mode/SKILL.md:25` 及 `playbooks/{feature,bug-fix,refactoring,perf-issue}.md`。 |
| 仅在大型或有争议设计时才通过 `/arena` 并行起多模型候选，日常设计单线程完成（Ch 25-1 / Ch 25-2） | **一致（已于 `v0.9.140` 切换）** | `skills/architect/SKILL.md:18`；`v0.9.140` 前是每次必调 `arena`。但 `figure-it-out/SKILL.md:35` 仍残留旧注释 `(it runs arena)`。 |
| 骨架包含调用方用法、核心类型、公共签名（`not implemented` 占位）及一页 rationale（Ch 25-1 / Ch 48） | **部分过时（细节已在 `v0.9.140` 移出 `SKILL.md`）** | `SKILL.md@v0.9.176` 仅提 `(types, signatures, module boundaries)`，不再写 `not implemented` 占位、调用方优先顺序或一页 rationale 模板；这些内容原存于 `e36d113^` 及其 `references/` 中（或仅存于 Cursor pstack 随附指南 `04-design.md`）。 |
| 实现阶段若无关调用点反复出现同类 workaround 或 `as any`/强转，视为架构错误的实证，应推翻重来（Ch 48 Key point 10） | **浓缩为半句** | `SKILL.md:16` 仅保留 *"Redesign instead of patching if workarounds repeat."*；具体的 6 条 Scrap 判据已在 `v0.9.140` 删除。 |
| 书未提及移植版独有的“每单元收尾对账已接受偏离并记录批准来源”规则 | **移植版独有 policy fork** | 见 `tools/forks.json:9-14`（`since: 0.9.34`, `upstream: "not-proposed"`）与 `skills/architect/SKILL.md:20`。 |

## 与 Matt 工程套件的 Collision 与分工矩阵

将 `pstack architect`（含其升级出口 `arena`）与 Matt `1.3.2` 的四个工程设计技能并排拆解，结论非常清晰——**不是“全部重复”，而是“与 3 个阶段互补、与 1 个核心重叠并撞词”**：

| 维度 | `pstack architect` (`v0.9.176`) | Matt `codebase-design` | Matt `improve-codebase-architecture` | Matt `domain-modeling` | Matt `to-spec` |
| --- | --- | --- | --- | --- | --- |
| **定位与阶段** | 编码前定代码骨架 + 编码期契约对账/推翻 | 深模块共享词汇 + 依赖分层 + 并行双设计 | **上游重构发现**：扫描架构摩擦 → HTML 报告 → 追问对齐 | **领域语义层**：打磨 `GLOSSARY.md` 与稀疏 ADR | **上游规格层**：把已讨论方案转成 Issue 规格 |
| **产出形态** | 类型、签名、模块划分草图（代码优先） | 深模块接口、seam/adapter 方案、测试面策略 | 临时目录 Tailwind/Mermaid HTML 报告（**刻意不出接口**） | 无实现细节的术语表 + 难逆决策 ADR | **严禁写文件路径和代码片段**的散文 Issue Spec |
| **自动/隐式触发** | 移植版移除 `disable-model-invocation`，可隐式触发 | **隐式触发开启**（无 `allow_implicit_invocation: false`） | 仅显式调用（`disable-model-invocation: true`） | 隐式触发开启 | 仅显式调用（`disable-model-invocation: true`） |
| **多方案探索机制** | 单线程画 2 套形状；大设计外包 `arena`（依赖**多厂商模型多样性**） | `DESIGN-IT-TWICE.md`（并行 3–4 个子代理，靠**差异化约束提示词**获得多样性，单厂商可用） | 选定候选后转交 `grilling` + `codebase-design` | 场景压力测试挑战术语边界 | 无（不采访，直接汇总已有共识） |
| **相对 `architect` 关系** | — | **高度重叠 + 词汇/触发直接 Collision** | **前置互补**（发现“改哪里” vs 决定“长什么样”） | **正交互补**（领域词与长期 ADR vs 代码契约） | **前置互补且形态相反**（无代码 Issue vs 代码骨架） |

### 两个容易被忽略的 Collision 隐患

1. **隐式触发直接撞车**：Matt `codebase-design` 允许隐式调用，触发词覆盖 *"design or improve a module's interface, find deepening opportunities, decide where a seam goes"*；若在 Curated Plugin 中再加入一个可隐式触发的 `ps-architect`（触发词 *"architect this / design this"*），日常任何“帮我设计这个模块”的请求都会与 `codebase-design` 竞争触发。
2. **核心术语正面冲突**：Matt `codebase-design/SKILL.md:12,22,109` 强约束团队统一使用 `module / interface / seam / adapter / depth / leverage / locality`，并**明令禁止使用 `boundary`**（认为它与 DDD bounded context 混淆）；而 `pstack architect` 的核心表述就是 `module boundaries`。两套技能并存会撕裂日常架构讨论的统一词汇表。

## Sandbox Experiment 摘要（Experiment 008）

完整 fixture、Prompt、4 臂 JSONL 指标与逐项评分见 [experiments/008-architect-comparison/README.md](../experiments/008-architect-comparison/README.md)。在 6 文件账单/订单导出重构 + 多币种（USD/EUR/JPY）+ 异步 Webhook 投递设计任务上：

| 实验臂 | Wall (s) | Input Tokens | Sessions (Sub) | 对比 ≥2 异构方案 | 拟定模块数 | 关键表现差异 |
| --- | ---: | ---: | :---: | :---: | ---: | --- |
| `1d-baseline-no-skill` | 185.02 | 67,314 (`1.00×`) | 1 (0) | ❌ | 12（偏浅） | 识别了全部旧债，但直奔第一方案、模块拆分碎 |
| `1a-pstack-architect` | **153.61** | **73,500 (`1.09×`)** | 1 (0) | **✅** | 10（偏浅） | 未误触 `arena`；唯一低成本比了 Option A/B，但模块仍碎且 `format: "auto" \| "v2"` 联合返回类型增加调用方负担 |
| `1b-matt-codebase-design` | 178.32 | 101,144 (`1.50×`) | 1 (0) | ❌ | **6（最深）** | 读了 `SKILL.md` + `DEEPENING.md`；模块最深、藏住内部模块、内外 seam 与双 adapter 清晰、TS 函数重载最干净 |
| `1c-matt-improve-arch` | 150.11 | 355,244 (`5.28×`) | 2 (1) | N/A | 5 项候选 | 独立探索子代理实跑复现 3 个现存 bug、映射 4 级依赖测试表；严格不出具体类型/接口，证明与设计阶段完全互补 |

**实验对判定的决定性启示**：
- Matt `codebase-design` 在**模块深度、seam 划分、adapter 真实性与公共契约清晰度**上已经全面压过瘦身后的 `pstack architect@v0.9.176`。
- `pstack architect` 的独有优势非常集中：**轻量单线程双方案对照**（弥补 `DESIGN-IT-TWICE.md` 因要起 3–4 个子代理而在日常单次设计里常被跳过的问题）、**pre-`v0.9.140` 面向 LLM 代理的结构红旗**，以及**编码期契约对账与遇重复 workaround 推翻重来**的纪律。这些都不需要也不值得另起一个与 `codebase-design` 抢触发的独立 skill。

## Verdict：**`Skip`**（吸收 4 条可迁移工程习惯）

不将 `architect` 收录进 `plugin/`，日常架构工作流保持 Matt 四件套分工清晰：
- **扫描重构机会 / 排优先级** → Matt `improve-codebase-architecture`
- **定模块深度 / Seam / Adapter / 并行双设计** → Matt `codebase-design`（按需用 `DEEPENING.md` 与 `DESIGN-IT-TWICE.md`）
- **定领域术语与长期 ADR** → Matt `domain-modeling`
- **落盘 Issue 规格** → Matt `to-spec`

同时将 `pstack architect`（含 pre-`v0.9.140` 参考文档与 `forks.json`）最精华的 **4 条轻量习惯**吸收进个人知识库与日常协作规范：

1. **轻量单线程“两套异构骨架”对照**：遇到跨模块/跨函数边界的中小改动，不必每次启动 3–4 个子代理的 `DESIGN-IT-TWICE` / `arena`；在当前线程先写出**两套结构不同（whole-shape）的调用方用法 + 类型/签名骨架**，用三条准绳择优——每块状态单一 owner、每件事单一入口、调用方知情最少。
2. **针对 Agent 失效模式的 4 条结构红旗**（补足 `codebase-design` 的深模块视角）：假设下一个改代码的是“只看打开的文件、抄最近例子、走最短能编译路径”的 agent，额外严防 **Split ownership**（双写状态）、**Two ways to do one task**（新旧并存入口）、**Importable internals**（外部可直接 import 内部实现）与 **Hand-synced list**（多处手同步白名单/枚举，改为单一派生源或编译期校验）。
3. **编码期“推倒重来”实证信号（Scrap Tells）**：当无关调用点反复出现同类 workaround，或类型系统被迫出现 `as any` / 强转 / 名义可选实则必传字段时，视为设计错误的实证——停止局部打补丁，退回重画模块形状。
4. **编码期契约对账纪律（来自 `forks.json`）**：实现单元收尾或交接前，将已确认接受的契约偏离同步回设计说明并注明批准来源；未接受的偏离与分歧保持显式可见，绝不为事后合理化代码而静默篡改原设计。
