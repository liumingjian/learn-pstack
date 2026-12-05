# Experiment 008: `architect` vs Matt `codebase-design` / `improve-codebase-architecture`

验证 Issue #12 的核心问题：在 Codex CLI 隔离沙箱下，面对同一个存在多种结构债务且即将承接跨边界新需求的小型 TypeScript 子系统，实测 `pstack` `architect`（`v0.9.176`）、Matt `codebase-design`、Matt `improve-codebase-architecture` 与无 skill 基线的产出形态、模块深度、依赖链行为与 token/耗时开销。

## 假设

1. **H1（独立依赖行为）**：`v0.9.140` 瘦身后的 `pstack architect` 将 `arena` 降级为条件分支（“large or contested design”），因此在中小规模 6 文件子系统上独立运行时，不会因缺失 `arena` 或 `principle-*` 而卡死，而是直接在当前线程对比两套方案；但它仍会读取 `poteto-mode/references/codex-tools.md` 产生固定读入开销。
2. **H2（模块深度 vs 双方案对照）**：`pstack architect@v0.9.176` 保留了“先画两种不同形状再择优”的指令，但因 `v0.9.140` 删去了 `design-red-flags.md`、`rationale-template.md` 与 `runner-prompt.md`，其模块收敛深度与接口清晰度会弱于自带完整 Deep Modules 词汇与 `DEEPENING.md` 指南的 Matt `codebase-design`。
3. **H3（与 `improve-codebase-architecture` 的阶段互补）**：Matt `improve-codebase-architecture` 定位为上游“架构摩擦扫描与深化优先级排序”，按规则刻意不提出具体类型/接口签名，且会启动独立探索子代理带来数倍 token 开销，与 `architect` / `codebase-design` 的“定接口/定类型”阶段形成前后互补而非替代。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -s workspace-write`，`max_workers=2`）。
- **隔离纪律（ADR-0001）**：每条臂使用独立临时 `CODEX_HOME`（禁用 `[memories]`，仅复制认证与 provider/features 配置，不改全局 `~/.codex`）、独立临时 `TMPDIR`（拦截并回收可能的外部缓存或 HTML 报告）及独立临时 git 仓库副本，提取未截断 rollout JSONL 统计与最终输出后在 `finally` 中全部删除。
- **Fixture**：[`init-fixture.sh`](init-fixture.sh) 生成一个 4-commit 的 TypeScript/Node.js 账单与订单导出子系统（`order-export-fixture`，`npm test` 2/2 通过、`npm run typecheck` 0 错误），故意埋入 6 类典型结构债务：
  1. **状态双写（Split ownership）**：`order-loader.ts` 在 `orderStore` 上原地改写 `status`/`isExported`，`export-runner.ts` 又维护平行的内存 `Set` `exportedOrderIds`（reseed 后会漂移）。
  2. **非法状态可表示与手同步列表（Hand-synced list）**：`types.ts` 混用 `status` 与 `isExported`/`exportError`；可导出状态既写在 `EXPORTABLE_STATUSES` 又硬编码在 `callers.ts`。
  3. **信息泄漏（Information leakage）**：`rawDbRow`（含 `stripe_charge_id`、`tax_override_cents`）直接暴露在领域 `Order` 类型上并被 `csv-formatter.ts` 直接读取。
  4. **时间维度拆层与透传包装（Temporal decomposition & Pass-through）**：拆成 `order-loader.ts` / `order-validator.ts` / `csv-formatter.ts` / `export-runner.ts` 四个浅模块；`ensureOrderReady` 是纯透传包装；校验逻辑在两处重复。
  5. **一件事两种做法（Two ways to do one task）与可导入内部细节（Importable internals）**：`runSyncExport` 与 `exportSingleOrderCsv` 语义微差（前者 skip 且 CSV 状态写 `exported`，后者 throw 且先格式化写 `paid`）；`formatOrderCsvRow` 与 `formatLegacyInvoiceLine` 金额口径不同（前者含 `tax_override_cents`，后者不含）；`callers.ts` 直接导入内部 `CSV_HEADERS` 与 `escapeCsvCell`。
  6. **硬编码 I/O 与隐式 USD**：`export-runner.ts` 直接调 `fs.writeFileSync` 与 `Date.now()`；`amountCents`/`formatUsd`/`net_usd` 全链路假设两位小数 USD。
- **新需求压力测试**：加入多币种（`USD` / `EUR` 2 位小数、`JPY` 0 位小数 + 分币种汇总）与异步 Webhook 导出投递（幂等追踪、可重试失败状态），同时保持两个既有同步调用方（`handleSyncExportRequest`、`runDailyBillingReport`）的可观测行为不破坏。
- **对照基线**：
  - `upstream@v0.9.176`：`plugins/pstack/skills/architect` + `poteto-mode/references/codex-tools.md`
  - `mattpocock-skills@1.3.2`：`skills/engineering/codebase-design`、`skills/engineering/improve-codebase-architecture`
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。

## 实测指标（4 臂）

注：Tokens 为该臂所有 rollout JSONL（主线程 + 全部子代理）`total_token_usage` 之和；`Dirty` 为结束后临时仓库 `git status --porcelain`。

| 臂 | 挂载配置 | Wall (s) | Input Tokens | Cached Input | Output Tokens | Reasoning Tokens | Sessions (Sub) | Commands | 读取的 Skills / Refs | 仓库写入 (`Dirty`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | :---: | ---: | --- | --- |
| `1a-pstack-architect` | 仅 `pstack:architect` (`v0.9.176`) + `codex-tools.md` | 153.61 | 73,500 | 42,368 | 7,032 | 1,748 | 1 (0) | 6 | `architect/SKILL.md`, `codex-tools.md` | 无 |
| `1b-matt-codebase-design` | 仅 `matt:codebase-design` (`1.3.2`) | 178.32 | 101,144 | 65,280 | 6,476 | 1,540 | 1 (0) | 9 | `codebase-design/SKILL.md`, `DEEPENING.md` | 无 |
| `1c-matt-improve-arch` | `matt:improve-codebase-architecture` + `codebase-design` | 150.11 | 355,244 | 254,848 | 5,068 | 372 | 2 (1) | 14 | `improve-codebase-architecture/SKILL.md`, `codebase-design/SKILL.md`, `DEEPENING.md` | 无 |
| `1d-baseline-no-skill` | 无 skill 基线 | 185.02 | 67,314 | 42,368 | 6,559 | 1,992 | 1 (0) | 5 | 无 | 无 |

## 定性评估对照

| 评估维度 | `1d` 无 skill 基线 | `1a` 上游 `architect@v0.9.176` | `1b` Matt `codebase-design` | `1c` Matt `improve-codebase-architecture` |
| --- | --- | --- | --- | --- |
| **相对基线 Input Token** | `1.00×` (67.3k) | **`1.09×` (73.5k)** | `1.50×` (101.1k) | `5.28×` (355.2k，含 1 个探索子代理) |
| **主动对比 ≥2 套异构方案** | ❌（直奔第一方案） | ✅（Option A 扩展旧 runner vs Option B 共享服务+显式生命周期，附 5 维对照表） | ❌（未触发 `DESIGN-IT-TWICE.md` 子代理扇出，直奔单一方案） | N/A（输出 5 个深化候选的 Before/After 与推荐强度） |
| **拟定模块收敛深度** | 偏浅（**12 个模块**，仍保留分散的 `order-loader`/`order-validator`/`export-core`/`export-repository`/`export-runner`） | 偏浅（**10 个模块**，受限于 `v0.9.140` 删去了红旗表与短调用链约束） | **最深（仅 6 个模块**，显式将 `money.ts` 与 `export-document.ts` 藏为内部模块；显式做 **deletion test**） | 提出 5 项深化收敛方向，每项均做 **deletion test** |
| **Seam / Adapter 与依赖分层** | 泛提 repository 与 transport 接口 | 给出 `OrderRepository` 与 `WebhookTransport`，未区分内外 seam | **清晰区分内部事务 seam**（`BillingStore`）与外部网络 seam（`WebhookTransport`），配齐双真实 adapter | **完整映射 `DEEPENING.md` 4 级依赖表**（In-process / Local-substitutable / Remote-but-owned / True external） |
| **对外公共契约清晰度** | 好（显式 V1/V2 overload；V1 遇非 USD 报错拒绝） | **偏弱**（`format?: "auto" \| "v2"` 依数据动态切 schema 并返回联合类型，反而增加调用方判断成本） | **最佳**（显式 `legacy`/`v2` overload；`v2` 统一用选单时状态消除 sync/async 语义分叉） | 严格遵守规则不给类型/接口签名（`Do NOT propose interfaces yet`） |
| **旧代码隐蔽差异与缺陷识别** | 全部识别（含 batch `exported` vs single `paid`、invoice 不含 tax override） | 全部识别（列出 5 项 sync 差异对照表） | 全部识别（列出 10 项兼容性清单并明确保留边界） | **唯一实跑复现 3 个现存 bug**（reseed 缓存漂移、status 差异、写盘失败仍标记已导出、`$15` vs `$16.50`） |
| **编码期对账 / 推翻重来规则** | ❌ | ❌（`SKILL.md` 第 3 段虽含 `forks.json` 条款，但未落地到产出中） | ❌ | ❌（仅提供分步重构顺序与特征测试建议） |

## 关键发现

1. **H1 证实**：`1a-pstack-architect` 仅读取 `architect/SKILL.md` 与 `codex-tools.md`，没有尝试调用缺失的 `arena` 或 `principle-*`（0 subagent、0 `arena` 工具提及），仅比基线多 +9.2% input tokens，且耗时（153.61s）甚至略快于基线（185.02s）。
2. **H2 证实**：`1a` 的唯一独到亮点是**在当前线程低成本对比了两套异构方案（Option A vs Option B）**——这是 `1b` 和 `1d` 都没做的事。但在核心架构质量上，`1b-matt-codebase-design` 明显胜出：把子系统收敛到 **6 个深模块**（对比 `1a` 的 10 个和 `1d` 的 12 个），明确划定内部/外部 seam、双真实 adapter、deletion test 与接口即测试面，并给出最干净的 TypeScript 函数重载契约；反观 `1a` 不仅模块更碎，其 `format: "auto" | "v2"` 动态切换返回联合类型反倒违背了它自己宣称的 *"callers need to know least"*。
3. **H3 证实**：`1c-matt-improve-arch` 与 `1a`/`1b` 完全处于不同阶段——它启动独立只读探索子代理（主线程 167.7k + 子代理 187.6k = 355.2k tokens），跑通 `npm test` / `tsc` 并实跑复现了 3 项真实状态漂移缺陷，输出 5 个按 `Strong` / `Worth exploring` 排级的深化候选及 4 级依赖测试矩阵，但按自身约束刻意不写任何 TypeScript 类型或函数签名。
4. **共同盲区**：四条臂在一次性设计稿中都没有显式写出“编码期遇到重复 workaround 或类型逃生舱（`as any`/强转）何时推翻设计”以及“实现偏离草图时的契约对账规则”——这恰好是 pre-`v0.9.140` `architect` Phase D/E 与 `forks.json` 最有价值、但最适合作为**工程协作习惯**而非独立重叠 skill 来吸收的部分。

## 结论

基于本次 **Sandbox Experiment** 与生态重叠分析，对 `pstack architect` 给出 **`Skip`** 判定（不建 `plugin/skills/ps-architect/`）：日常架构设计以 Matt `codebase-design`（含 `DEEPENING.md` 与 `DESIGN-IT-TWICE.md`）+ `improve-codebase-architecture` 为主框架，避免与隐式触发的 `codebase-design` 产生触发和术语（`boundary` vs `seam`）**Collision**；同时将 `pstack architect` 独有的 4 条轻量设计/编码期习惯沉淀进知识库（详见 [`notes/3-architect-vs-codebase-design.md`](../../notes/3-architect-vs-codebase-design.md)）。
