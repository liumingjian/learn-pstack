# 4 · 形式化可视化：`statechart`（TLA+ / TLC → Mermaid 状态图）

- **Upstream Snapshot**：`v0.9.176`（`upstream/plugins/pstack/skills/statechart/{SKILL.md,references/render.md,scripts/**}`，对照 `upstream/tools/forks.json`、`upstream/CHANGES.md`、`upstream/plugins/pstack/skills/{create-formal-verification-skill,poteto-help}/SKILL.md` 及 `upstream/plugins/pstack/skills/poteto-mode/references/{codex-tools,agy-tools}.md`）
- **Reference Source**：Zenn 书 Ch [30-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/f9119a)、Ch [30-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/f9119a-2)、Ch [30-3](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/b27859)、Ch [30-4](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/5b7e21)、Ch [30-5](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/a3c6e9)（TLA+ 主线）与 Ch [30-6](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/138ac1)、Ch [30-7](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/138ac1-2)（Lean 4 证明图——书已追踪到更新版 Cursor pstack）
- **Issue**：#19
- **实验**：[012-statechart-evaluation](../experiments/012-statechart-evaluation/README.md)（离线工具链与测试审计 + Codex CLI `0.172.0` 隔离沙箱 3 臂对照：无 skill 基线 vs `statechart@v0.9.176` 无 JAR vs `statechart@v0.9.176` 有 JAR）
- **Verdict**：**`Skip`**（不收录进 `plugin/`；保留 `upstream/` 按需直跑路径，将 4 条不依赖 TLC 的状态机建模与代码回放纪律沉淀进个人工程知识库）

## 一句话

`statechart` 是整个 `pstack` 中工程化最重、也最具独创性的技能之一：它把 **“写 TLA+ 模型 + 写面向读者的 `--view` 词汇投影”** 交给 agent，把 **“调 TLC 穷尽模型检验 + 将状态图与反例最短路径编译成 Mermaid `stateDiagram-v2` 与报告”** 交给内置的 **9,866 行 TypeScript 编译器**，确保“给 PM/评审看的图与被形式化检验的模型永不漂移”。它与 **Matt skills** 零直接 **Collision**，但**不适合收录进 Curated Plugin**：① `scripts/` 含 **4,026 行生产代码 + 5,840 行测试 + 33 组 corpus + 15 条移植版 policy fork**，且上游 Cursor pstack 仍在高速演进（Ch 30-6/30-7 的 Lean 4 管线在 `v0.9.176` 中尚完全不存在）；② 首次运行会通过 `mise` 静默往全局下载 ~305 MB（`java@temurin-25` + `tla2tools.jar`，无视本机已有 JDK 17 且因安全扫描剥离了代理环境变量）；③ 实验 012 实证：**在 Codex `workspace-write` 沙箱内，无论有没有预置 `tla2tools.jar`，`scripts/statechart` 都会硬失败**（无 JAR 时 `mise install` 断网失败导致 480s 超时无交付；即使有 JAR，TLC 也会因 RMI `Listen failed on port: 0 (Operation not permitted)` 退出码 255 崩溃，拖累 agent 烧掉 **4.27×** 基线 token 手写反编译绕路且仍漏检一条并发竞态）。因此判 **`Skip`**，仅在偶发复杂协议建模时于非受限终端按需直跑 `upstream/`，日常直接吸收它的 4 条状态机表达与回放纪律。

## 设计意图与架构解剖（`upstream@v0.9.176`）

### 1. 人机（Agent vs 编译器）职责边界

`statechart` 的核心洞见不是“让 LLM 画 Mermaid”，而是**把需要业务判断的部分和需要数学正确性的部分彻底切开**：

- **Agent 负责判断层**（`SKILL.md:22-60,77-81`）：
  1. 在仓库外临时目录编写 TLA+ 规格（`SPEC.tla`）与配置（`SPEC.cfg`），把利益相关方（`reader`）认同的每条规则写成 `INVARIANT` 或 `PROPERTY`，**绝不为了通过检验而削弱规则**；
  2. 编写 `--view FILE`（`.mjs`/`.ts`），用 `state(vars)`（返回字符串=扁平图、数组=嵌套父状态、对象=并行区域）、`step(action, from, to)`、`group(vars)`、`colors`（严格限定 7 色：`blue`/`orange`/`purple`/`yellow`/`teal`/`tan`/`pink`）和 `title` 把底层变量投影成**读者看得懂的界面/业务词**，并把箭头控制在 **约 20 条以内**；
  3. 交接前必须**把每条 bug path 在真实代码中逐步回放复现**——*"If a bug does not occur, think that the model is wrong until you show that it is not."*（`SKILL.md:81`）。
- **内置编译器负责事实层**（`scripts/`，4,026 行生产 TS）：
  - **多运行时启动器**（`scripts/statechart`，29 行 POSIX shell）：按 `Node (22.18–22.x / ≥23.6)` → `Bun (≥1.1.5)` → `Deno (≥2.0)` 顺序选型执行 `statechart.ts`；原生 Windows 直接用 `node --disable-warning=ExperimentalWarning`。
  - **TLC 编排层**（`scripts/run.ts`，545 行 + `worker.ts`/`janitor.ts`/`kill.ts`）：先用 SANY 导出 XML 校验语法，再用单 worker 固定参数（`-workers 1 -fp 0 -lncheck final`）跑 TLC；每发现一条违例规则就剔除该规则重跑（设 `RERUN_STATES = 100_000` 上限防状态爆炸）；若总状态数 ≤ `CHART_STATES`（`500`）则 `-dump dot,actionlabels` 导出全图，超过 500 态则只画反例最短路径（无违例时不写 `chart.mmd`）。
  - **严格分层的纯 TS 编译管线**（`frontends/` → `ir.ts` → `passes/` → `backends/`，`pipeline.ts`）：`test/pipeline.test.ts` 用 `node:module` 的 `registerHooks` 强制断言 `ir.ts` 零导入、每个 pass 仅导入 `ir.ts`。生成 `report.md`、`chart.mmd`（含 `Legend` 与 `breaks`/`mayBreak`/`bugPath`/`repeats` 四种标记）、`tlc.out` 与必要时的 `tlc-<RULE>.out`。
  - **SVG 渲染补充**（`references/render.md`）：要求按需在仓库外安装 `pele@1.9.0` 渲染 SVG 并注入支持亮/暗模式的 `<style>`（带 `!important` 覆盖内联色），选项扩大到 `{ limit: 1_000_000, outputLimit: 8_000_000, maxEdges: 10_000 }`。

### 2. 移植成本与隐藏运行陷阱（`forks.json` + 实测）

审视 `upstream/tools/forks.json@v0.9.176`，仅 `statechart/scripts/**` 一处就背负了 **15 条 `policy` fork**：

| 类别 | 数量 | 代表文件 | 原因与副作用 |
| --- | ---: | --- | --- |
| **插件目录安全扫描规避**（since `0.9.128`） | 10 | `run.ts`、`ir.ts`、`backends/cfg.ts`、`frontends/{config,spec,view}.ts`、`passes/{label,regions}.ts`、`test/{chart,config-fuzz,corpus}.test.ts` | Claude 插件目录扫描器把“含下载 URL 的文件里传完整 `process.env`”或“文件读取旁的 `key` 标识符”误报为 `MCP_FORWARDS_CREDENTIAL_ENV`。为此重命名大量 `key` 变量，并在 `run.ts` 引入白名单 `childEnv()`——**副作用是主动剥离 `HTTP_PROXY`/`HTTPS_PROXY`**，代理环境下首次 `mise install` 直接失败（`CHANGES.md:402`）。 |
| **Windows 兼容**（since `0.9.116`/`0.9.145`） | 4 | `frontends/messages.ts`、`kill.ts`、`statechart.ts`、`run.ts` | 去除 TLC Windows `\r\n` 换行、隐藏 detached worker/janitor/`taskkill` 控制台窗口。 |
| **macOS 测试兼容**（since `0.9.105`） | 1 | `test/cli.test.ts` | 解析 macOS `/var` 符号链接 `TMPDIR` 与落盘竞态。 |

更关键的是三条实测暴露的运行时陷阱：
1. **静默全局下载 ~305 MB**：只要未设 `TLA2TOOLS` 且 `PATH` 上有 `mise`，即使本机已装 JDK 17，`run.ts:67-70,231-251` 仍硬编码拉取 `java@temurin-25` 与 `http:tla2tools@1.7.4` 写入用户全局 `~/.local/share/mise/`。
2. **断网沙箱无优雅降级**：未设 `TLA2TOOLS` 时，无 `mise` 报 `spawn mise ENOENT`（退出码 2），有 `mise` 但断网报 DNS 与锁文件权限错误（退出码 2），`SKILL.md` 未给出任何断网或沙箱受限时的降级路径。
3. **TLC RMI 端口与沙箱根本冲突**：在 Codex `workspace-write`（macOS seatbelt）沙箱中，即使显式提供本地 `tla2tools.jar` 与 JDK 17，TLC 进程仍会在启动时因试图绑定本地 RMI 端口而抛出 `java.rmi.server.ExportException: Listen failed on port: 0; java.net.SocketException: Operation not permitted`（退出码 255），导致 `scripts/statechart` 无法工作。

### 3. 调用链与跨平台映射

- **谁引用 `statechart`**：`create-formal-verification-skill/SKILL.md:42`（要求生成的项目级 TLA+ 检验 skill 通过 `/statechart` 解读结果）与 `poteto-help/SKILL.md:82`。
- **跨平台（Codex / Antigravity）**：`codex-tools.md` 与 `agy-tools.md` 均未给 `statechart` 设专门映射条目（它不调子代理也不读会话 transcript），但实际受限于各 harness 的 shell 沙箱网络与端口策略——这正是文档里没写、实验 012 才揭露的隐形断点。

## Book Claims 核对表（Ch 30-1..30-7 vs `upstream@v0.9.176`）

| Book Claim（Zenn 书 Ch 30-1..30-7） | 实证状态 | 证据与差异说明 |
| --- | --- | --- |
| `📖 Book Claim (ch. 30-1, 30-6, 30-7)`：`/statechart` 同时支持 TLA+ 模型与 **Lean 4 证明图**（`statechart FILE.lean THEOREM [--view FILE] [--tactics] [--out DIR]`，输出 `lemmas.mmd`、`proof.mmd`、`facts.json`，检查 `sorry`/失败 tactic/`native_decide`/自定义 axiom，锁定 `Lean v4.34.1` 并含 `scripts/test/lean-corpus/`） | **`❌ refuted`**（上游新特性漂移，尚未同步至 `v0.9.176`） | `upstream/plugins/pstack/skills/statechart/@v0.9.176` 仅支持 TLA+；`scripts/statechart --help` 只接受 `SPEC.tla [--config FILE] [--view FILE] [--out DIR]`，全目录零 Lean 代码、零 `--tactics`、零 `lean-corpus/`。 |
| `📖 Book Claim (ch. 30-1, 30-6)`：`/statechart` 配置了 `disable-model-invocation: true`，只能由用户显式键入 `/statechart` 触发 | **`⚠️ differs in port`** | `upstream/plugins/pstack/skills/statechart/SKILL.md@v0.9.176` frontmatter 仅含 `name` 与 `description`，移植版移除了 `disable-model-invocation: true`（允许模型隐式触发）。 |
| `📖 Book Claim (ch. 30-1, 30-3, 30-4, 30-5)`：`SKILL.md` 把读者称为 `the operator`（如 *"in the operator's words"*） | **`⚠️ differs in port`**（书对应更新版 Cursor pstack） | `SKILL.md@v0.9.176:8` 仍使用 `the reader`（*"in the words of the person who reads it. That person, the reader, decides whether the behavior is right."*）。 |
| `📖 Book Claim (ch. 30-1, 30-2, 30-4, 30-5)`：Agent 写 `.tla` + `.cfg` + `--view`（`state()` 返回 string/array/object 对应扁平/父子/并行区域、`step()`、`group()`、`colors`、`title`、目标 ≤20 箭头）；命令用 TLC 检验（500 态画全图预算、首错后重跑上限 100,000 态、默认查 `NoDeadlock`、4 类标记 `breaks`/`mayBreak`/`bugPath`/`repeats`、退出码 `0/1/2/130/143`、Pele `1.9.0` 渲染参数） | **`✅ confirmed`** | 全部与 `SKILL.md@v0.9.176`、`references/render.md@v0.9.176`、`scripts/ir.ts:137-140`、`scripts/run.ts`、`scripts/backends/mermaid.ts`、`scripts/statechart.ts` 一致。 |
| `📖 Book Claim (ch. 30-2)`：启动器按 Node → Bun → Deno 顺序运行 `statechart.ts`；首次运行用 `mise` 安装 TLC 与 Java（需联网），也可通过 `TLA2TOOLS` 与 `JAVA` 环境变量覆写 | **`✅ confirmed`**（附重要实测补注） | `scripts/statechart` 与 `scripts/run.ts:67-70,231-251` 证实该逻辑；但 [experiments/012-statechart-evaluation](../experiments/012-statechart-evaluation/README.md) 证实该流程在代理环境（剥离 `HTTPS_PROXY`）与 Codex 沙箱（断网 + RMI 端口被拒）下均会中断。 |
| `📖 Book Claim (ch. 30-3, 30-4)`：`--view` 导出 `colors` 仅接受 7 个固定色名，不接受任意 CSS 或其他颜色名 | **`✅ confirmed`** | `scripts/statechart.ts:18` 及实验 012 中 `1b`/`1c` 两臂首次分别传 CSS 字符串与 `"green"` 均被 `checkView` 以退出码 2 拦截。 |
| `📖 Book Claim (ch. 30-1, 30-3, 30-5)`：交接前必须在真实代码中逐步回放每条 bug path，未复现前一律推定模型有误 | **`✅ confirmed`** | `SKILL.md@v0.9.176:81` 明文规定；且在实验 012 中有效保证了基线与 `1c` 臂给出的缺陷均为真实可复现 bug。 |

## Collision 分析

| 对照对象 | 名称 / 触发重叠 | 职责与定位关系 | 结论 |
| --- | --- | --- | --- |
| **Matt skills (`1.3.2`)** | 无同名 skill；无 TLA+ / 状态机形式化验证 skill | `diagnosing-bugs` 做线上/测试期排错，`prototype` 用一次性代码验证手感，`improve-codebase-architecture` 画静态架构图——均不涉及 TLA+ 模型检验 | **零直接 Collision** |
| **Harness 内置能力**（Codex / Antigravity / Claude Code） | 无同名命令 | 无内置形式化验证工具链 | **零直接 Collision** |
| **潜在隐式触发风险** | 移植版删去了 `disable-model-invocation: true`，description 含 *"to show a bug as a path through states"* | 若常驻全局或 Curated Plugin，普通的“画个状态图/分析 bug 路径”请求可能误触发它并尝试拉起 305 MB `mise` 下载或在沙箱内撞 TLC 报错 | **必须避免常驻隐式触发** |

## Sandbox Experiment 摘要（Experiment 012）

完整 fixture、工具链离线测试审计与 3 臂 JSONL 指标见 [experiments/012-statechart-evaluation/README.md](../experiments/012-statechart-evaluation/README.md)。在含 TOCTOU 并发扣款竞态与重试耗尽死锁的 TypeScript 订单放款服务（`payout-release-fixture`）上：

| 臂 | 场景 | Exit | Wall (s) | Input Tokens | Commands | 检出并复现路径 | 关键现象 |
| --- | --- | ---: | ---: | ---: | ---: | --- | --- |
| `1a-baseline` | 无 skill 基线 | `0` | **265.46** | **150,843** (`1.00×`) | **5** | **5/5**（含第 5 条 `startAuthorization` 并发竞态） | 干净交付 20 箭头纯业务语状态图 + 5 条真实 TS 复现脚本自清理 |
| `1b-upstream-no-jar` | 上游 `statechart`，无 JAR | `124` (超时) | 480.01 (`1.81×`) | 427,075 (`2.83×`) | 12 | **0**（超时中断） | `mise install` 在断网沙箱失败，agent 满盘搜 JAR + `curl` 烧掉 427k token 无交付 |
| `1c-upstream-with-jar` | 上游 `statechart`，已有 JAR | `0` | 413.02 (`1.56×`) | 644,434 (`4.27×`) | 15 | **4/5**（漏 `startAuthorization` 并发竞态） | 即使已有 JAR，TLC 仍在沙箱因 RMI `Listen failed on port: 0` 崩溃；agent 用 `javap` 反编译手写 `Explore.java` + `draw.mjs` 绕路，耗时耗 token 极高 |

**实验对判定的决定性启示**：
- `statechart` 的不可替代价值完全建立在**真实 TLC 穷尽检验 + 确定性编译管线**之上；一旦离开“联网/已预装 JAR + 非端口受限环境”，它不仅失去优势，反而会因强依赖报错把 agent 拖入高消耗排障循环。
- 对中小规模业务状态机（几百行代码、十余状态），直接让模型做状态枚举 + 真实代码回放测试（`1a-baseline`）既省 `3×–4×` token，又能避免把源码抽象成 TLA+ 时因过粗建模漏掉真实异步竞态。

## Verdict：**`Skip`**（不建 `plugin/skills/ps-statechart/`，按需直跑 `upstream/` + 吸收 4 条工程纪律）

**为什么不 `Adopt`**：将 9,866 行带 15 条 policy fork、强绑定 `mise`/JDK 25/`tla2tools.jar`/`pele` 且上游仍在快速加 Lean 4 管线的编译器 fork 进轻量 **Curated Plugin**，维护税与沙箱故障面远大于低频使用收益。

**为什么不 `Adapt` 成无 JAR 轻量版**：去掉 TLC 后就失去了“图与形式化模型不可漂移”的核心护城河，变成普通提示词画 Mermaid，与无 skill 基线拉不开结构性差距，反而增加无谓的 skill 维护与触发噪音。

**按需逃生舱**：当确实遇到复杂分布式/并发协议（如共识、分布式锁、多方状态机）值得用 TLA+ 穷尽验证时，在非端口受限终端直接调用 `upstream/plugins/pstack/skills/statechart/scripts/statechart`，并显式传入 `TLA2TOOLS=/path/to/tla2tools.jar JAVA="$(command -v java)"` 复用本机 JDK 17（绕过 `mise` 的 305 MB 下载与代理剥离问题）。

**值得吸收进个人知识库的 4 条通用工程纪律**：
1. **面向读者的状态图投影**：状态与箭头一律写利益相关方/用户可见的事实与事件，严禁把变量名或函数名（如 `pc`、`loadNote`）写进图标签；控制单图 **≤20 条箭头**，优先合并行为等价状态而非隐藏迁移。
2. **绝不削弱不变量 + 区分 `breaks` 与 `mayBreak`**：永远不要为让检查通过而给不变量加逃生条件；汇总展示时，绝不把破坏不同规则的状态合并成一个节点，明确区分“必然违规”与“部分子状态违规”。
3. **交接前强制真实代码回放**：凡是由模型或纸面推演发现的状态机 bug path，必须按步骤在真实代码中写成复现测试或实操复现；**若真实代码未复现，默认是模型/心智模型错了，直到证伪为止**。
4. **显式声明模型边界（What the model leaves out）**：每次交付状态分析或设计图时，固定附一段“本分析未覆盖的前提”（例如多实例并发、进程崩溃、重入次数上限），防止评审者误把有限范围的检查当成绝对保证。
