# 5 · 写作规范与 TypeScript 类型纪律：`technical-writing`、`unslop` 与 `typescript-best-practices`

- **Upstream Snapshot**：`v0.9.176`（commit `73c7013`，涉及 `upstream/plugins/pstack/skills/technical-writing/SKILL.md`、`upstream/plugins/pstack/skills/unslop/SKILL.md`、`upstream/plugins/pstack/skills/typescript-best-practices/{SKILL.md,references/patterns.md}`、`upstream/plugins/pstack/skills/principle-{type-system,boundary}-discipline/SKILL.md`，以及 `upstream/NOTICE.md`、`upstream/tools/forks.json`、`upstream/plugins/pstack/skills/poteto-mode/references/{codex-tools,agy-tools}.md`）
- **Matt 对照基线**：`mattpocock-skills` `1.3.2`（`writing-for-agents`、`pr`、`domain-modeling`、`codebase-design`）与本仓库既有 `ps-deslop`、`ps-refactor`
- **Issue**：#24
- **Reference Source**：
  - Ch [37](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c22a83)（"`/unslop`, `/bro`, and `/technical-writing`" — 文本质量三技能的分工、28 条固定编号去腔规则与四层技术写作标准）
  - Ch [34](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/00dce1)（"`/typescript-best-practices`" — 用编译器替代作者注意力的 16 条 TypeScript 类型与边界规则）
- **实验**：[016-writing-and-typescript](../experiments/016-writing-and-typescript/README.md)（Codex CLI `0.172.0` 隔离沙箱两组 8 臂实测）
- **单项 Verdict 总览**：
  - `unslop` → **`Adapt`**（`plugin/skills/ps-unslop/SKILL.md`）
  - `technical-writing` → **`Adapt`**（`plugin/skills/ps-technical-writing/SKILL.md`）
  - `typescript-best-practices` → **`Adapt`**（`plugin/skills/ps-typescript-best-practices/SKILL.md` + `references/patterns.md`）

## 一句话

这组 3 项全是**零子代理、无模型表、填补 Matt 真实空白**的标准型技能，实验 016 的核心发现不是"要不要用"，而是**"如何通过 `Adapt` 砍掉移植层摩擦与触发 Collision"**。在写作组，当提示词显式要求去 fluff 时基线也能消掉 56 处表面 AI 词汇，但只有 `technical-writing`（+57% token）触发了 Diátaxis 单模式拆分（把混杂 RFC 拆成 Explanation / How-to / Reference 三篇互链文档并补齐边界规格与验证步骤），而 `unslop`（39 行零依赖）则提供了“只去 AI 腔、不拆文档”的轻量档位（词数再压 14%）；在 TypeScript 组，原版 `typescript-best-practices` 把 18 项类型安全与边界规则得分从基线的 `14/18` 拉升到 `17/18`（补齐品牌化 ID、零 `as` 强转、构造式 `durationMs`/`NonEmpty<T>` 与单次边界校验），却因为跨 4 个目录多跳读取 `codex-tools.md` 与两枚隐藏 `principle-*` 叶子付出了 **`2.03×` input tokens（441.6k）**；将其改写为自包含 `ps-typescript-best-practices` 后，**同样拿下 `17/18` 满分水平，输入 token 直降 40%（`265.0k`，仅 `1.22×` 基线），耗时反而略快于无 skill 基线（164s vs 166s）**。

---

## 一、三项源码剖析与依赖拓扑（`v0.9.176`）

### 1. `unslop`（39 行，零外部依赖）

- **来源与版权**：源自 Cursor pstack（`cursor/plugins/pstack @ e46364b`，MIT `(c) 2026 Lauren Tan`；移植修改 `(c) 2026 Michael Denyer`，MIT）。不在 `upstream/tools/forks.json` 的 policy fork 列表中。
- **结构拆解**：两句操作指令（扫描匹配规则 → 重写并保留原意与语气）+ **28 条带固定编号的 AI 写作破绽清单**（编号 `3, 5, 7–20, 22–33`，其中 `1, 2, 4, 6, 21` 因删除历史规则留空，以保持兄弟技能引用 ID 稳定）。覆盖三类高频 AI 痕迹：
  - **词法与内容空洞**：AI 热词（`delve`/`crucial`/`pivotal`/`landscape`/`underscore` 等，#7）、花哨系动词（`serves as`/`boasts`，#8）、抽象隐喻名词（`substrate`/`north star`/`flywheel`/`scaffolding`，#26）、同义词轮换（#11）、模糊归因（#5）、废话套语（#23）、叠加缓冲（#24）、说感受不说机制（#27）、过度修辞与过度压缩（#32/#33）；
  - **句式套路**：尾部无事实 `-ing` 分词（#3）、`"not just X, but Y"` 否定排比（#9）、强凑三联（#10）、伪区间 `"from X to Y"`（#12）、一句多义（#28）、被动语态（#29）；
  - **排版与对话腔**：破折号替代句逗号（#13）、句中冒号连接（#14）、滥用粗体与复述式粗体标签（#15/#16）、Title Case 标题（#17）、装饰 emoji（#18）、弯引号（#19）、聊天机器人开场白/结语/空泛总结（#20/#22/#25）。
- **依赖与风险**：**零依赖**，无平台映射、无子代理。唯一风险是 `v0.9.176` 移除 `disable-model-invocation: true` 后，其一句话描述 `"Cut AI tells from any writing."` 过于宽泛，在多技能共存下容易在改写 `AGENTS.md` 或代码注释时被顺带加载。

### 2. `technical-writing`（69 行，仅软引用 `unslop`）

- **来源与版权**：源自 Cursor pstack `v0.14.2` 新增（`cursor/plugins/pstack @ 4612556`，MIT `(c) 2026 Lauren Tan`；移植版 `(c) 2026 Michael Denyer`，MIT）。不在 `tools/forks.json` 中。
- **四层纵深架构**（从整篇文档收敛到单句歧义，核心目标 *"Write so a tired engineer understands on the first read"*）：
  1. **Diátaxis（文档模式层）**：一文一模式，严禁混写 Tutorial / How-to / Reference / Explanation，混杂则拆分互链（PR 描述与 commit message 豁免此层）；
  2. **Google developer style（读者交互层）**：用 `"you"` 与现在时、直接祈使句、**条件/警告置于指令之前**、禁止 `"simply"`/`"easy"`/`"quickly"`/`"please"`/`"etc."`、句子大小写且**标题承载结论**；
  3. **STE（单句负载层）**：一句一指令（约 20 词上限）/ 一句一想法（约 25 词上限）、保留冠词、一词一义、少用 `-ing`；
  4. **Global English（消歧层）**：`only`/`not` 紧贴修饰词、打散长名词串、`it`/`this`/`which` 禁止指代整句、一物一名贯穿全文、弃用破折号/分号/斜杠/`(s)`/拉丁缩写与隐喻。
- **尾部的 3 处移植/仓库耦合点**（lines 66–69）：
  - 显式调用兄弟技能 `**unslop**`（单独安装时需改指向 `ps-unslop` 并附自包含兜底）；
  - 提及 pstack 专属词汇 `"swarm logs"`，并把 `"PR descriptions"` 纳入触发描述（与 Matt `pr` 技能重叠）；
  - 强制 `"Indent code snippets with tabs."`（Cursor/pstack 仓库偏好，与大多数 2 空格缩进的 TS/JSON/YAML 仓库冲突）。

### 3. `typescript-best-practices`（38 行主文件 + 328 行 `references/patterns.md`，多跳原则耦合）

- **来源与版权**：源自 Cursor pstack（`cursor/plugins/pstack @ e46364b`，MIT `(c) 2026 Lauren Tan`；移植修改 `(c) 2026 Michael Denyer`，MIT）。
- **16 条核心规则**（`patterns.md` 覆盖前 14 条代码示例，后 2 条 `Real tests` 与 `Structured telemetry` 无代码样例）：
  - **领域建模 4 条**：Discriminated unions（消灭布尔+可选袋）、Branded types（`readonly __brand: "X"` 且**必须经验证型守卫而非 `as` 生成**）、Constructive modeling（`[T, ...T[]]`、`[T, T][]`、`{ start, durationMs }`）、Simplest total type（全操作保持 `T[]`，只在被迫写 `!`/`as`/兜底 throw 时才收紧）；
  - **边界与收窄 8 条**：`unknown` over `any`、Schemas before hand-rolled guards（复用仓库既有 schema 库并 `z.infer` / `Infer` 派生类型，不另引新包）、No `as` casts、5 级 Narrowing hierarchy、Verifying type guards（禁止撒谎守卫）、`const _exhaustive: never` 穷尽检查、`satisfies` over `as`、Boundary-once validation（边界解析一次，内部信任类型不重验）；
  - **接口与工程 4 条**：Schema-derived types（`Pick`/`Omit`/`ReturnType` 等）、Object args（非热路径防位置参数写反）、Real tests（能本地跑的真测不 mock）、Structured telemetry（结构化日志替代 `console.log`）。
- **移植版多平台摩擦点（`v0.9.176`）**：
  1. **PR #544 引入的 4 份平台映射前导 + 隐藏叶子跳转**：因 Codex 忽略 `user-invocable: false`，移植版用 `agents/openai.yaml` 把 24 枚 `principle-*` 叶子从 Codex 目录中隐藏，不得不在 `typescript-best-practices/SKILL.md` 顶部塞入 4 行 `codex-tools.md` / `copilot-tools.md` / `muse-tools.md` / `agy-tools.md` 跳转提示，再去读 15 行的 `principle-type-system-discipline` 和 11 行的 `principle-boundary-discipline`——实验 016 `B2` 实测为了这两段 26 行原则多读了一整个 138 行的 `codex-tools.md`，把输入 token 推高到基线的 **`2.03×`**！
  2. **`paths: ["**/*.ts", "**/*.tsx"]` 元数据割裂**：`omp-tools.md` 与 `muse-tools.md` 均明言 `paths` 仅对 Claude Code 生效，Codex / Antigravity / OMP / Muse 均忽略该字段；而在移除 `disable-model-invocation: true` 的环境下，宽泛的 `"reading or editing any .ts or .tsx file"` 描述容易在琐碎 `.ts` 改动上过度触发。

---

## 二、Book Claims 核对

| # | Book Claim（基于 Cursor pstack `0.15.51`） | 核对结果 | 证据（`upstream@v0.9.176` / 实验 016） |
| :---: | --- | --- | --- |
| 1 | 📖 Book Claim (ch. [37](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c22a83)) `/unslop` 与 `/technical-writing` 均设置 `disable-model-invocation: true`，模型不会按 description 自动触发 | ⚠️ **differs in port** | `upstream/plugins/pstack/skills/{unslop,technical-writing}/SKILL.md@v0.9.176` frontmatter **均已移除** `disable-model-invocation: true`；实验 016 `A4` 实测修改 `AGENTS.md` 时模型自主加载了二者。 |
| 2 | 📖 Book Claim (ch. [37](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c22a83)) `/unslop` 包含 28 条固定编号规则（缺号 1、2、4、6、21），`/technical-writing` 把去 AI 腔职责委托给 `/unslop` 并按四层标准写作 | ✅ **confirmed** | 与 `unslop/SKILL.md`（编号 3–33 恰缺 1/2/4/6/21 共 28 条）及 `technical-writing/SKILL.md:66` 完全吻合；实验 `A3` 实测加载 `technical-writing` 时自动联动读取了 `unslop` 并产出 Diátaxis 三篇互链文档。 |
| 3 | 📖 Book Claim (ch. [34](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/00dce1)) `/typescript-best-practices` 同时设 `paths: ["**/*.ts", "**/*.tsx"]` 与 `disable-model-invocation: true`，不会自动加载 | ⚠️ **differs in port** | `typescript-best-practices/SKILL.md@v0.9.176` 保留了 `paths`，但**已移除** `disable-model-invocation: true`，且新增了 4 份平台映射前导（PR #544）。 |
| 4 | 📖 Book Claim (ch. [34](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/00dce1)) `/typescript-best-practices` 含 16 条规则，`references/patterns.md` 覆盖除 `Real tests` 与 `Structured telemetry` 外的 14 条 | ✅ **confirmed** | 与 `typescript-best-practices/{SKILL.md,references/patterns.md}@v0.9.176` 逐条一致。 |

---

## 三、Collision 分析（vs Matt skills、既有 `ps-*` 与 `tsconfig`）

| 评估对象 | 潜在重叠对象 | Collision 与边界划分 | 多 Harness 摩擦 |
| --- | --- | --- | --- |
| **`unslop`** | Matt `writing-for-agents`（agent 文档）<br>`ps-deslop`（代码 diff slop） | **低功能重叠，但原版触发面过宽**：`ps-deslop` 管源代码（冗余注释、`as any`、异常防御检查），`unslop` 管人类散文（AI 热词、破折号、否定排比、聊天腔），`writing-for-agents` 管 `AGENTS.md`/`CLAUDE.md`/`SKILL.md` 的上下文负载与指针机制。改写为 `ps-unslop` 并显式排除代码 diff 与 agent 指令文件后，实验 `A5` 证实零误触发。 | **零摩擦**（零外部依赖、零子代理） |
| **`technical-writing`** | Matt `writing-for-agents`（agent 文档）<br>Matt `pr`（PR 模板：Summary / Evidence / Merge Danger）<br>Matt `domain-modeling`（`GLOSSARY.md` / ADR） | **中度触发面 Collision，需明确让位**：原版 description 覆盖 `"docs ... PR descriptions"`，在 `A4` 中修改 `AGENTS.md` 时被顺带加载，且与 Matt `pr` 在 PR 正文上直接撞车。`ps-technical-writing` 专攻人类阅读的 README / RFC / 教程 / How-to / 参考文档 / commit message，并在 description 中明确将 `AGENTS.md`/`CLAUDE.md`/`SKILL.md` 让给 `writing-for-agents`、将 PR 模板让给 `pr`。 | **极低摩擦**（去掉 `"swarm logs"`、去掉强制 tab 缩进、将 `unslop` 依赖改为可选联动 + 内联兜底） |
| **`typescript-best-practices`** | `tsconfig` `strict: true`<br>`ps-deslop`（提交前清理）<br>`ps-refactor`（行为守恒重构）<br>Matt `codebase-design`（深模块与 seam） | **高度互补、分工清晰**：`tsconfig` `strict: true` 只抓隐式 `any` 与空值，放行布尔状态袋、同名字符串 ID 互换、`as` 强转、撒谎守卫与内部重复校验（实验 016 初始夹具即在 `strict: true` 下 0 报错通过）；`ps-deslop` 做事后分支卫生清理；`ps-refactor` 管“表征测试先绿”的重构流程；`codebase-design` 管语言无关模块深度。`ps-typescript-best-practices` 填补 **TypeScript 编写/加固阶段的惯用类型建模标准**。 | **原版高摩擦 → 改写后零摩擦**：剥离 4 份平台映射、`paths:` 与两枚外部 principle 叶子，内联 4 行原则摘要后，token 开销直降 40%。 |

---

## 四、Sandbox Experiment 摘要（Experiment 016）

完整夹具、Prompt 与 8 臂明细见 [experiments/016-writing-and-typescript/README.md](../experiments/016-writing-and-typescript/README.md)。核心定量对照如下：

| 组别与臂 | Wall (s) | Input Tokens（相对基线） | 读取文件数 | 决定性实证观察 |
| --- | ---: | ---: | :---: | --- |
| `A1` Baseline Doc | 64.37 | 116,729 (`1.00×`) | 0 | 56→0 表面 slop、10/10 符号核实，但仍把 3 种模式混在单篇 511 词文件，主题词标题 |
| `A2` `pstack:unslop` | 82.77 | 173,173 (`1.48×`) | 1 | 56→0 slop、10/10 符号核实，**单文件压紧至 439 词（-14%）**，保持不拆文档 |
| `A3` `pstack:technical-writing` (+ `unslop`) | 117.36 | **183,645 (`1.57×`)** | 2 | **唯一按 Diátaxis 拆成 3 篇互链文档**（RFC 166 词 + How-to + 完整 TS 签名 Reference），结论式标题 + 条件前置 + Staging 3 步验证 |
| `A4` 共存（原版 3 技能改 `AGENTS.md`） | 63.01 | 154,873 | 3 | 宽泛触发导致**3 个技能全部被读入**；`writing-for-agents` 主导输出 14 行 / 97 词 `AGENTS.md` |
| `A5` 共存（`Adapt` 改 `AGENTS.md`） | **46.09** | 151,331 | 2 | **未误读 `ps-unslop`**，耗时降 27%，产出更精简 15 行 / 88 词 `AGENTS.md` 并精准指向 `ps-technical-writing` |
| `B1` Baseline TS | 166.01 | 217,920 (`1.00×`) | 0 | `tsc`/30 测试全绿，但仅 **14/18**：`jobId`/`tenantId` 仍为裸 `string`、用 `as RetryWindow` 强转、内部 `scheduleJob` 重复 schema parse |
| `B2` `pstack:typescript-best-practices` | 232.43 | **441,572 (`2.03×`)** | 5 | `tsc`/30 测试全绿，达 **17/18**（品牌化 ID、零 `as`、构造式 `durationMs` + `NonEmpty<string>`、单次边界解析），但多跳读 `codex-tools.md` 导致 token 翻倍 |
| `B3` 候选 `ps-typescript-best-practices` | **164.14** | **265,017 (`1.22×`)** | **2** | `tsc`/测试全绿，**同样达成 17/18**（且 `scheduleJob`/`executeJob` 全转对象参数），比原版 **省 40% input tokens、快 29%（甚至快于基线）** |

---

## 五、单项 Verdict 与 Curated Plugin 落地

### 1. `unslop` → Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-unslop/SKILL.md`）

- **理由**：39 行零依赖、0 子代理，填补 Matt 体系人类散文去 AI 腔的空白；在只需收紧单篇说明/笔记/回复而不需要 Diátaxis 拆分的场景下具有不可替代的轻量价值（`A2` 实证单文件压紧 14% 词数）。
- **改写要点**：更名 `ps-unslop`（ADR-0002）；按“词法与内容 / 句式套路 / 排版与对话腔”重组全部 28 条模式，去掉 pstack 内部固定编号说明；在 description 中显式收窄为“人类阅读散文”，并把源代码 diff 清理明确让给 `ps-deslop`、把 agent 指令文件明确让给 `writing-for-agents`（`A5` 验证零误读）。

### 2. `technical-writing` → Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-technical-writing/SKILL.md`）

- **理由**：实验 `A3` 在仅 `+57%` token（0 子代理）的成本下带来最显著的文档结构质变——唯一落实 Diátaxis 单模式拆分、结论式标题、条件前置祈使句、真实代码边界规格与验证闭环，彻底填补 Matt 在人类工程文档方向的空白。
- **改写要点**：更名 `ps-technical-writing`；在 description 中显式将 `AGENTS.md`/`CLAUDE.md`/`SKILL.md` 让给 `writing-for-agents`、将 PR 正文模板让给 `pr`；将尾部 `unslop` 依赖改为“优先联动 `ps-unslop`，未安装时执行内联核心去腔规则”；移除 `"swarm logs"` 专有名词，并将强制 tab 缩进改为跟随目标仓库缩进风格。

### 3. `typescript-best-practices` → Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-typescript-best-practices/`）

- **理由**：实验 `B1` vs `B2` 证实即使在 `tsconfig` `strict: true` 与前沿模型下，基线仍会漏掉品牌化原语、零 `as` 强转、构造式建模与单次边界校验 4 类关键纪律；`B3` 进一步证明剥离 pstack 多平台映射和隐藏叶子多跳后，**只需 `1.22×` 基线 token 与 `0.99×` 耗时**即可稳拿 `17/18` 的完整类型安全收益。
- **改写要点**：更名 `ps-typescript-best-practices`；删除 4 行平台映射前导（`codex-tools.md` 等）与 Claude 专属 `paths:` 字段；将 `principle-type-system-discipline` 与 `principle-boundary-discipline` 精炼内联为顶部 2 条核心纪律（0 外部文件跳转）；在 description 中明示与 `ps-deslop`（事后 diff 清理）和 `ps-refactor`（结构重构流程）的边界；保留精简版 `references/patterns.md`（144 行，较原版 328 行压缩 56%）并补齐原版缺失的 `Real tests` 与 `Structured telemetry` 代码示例。
