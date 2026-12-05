# 2 · 原则层全量研读：24 个 `principle-*` 叶子 Skill 与设计哲学提炼

- **Upstream Snapshot**：`v0.9.176`
- **Issue**：#7
- **Reference Source**：Part IV 导览（[df0d7d](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/df0d7d)）、Ch [17](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/97d863)（Core 10）、Ch [18-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/e529e4) / [18-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/e529e4-2)（Architecture 6）、Ch [19-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/d3f914) / [19-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/d3f914-2)（Verification 5）、Ch [20](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/0ec4d6)（Delegation 2）、Ch [21](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/10f4b3)（Meta 1）（书中依据 Cursor pstack `0.15.51`）
- **实验**：Stage ② 按仓库路线为只读设计哲学提炼，不单独做沙盒实验；高价值原则将在 Stage ③④ 结合具体 skill（如 `arena`、`interrogate`、`ps-refactor`、verification 系列）验证。

## 一句话

pstack 的 24 个 `principle-*` 叶子 skill 全量加起来仅 **344 行**（单文件 9–21 行），是整套体系**最精华、最不依赖 harness 的工程判断词典**——每条原则把一类高频工程误判压缩成「**命名 + 触发条件 + 可证伪检验（falsification test）**」。**不建议把它们作为 24 个独立 skill 安装**（脱离 `poteto-mode` 在 Codex 会成为死文件、在 Antigravity 会污染 `<skills>` 目录），而是判为 **形态 `Skip`、思想按需 `Adapt`**：从中提炼出 **9 组 Matt skills 与现有全局规则未覆盖的真正增量启发式**，沉淀为个人工程知识库与后续自研/精选 skill 的判断条款。

## 设计意图与机制剖析

### 1. 为什么拆成 24 个不可直接调用的叶子 Skill？

在 pstack 的三层职责划分中（Ch 8 + Part IV）：
- **Playbook** 定「步骤顺序」（做什么、先后次序）；
- **Skill** 供「具体能力」（怎么跑评审、怎么建验证脚手架）；
- **Principle** 定「步骤内部的判断标准」（要不要加这层抽象、算不算证明通过、何时停下来质疑前提）。

为了不把 344 行规则每轮都塞进上下文，pstack 用了两层隔离：
1. **索引外置**：`poteto-mode/SKILL.md` 只列每条原则的一句话触发条件；只有命中触发条件时，agent 才去读对应 `principle-<title>/SKILL.md` 全文，并在最终回复中点名应用了哪条原则、改变了哪个具体决策（要求「只引用本会话实际读过的叶子文件」）。
2. **双平台隐藏**：
   - 每个 `principle-*/SKILL.md` frontmatter 都带 `user-invocable: false`（`tools/generate.mjs` 强制校验，阻止出现在 Claude Code `/` 菜单）；
   - 每个目录附带 `agents/openai.yaml`（`policy: allow_implicit_invocation: false`），让 Codex 把 24 个叶子从隐式 skill 列表排除，仅在被 `poteto-mode` 或具体 playbook 指名时通过 `shell` 按相对路径读取；
   - **Antigravity 差异**：`agy-tools.md` 未隐藏它们，若直接安装为 skill 会把 `<skills>` 目录瞬间拉长 24 项。

### 2. 引用热度揭示的真实骨架

扫描 `upstream/plugins/pstack/skills/@v0.9.176` 中除自身外的全部引用次数，24 条原则并不平均：

- **高频骨架（被 ≥3 个 playbook/skill 显式指名）**：
  - `sequence-verifiable-units`（9 处：贯穿 `bug-fix`、`feature`、`perf-issue`、`hillclimb`、`autonomous-run`、`multi-phase-plan`、`figure-it-out` 等）
  - `prove-it-works`（6 处：`arena`、`figure-it-out`、`hillclimb`、`refactoring`、`session-pickup`、`worktree-cleanup`）
  - `guard-the-context-window`（5 处：`hillclimb`、`runtime-forensics`、`trace-forensics`、`session-pickup`、`worktree-cleanup`）
  - `separate-before-serializing-shared-state`（5 处：`arena`、`figure-it-out`、`feature`、`hillclimb`、`visual-parity`）
  - `encode-lessons-in-structure`（4 处：`figure-it-out`、`show-me-your-work`、`authoring-a-skill`、`worktree-cleanup`）
  - `laziness-protocol`（3 处）、`redesign-from-first-principles`（3 处）
- **仅靠索引/人类点名触发（0 处外部硬引用）**：`attack-the-premise`、`experience-first`、`explain-the-number`、`make-operations-idempotent`、`outcome-oriented-execution`、`test-behavior-not-implementation`。这恰恰说明它们属于**人类在评审或纠偏时用短语点名的判断杠杆**（如 `apply attack the premise`）。

### 3. 全量 24 条原则全景与增量/重叠矩阵

按官方 5 组归类，逐条标注**核心命题与可证伪检验**、与 **Matt Pocock skills / 个人全局规则**的关系、以及 **分层结论**：

> **判定说明**：
> - **增量（`Adapt` 进知识库/精选 skill）**：Matt skills 与全局规则未系统覆盖的高价值判断标准；
> - **互补微调（`Adapt` 关键条款）**：大方向已覆盖，但 pstack 给出了更锋利的检验句式或 `pstack-claude` 独有加强；
> - **已覆盖（`Skip`）**：现有规则或 Matt skill 已完整覆盖；
> - **有张力/限场景（`Caution`）**：与我们的全局规则存在前提冲突，不可当默认规则。

#### A. Core（10 条 · Ch 17）——决定「做多少、何时推翻重来」

| 原则（行） | 核心命题与关键检验 | 与 Matt skills / 全局规则对照 | 结论 |
| --- | --- | --- | --- |
| `laziness-protocol` (10L) | 偏向删除与最小 diff；把重复决策收敛到单一事实来源后用简单 flag 传递 | 与全局 Rule #2（Simplicity First）/#3（Surgical Changes）及 Matt `codebase-design` 的 Deletion Test 高度重合 | **已覆盖（Skip）** |
| `subtract-before-you-add` (18L) | 先删死代码/冗余校验/空壳引用，再在更简单的底座上构建；**Cut before you polish** | 强化全局 Rule #2，把「先减后加」变成明确的改动顺序约束（`refactoring.md` 核心步骤） | **增量（Adapt）** |
| `minimize-reader-load` (15L) | 从「调用层数 × 隐藏/可变状态」双轴审视；折叠单调用方 wrapper、收缩可变作用域；**30 秒检验**：新读者能否在 30 秒内答出 "where does X come from?" 与 "what can change X?" | 与 Matt `codebase-design`（Depth / Locality）呼应，但双轴定义 + 30 秒检验极其好用 | **互补微调（Adapt 检验句）** |
| `foundational-thinking` (13L) | 写逻辑前先定核心数据结构与访问模式（**DRY the structure, not every line**）；共享状态前先问并发写会怎样；先搭脚手架（CI/测试/共享类型）再做功能 | Matt `domain-modeling` 偏术语/ADR，缺少数据结构优先与脚手架先行的操作化准则 | **增量（Adapt）** |
| `redesign-from-first-principles` (16L) | 接新需求时不往旧设计上打补丁，先问「如果从零设计且它第一天就是前提会怎么建」，想清全景后再增量交付 | 填补 Matt `improve-codebase-architecture` 与日常需求变更之间的判断空白 | **增量（Adapt）** |
| `attack-the-premise` (15L) | **同一前提下连续 2 次修复都在同一门禁失败时，停止写第 3 个修复**；把前提写成一句话，先做一条「前提为假时结果会不同」的直接观测 | Matt `diagnosing-bugs` 有多假设排序，但缺少「连败 2 次强制停手质疑前提」的反空转熔断器 | **高价值增量（Adapt）** |
| `outcome-oriented-execution` (21L) | 仅在**明确划定阶段边界的计划性重写/迁移**中，允许可控的中间态断裂，以终态干净为先，避免写出长期遗留的过渡兼容层 | 与「每步保持绿灯」存在张力；自身 Guardrails 也明确限定不得用于日常小改动 | **限场景（Caution / Skip 作默认）** |
| `experience-first` (19L) | 体验优先于实现便利；把「用户」扩展到终端用户、API 调用方与下一位维护者；少而精胜过多而糙 | 与 `working-rules.md` UI copy 规则及 Matt `prototype` 部分重叠；"调用方/维护者也是用户"视角有启发 | **互补微调（参考）** |
| `exhaust-the-design-space` (9L) | 面对无先例的交互/架构决策，先做 2–3 个竞争原型并排比较 | Matt `prototype`（UI 分支单路由多变体切换、Logic 分支交互 HTML）已给出更可执行的完整流程 | **已覆盖（Skip）** |
| `build-the-lever` (15L) | 门槛是「是否非平凡」而非「是否重复」；先手工做第 1 个样本再写工具重跑验证；**移植版独有加强**：任何对比工具必须为每项声称对比的输出**植入一个已知坏样本（known-bad control）**证实它能抓出差异，缺输入时必须拒绝/报 inconclusive | Matt skills 无对应原则；对自动化迁移、验收脚本与 benchmark 价值极高 | **高价值增量（Adapt）** |

#### B. Architecture（6 条 · Ch 18-1 / 18-2）——决定「状态、边界、并发与兼容性放哪里」

| 原则（行） | 核心命题与关键检验 | 与 Matt skills / 全局规则对照 | 结论 |
| --- | --- | --- | --- |
| `model-the-domain` (15L) | 用数据结构（状态机、查找表、注册表、判别联合、reducer）编码领域而非散落 `if/else`；反例信号：加特性要给 `if/else` 再加一分支，或加第二个必须与第一个同步的 boolean；同时约束「简单局部代码别硬抽象」 | 与 Matt `domain-modeling` 名称相近但维度互补：Matt 管词汇/概念（`GLOSSARY.md` + ADR），pstack 管代码级数据结构编码 | **高价值增量（Adapt）** |
| `boundary-discipline` (11L) | 在系统边界（CLI/配置/网络/外部 API）集中做校验、类型收窄与错误处理；内部信任类型、零重复判空；核心逻辑纯函数 + 薄壳；**双问**：数据正在跨边界吗？能抽成纯函数吗？ | Matt `codebase-design` 提到了依赖注入与返回结果，但未把「边界解析 + 内部零冗余校验 + 纯核薄壳」凝练为明确审查标准 | **高价值增量（Adapt）** |
| `type-system-discipline` (15L) | 让编译器拒绝非法状态：语义原语加 brand（防同类型参数传错）、外部数据先 parse 成领域类型、从权威 schema 派生类型而非手写平行定义 | 与 `boundary-discipline` 组成静态类型工程双璧；Matt skills 未系统化覆盖 | **高价值增量（Adapt）** |
| `make-operations-idempotent` (15L) | 从「当前真实状态」而非「上次打算做什么」推演 diff 收敛；所有遗留物（锁/临时文件/任务认领）必须能被下次运行客观判定是否 stale；写临时路径再原子 rename；**双问**：跑两次会怎样？在任意一行崩溃会怎样？ | Matt skills 完全未覆盖；对部署脚本、CLI、状态机、定时任务和 factory 极其重要 | **高价值增量（Adapt）** |
| `migrate-callers-then-delete-legacy-apis` (14L) | 无外部向后兼容约束时，引入新内部 API 必须在**同一波改动内**迁移全部调用方并删掉旧 API，同时删除只保护旧实现细节的测试 | 配合 `subtract-before-you-add` 防止 agent 留下一堆 `_v2` / legacy 包装壳 | **增量（Adapt）** |
| `separate-before-serializing-shared-state` (11L) | 多并发执行体可能写同一文件/分支/键时，**先消除共享**（每人独立文件/目录/分支，读时合并）；「两个 worker 往同一个 `state.json` 写各自字段仍是共享写」；真有共享不变量才用结构化串行（锁文件/单写者/CAS）；**金句**：*"Instructions are not concurrency control, and 'we need a lock' is a smell to check first."* | Matt skills 完全未覆盖；对多 worktree / 子代理 / Sandcastle 并发工程价值极高 | **高价值增量（Adapt）** |

#### C. Verification（5 条 · Ch 19-1 / 19-2）——决定「什么才算证明」

| 原则（行） | 核心命题与关键检验 | 与 Matt skills / 全局规则对照 | 结论 |
| --- | --- | --- | --- |
| `prove-it-works` (17L) | 直接验证真实产物而非代理信号（`mtime`、"it compiles"、自述）；**移植版独有加强**：读真实状态与退出码而非 `\| tail -1`；**既验结果也验过程**（指出依据的持久记录）；**"Red is a colour, not a measurement."**（失败必须因预期分歧而红，引断言 diff 而非断言语句） | 比全局 Rule #4（Goal-Driven）深刻得多，尤其是「验过程」与「Red is a colour」两条 | **高价值增量（Adapt）** |
| `fix-root-causes` (14L) | 修在系统首次出错之处而非症状浮现处；**合法性检验**：仅当触发症状的状态本身合法时，加 guard 才算修复，否则是在掩盖 bug；修整类模式而非单点；深挖才找到的根因应提议补一条廉价常驻信号 | 与 Matt `diagnosing-bugs` 高度重叠，但「guard 合法性检验 + 修模式 + 补常驻信号」是极佳补充 | **互补微调（Adapt 检验句）** |
| `sequence-verifiable-units` (13L) | 批量改动拆成「已知绿 → 单步改 → 校验 → 下一步」的括号单元（就算用脚本改也要逐单元验）；按**自证顺序**交付提交（先红测再修复、先减法再重构、先基线再实验） | 与全局 Rule #4、Matt `tdd` 垂直切片重叠；「提交自证顺序」条款值得保留 | **互补微调（参考）** |
| `test-behavior-not-implementation` (16L) | 用**两次假想改动**审测试：① 破坏外部可观测行为时测试必须红；② 只改内部实现保持外部结果时测试必须绿。**移植版独有加强**：当常量是对用户的契约承诺（如文档化默认值）时，锁常量属于行为测试，只需写明该承诺 | 与 Matt `tdd` 高度一致；两次假想改动 + 契约常量界定非常精准 | **互补微调（Adapt 检验句）** |
| `explain-the-number` (14L) | 测量前先写「什么结果会改变决策」与噪声下限（spread 大于效应即停）；测量后必问 **"why not double?"**（用 profile/计数器找真实瓶颈，读源码猜的不算）；逐一举证排除替代解释（报错、缓存、跳步、未调优对照组、噪声）；报数必附 run count、spread 与 limiter | Matt skills 完全空白；对性能调优、基准测试、agent eval 对比（包括本仓库自己的实验）都是硬标准 | **高价值增量（Adapt）** |

#### D. Delegation（2 条 · Ch 20）——决定「并发委派如何不失控」

| 原则（行） | 核心命题与关键检验 | 与 Matt skills / 全局规则对照 | 结论 |
| --- | --- | --- | --- |
| `guard-the-context-window` (12L) | 把大日志/长文件读取派给子代理，主线程只留摘要；限制每阶段文件数与轮次预算 | 原则方向合理，但在 Codex/Antigravity 上子代理有明显 token/配额倍率开销（实验 002/003 已证实），且现有 harness 已有 `/compact` 与只读 `research` 子代理 | **Skip（保持意识，不作硬规则）** |
| `never-block-on-the-human` (15L) | 可逆改动直接做完再展示，不问 "should I do X?"；仅不可逆操作（force-push、删生产数据、对外发消息）需确认 | **与全局 Rule #1（Think Before Coding：不确定就问、有多解释就摊开不静默选）存在直接张力**。前者假设高吞吐异步 PR 审阅流，后者在需求/设计含糊时宁可先对齐也不返工 | **有张力（Caution / 限清晰可逆执行）** |

#### E. Meta（1 条 · Ch 21）——决定「系统如何自我进化」

| 原则（行） | 核心命题与关键检验 | 与 Matt skills / 全局规则对照 | 结论 |
| --- | --- | --- | --- |
| `encode-lessons-in-structure` (11L) | 同一指令写到第 2 遍时，改写成 lint、元数据标记、运行时检查或脚本，而非继续堆提示词；若靠机制修得了就**只用机制**（指令只是症状），只有需要判断力时才把提示词前移并附反例 | 与 Matt `retro` 的 "Automated checks" / "Default to building the check over writing the rule" 哲学完全一致 | **已覆盖（Skip，与 `retro` 印证）** |

## Book Claims 核对表（Part IV Ch 17–21 vs `pstack-claude v0.9.176`）

| # | Book Claim（Cursor pstack `0.15.51`） | `pstack-claude v0.9.176` 实测现状 | 结论 |
| --- | --- | --- | --- |
| 1 | 共 24 条原则，分为 Core (10)、Architecture (6)、Verification (5)、Delegation (2)、Meta (1)（Part IV 导览） | 完全一致：24 个 `principle-*/SKILL.md`，在 `poteto-mode/SKILL.md` 中的分组、数量与名称完全一致 | **一致** |
| 2 | 原则不由用户直接调用，而是靠 `poteto-mode` 索引按需加载，或由用户在请求中点名（如 `apply prove it works.`）（Part IV 导览、Ch 17） | `SKILL.md` 均由 `generate.mjs` 强制写入 `user-invocable: false`，同时移植版为全部 24 个目录新增 `agents/openai.yaml`（`allow_implicit_invocation: false`）以适配 Codex；Antigravity 上仍会出现在 skill 列表中 | **一致（多 harness 适配有差异）** |
| 3 | 部分原则正文极短（如 `Exhaust the Design Space`、`Laziness Protocol`、`Encode Lessons in Structure`），核心规则由 `description` + 索引承载（Ch 17、20、21） | 核对 24 份源文件确认如此（最短 9 行、最长 21 行，总计 344 行），移植版未删减任何原则 | **一致** |
| 4 | `Build the Lever` 要求非平凡任务造工具并先手工验证首样本（Ch 17） | `pstack-claude` 在 `tools/forks.json`（`since: 0.9.91`）做了**独有政策加强**：新增对比工具必须**植入 known-bad control** 验证检出能力，缺输入时必须拒绝/报 inconclusive | **移植版增强** |
| 5 | `Prove It Works` 核心是验证真实产物而非代理信号（Ch 19-1） | `pstack-claude` 在 `tools/forks.json`（`since: 0.1.0`）做了**独有政策加强**：新增读取真实退出码（禁 `\| tail -1`）、**验证过程与持久记录**、以及 **"Red is a colour, not a measurement."**（必须验证失败 diff 与预期分歧一致） | **移植版增强** |
| 6 | `Test Behavior, Not Implementation` 用两次假想改动判定测试价值，避免锁死内部细节（Ch 19-2） | `pstack-claude` 在 `tools/forks.json`（`since: 0.9.82`）做了**独有政策加强**：明确当常量属于面向用户的契约承诺（如文档化默认值）时，锁常量属于行为测试，应注明承诺 | **移植版增强** |

## Collision 与落地策略：为什么不装成 24 个 Skill？

1. **打包形态上 `Skip`**：
   - 脱离 `poteto-mode` 后，这 24 个叶子 skill 失去了统一的按需路由入口；在 Codex 上因 `allow_implicit_invocation: false` 几乎永远不会被触发，在 Antigravity 上反而白占 24 个 `<skills>` 槽位。
   - **也不要把 24 条全塞进全局 `AGENTS.md` / `CLAUDE.md`**——这违背 Matt `retro` 和 `principle-encode-lessons-in-structure` 共同强调的「保持全局指令文件精瘦、减少无意义每轮 token 税」。
2. **知识与能力层按 3 条路径 `Adapt`**：
   - **路径 1 · 个人工程知识库（立即落地）**：把上述 **9 组高价值增量原则 + 关键可证伪检验句** 提炼成一页结构化参考卡片，日常评审、设计、排障与实验时直接用短语点名（例如 `Attack the Premise`、`Explain the Number`、`Separate Before Serializing`、`Red is a colour, not a measurement`）。
   - **路径 2 · 融入后续 Stage ③④ 精选 skill（按需嵌入）**：例如未来若在 `Curated Plugin` 中提炼 `ps-refactor`、verification 或 benchmark 相关 skill，直接把 `Subtract Before You Add`、`Build the Lever`（known-bad control）、`Explain the Number`、`Prove It Works` 里的关键条款内嵌进对应 skill 正文，避免额外跨文件跳转。
   - **路径 3 · 划清与全局规则的边界**：明确 `Never Block on the Human` **不覆盖**全局 Rule #1（需求/设计模糊时仍先澄清再编码，仅在需求已明确且操作可逆时自主推进）；`Outcome-Oriented Execution` 仅限显式声明阶段边界的迁移计划。

## Verdict

- **作为 24 个独立 skill 引入**：**`Skip`**。
- **作为工程判断词典与可证伪检验标准**：**`Adapt`（精选 9 组增量原则 + 3 处 `pstack-claude` 独有验证加强，沉淀进个人工程知识库，并在 Stage ③④ 结合具体 skill 落地）**。
