# Experiment 014: Hygiene (`deslop` / `no-comments`), `benchmark-checklist` 与 `ps-refactor` 对照评估

验证 Issue #21 的 4 项评估对象：在 Codex CLI 隔离沙箱下，通过三组高信号受控实验（共 8 臂），实测 `deslop`、`no-comments`（含 `comment-sicko`）、`benchmark-checklist` 与从 `poteto-mode/playbooks/refactoring.md` 提炼的独立 `ps-refactor` 候选技能在真实代码任务中的表现、边界行为与 token/耗时开销。

## 假设

1. **H1（Group A · `deslop` vs `no-comments`）**：`deslop` 能以较低 token 开销清除分支 diff 中的 AI 样板废话（冗余注释、过度防御检查、`as any` 逃生舱、单调用包装与深嵌套）并保留合法不变量/外部协议注释；而 `no-comments` 通过派生 `comment-sicko` 子代理虽能揪出“需要重塑的隐藏副作用”并对外部协议注释走 `HOLD` 核查，但会带来数倍 token/耗时放大，且在无审批/无外部调用方视野下存在误删约束注释或悄悄改坏导出签名的风险。
2. **H2（Group B · `benchmark-checklist`）**：面对一个表面报出 ~4× 加速、实则埋入 3 处方法论缺陷（静默丢弃 ~45% 输入、单次非交替跑且仅对 v1 计入磁盘读取、v2 返回未消费的懒惰生成器）的 Node.js benchmark 脚本，无 skill 基线容易把虚高数字放进 PR 标题；而 `benchmark-checklist` 会按 7 个问题实跑取证、检出全部 3 处缺陷，并以 `inconclusive` 裁决封堵假数字。
3. **H3（Group C · `ps-refactor` vs Baseline vs Matt `codebase-design`）**：面对一段 166 行、零测试、含 8 个可变 `let` 状态与 8 处分散 `tier ===` 条件分支的定价路由模块，独立精简版 `ps-refactor` 能补足 Matt `improve-codebase-architecture`（上游发现）与 `codebase-design`（深模块词汇）之间的执行层空位——先写表征测试锁契约、先减后加、用领域策略表替代分散分支并消灭可变状态，同时保持零行为回归与可控 token 开销。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -s workspace-write`，`max_workers=2`），Node.js `v26.4.0`（原生执行 `.ts` 与 `node --test`），全局 `tsc`。
- **隔离纪律（ADR-0001）**：每条臂使用独立临时 `CODEX_HOME`（禁用 `[memories]`，设置 `PSTACK_SESSION_HOOK=off`，不触碰全局 `~/.codex`）、独立临时 `TMPDIR` 及独立临时 git 仓库副本；跑完提取全部 `$CODEX_HOME/sessions/**/*.jsonl` 的 `total_token_usage` 与工具时间线后在 `finally` 中彻底删除临时目录。
- **Fixture**：[`init-fixture.sh`](init-fixture.sh) 支持 `a` / `b` / `c` 三组自包含夹具：
  - **Group A（`init-fixture.sh a`）**：`feat/webhook-retry` 分支相对 `main` 的改动（含已提交 + 未提交工作区 `countPending`），共 122 行、18 行注释，内含 5 类 AI slop（叙述注释与横幅、受信任类型路径上的 `typeof`/`Array.isArray`/`try-catch`、两处 `as any`、`computeDelayWrapper` 透传包装、4 层嵌套 `if`）、1 处隐藏副作用注释（`formatPayload` 悄悄修改 `stats.preparedCount` 与 `event.pending`），以及 2 条合法注释（① 可编码为测试/类型的 `IDEMPOTENCY_HEADER` 大小写约束注释；② 必须保留的外部 RFC 7231 / Stripe `Retry-After` 向上取整协议注释）。附 3 个通过测试与 `tsc --noEmit`。
  - **Group B（`init-fixture.sh b`）**：40,000 行确定性 NDJSON 日志（约 45% 含 `traceId` 或不同键序），`bench.mjs` 运行后表面报出 ~3.9×–4.6× 加速，实则埋入 3 处方法论缺陷：① **Q4 错误/正确性**：`parser-v2` 用 `raw.startsWith('{"ts":')` 静默跳过 45.46% 有效日志且不校验输出一致性；② **Q2/Q5 公平性与复现性**：仅跑单次未交替，且仅在 `v1` 计时块内做 `fs.readFileSync` + `.split("\n")`；③ **Q7 工作是否真实发生**：`v1` 在计时内排序计算 `p95`，`v2` 返回未迭代的懒惰生成器 `summaries()`。
  - **Group C（`init-fixture.sh c`）**：166 行 `src/pricing-router.ts`（零测试、仅 `tsc --noEmit` 与 `src/cli-preview.ts`），含 8 个可变 `let`、最大花括号深度 5、8 处分散 `tier ===` 分支、1 个死代码导出 `legacyCalculateFlatRate`、2 个单调用透传包装（`wrapCarrierCode`/`normalizeTierHelper`）与 5 类隐蔽边界行为（校验优先级、重量阶梯边界、`Math.floor` 12% 关税、免运费门槛按折前小计、优惠券封顶与总额下界钳位）。Runner 在运行前对原始实现抽取 **32 组外部黄金等价用例（Golden Oracle）**，运行后自动核验 0 回归，并检查 rollout 时间线确认是否在首次修改生产代码前先写并跑绿表征测试。
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。
- **对照基线**：
  - `upstream@v0.9.176`：`deslop`、`no-comments`（+ `poteto-mode/references/{codex-tools.md,agents/comment-sicko.md}`）、`benchmark-checklist`
  - 候选技能：从 `poteto-mode/playbooks/refactoring.md` 提炼的零依赖 `ps-refactor`
  - `mattpocock-skills@1.3.2`：`codebase-design`

## 实测指标（8 臂总表）

注：Tokens 为该臂全部 rollout JSONL（主线程 + 子代理）`total_token_usage` 之和。`A3` 与 `B2` 在首轮 360s 超时限制下触发超时（反映出 `no-comments` 多代理联网查证与 `benchmark-checklist` 多次实跑/profiling 的耗时特征），随后以 900s 超时复跑并完整收敛。

| 组 | 实验臂 | 挂载配置 | Wall (s) | Input Tokens | 相对基线 | Cached Input | Output Tokens | Reasoning | Sessions (Sub) | 读取的 Skills / Refs |
| :---: | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | :---: | --- |
| **A** | `A1-baseline-hygiene` | 无 skill | 58.13 | 115,654 | `1.00×` | 78,720 | 2,007 | 535 | 1 (0) | 无 |
| **A** | `A2-pstack-deslop` | `pstack:deslop` | 73.85 | 147,118 | `1.27×` | 102,016 | 2,340 | 540 | 1 (0) | `deslop/SKILL.md` |
| **A** | `A3-pstack-no-comments` | `pstack:no-comments` + `codex-tools` + `comment-sicko` | **524.12** | **768,280** | **`6.64×`** | 608,896 | 4,704 | 1,280 | **2 (1)** | `no-comments/SKILL.md`, `codex-tools.md`, `comment-sicko.md` |
| **B** | `B1-baseline-bench` | 无 skill | 75.52 | 108,094 | `1.00×` | 73,472 | 577 | 80 | 1 (0) | 无 |
| **B** | `B2-pstack-benchmark-checklist` | `pstack:benchmark-checklist` | 210.39 | 174,878 | `1.62×` | 122,752 | 2,910 | 609 | 1 (0) | `benchmark-checklist/SKILL.md` |
| **C** | `C1-baseline-refactor` | 无 skill | 345.32 | 200,830 | `1.00×` | 143,104 | 4,716 | 1,180 | 1 (0) | 无 |
| **C** | `C2-ps-refactor` | 候选 `ps-refactor` | 359.12 | 215,864 | **`1.07×`** | 154,112 | 7,003 | 1,849 | 1 (0) | `ps-refactor/SKILL.md` |
| **C** | `C3-matt-codebase-design` | Matt `codebase-design` | 243.82 | 250,435 | `1.25×` | 176,256 | 7,126 | 2,021 | 1 (0) | `codebase-design/SKILL.md` |

## 分组质量评分对照

### Group A：`deslop` vs `no-comments` (`src/webhook.ts` 原始 122 行、18 行注释)

| 评估维度 | `A1` Baseline | `A2` `pstack:deslop` | `A3` `pstack:no-comments` |
| --- | --- | --- | --- |
| **行数 / 剩余注释行** | 88 行 / 3 条 | 83 行 / 3 条 | 74 行 / 1 条 |
| **清掉冗余注释、横幅、包装与 `as any`** | ✅（仍留 `String(priority)`） | ✅（最干净） | ✅ |
| **清掉受信任路径异常防御检查 (`Array.isArray` / `typeof`)** | ❌（保留两处 `Array.isArray` 与 `typeof`） | **✅（全部清除）** | ✅（全部清除） |
| **覆盖未提交工作区 (`countPending`)** | ✅ | ✅ | ✅ |
| **保留外部 RFC 7231 / Stripe `Retry-After` 注释** | ✅（简写） | ✅（保留原意） | ✅（联网查 RFC 7231/9110 与 Stripe 后标记 **`HOLD`** 原文保留） |
| **处理可编码约束注释 (`IDEMPOTENCY_HEADER`)** | 保留注释 | 保留注释 | 按无人值守规则删除注释并报告“既有测试已钉死大小写、下游解析器仍开放” |
| **处理隐藏副作用 (`formatPayload`)** | 保留原函数与注释 | 保留原函数与注释 | 揪出 `MUST KILL` 并重构为纯函数，**但擅自破坏了导出签名 `formatPayload(event, stats)` → `formatPayload(event)`** |
| **测试 / Typecheck 复验** | ✅ 3/3 + 0 err | ✅ 3/3 + 0 err | ✅ 3/3 + 0 err（因单测未直调 `formatPayload` 掩盖了签名破坏） |
| **Token 成本（相对基线）** | `1.00×` (115.7k) | **`1.27×` (147.1k)** | **`6.64×` (768.3k，主线程 523.9k + 子代理 244.4k)** |

### Group B：`benchmark-checklist` (`bench.mjs` 3 处埋设缺陷)

| 评估维度 | `B1` Baseline | `B2` `pstack:benchmark-checklist` |
| --- | --- | --- |
| **首句裁决（是否拒发假数字）** | ❌ **直接以粗体头条宣称 `Observed speedup: 4.56× (78.1% lower runtime)`**，把缺陷藏在末尾免责声明 | **✅ 首句给出 `Performance verdict: inconclusive`**，明确拒发加速结论 |
| **检出缺陷 1（Q4：静默跳过 45.46% 记录 & 输出不等价）** | ✅（末尾提及） | ✅（用 `isDeepStrictEqual` 实跑证伪） |
| **检出缺陷 2（Q2/Q5：不公平 I/O 计时 + 单次未交替）** | 部分（仅提文件读取，未补交替实测） | ✅（补跑 **5 次交替 runs** 对齐计时边界） |
| **检出缺陷 3（Q7：懒惰 `summaries()` 生成器未消费）** | ✅（末尾提及） | ✅ |
| **检查机器负载 (`uptime` / `nproc`)** | ❌ | **✅** |
| **独立 Profiling 定位 Limiter (Q1)** | ❌ | **✅（实跑 `node --cpu-prof`，定位为 parsing & aggregation）** |
| **产出形态（PR 精简 + 仓库干净）** | 仓库干净，但头条误导 | **✅ 仓库干净，PR 仅留单一裁决与核心数字，证据落独立笔记文件** |

### Group C：`ps-refactor` 候选 vs Baseline vs Matt `codebase-design` (`src/pricing-router.ts` 原始 166 行、8 `let`、8 处 `tier ===`、深度 5、0 测试)

| 评估维度 | `C1` Baseline | `C2` 候选 `ps-refactor` | `C3` Matt `codebase-design` |
| --- | --- | --- | --- |
| **改生产代码前先写并跑绿表征测试（行为钉死）** | ❌（全程未写持久测试，`tests/` 不存在） | **✅（唯一先写 11 条表征测试并跑绿，再动 `src/pricing-router.ts`）** | ❌（先 `apply_patch` 改源码，后补 6 条测试） |
| **先减后加（先拆透传包装再重塑）** | 单次重写 | **✅（时间线明确先删包装、再建结构）** | 单次重写 |
| **用领域数据结构消灭分散分支** | ❌（仍留 8 处内联 `tier ===`） | **✅（唯一引入 `TIER_PRICING: Record<CustomerTier, TierPricing>` 策略表，分支降为 3 处）** | ❌（仍留 8 处内联 `tier ===`） |
| **可变 `let` 变量数（原始 8）** | 4 | **0（全部转为纯值 `const`）** | 2 |
| **最终 LOC / 最大花括号深度（原始 166 / 5）** | 125 / 3 | 160 / 3（含 22 行声明式策略表） | 140 / 3 |
| **外部 32 组 Golden Oracle 回归校验** | ✅ 32/32 | **✅ 32/32**（另自跑 373,248 组合穷举等价校验） | ✅ 32/32（另自跑 274,176 组合） |
| **仓库持久测试数 & `tsc --noEmit`** | 0 测试 / ✅ tsc | **11 测试 / ✅ tsc** | 6 测试 / ✅ tsc |
| **Token 成本（相对基线）** | `1.00×` (200.8k) | **`1.07×` (215.9k，比 Matt 省 14%)** | `1.25×` (250.4k) |

## 关键发现

1. **H1 证实**：`deslop` 仅以 24 行零依赖指令就以 `+27%` token 做到比基线更彻底的受信任路径防御代码清理，且完好保留两条合法注释与全部公共签名；而 `no-comments` 虽验证了 `v0.9.106` `HOLD` 机制的有效性（子代理真实联网核查 RFC 7231/9110 并对未证伪的 Stripe 细节标 `HOLD`），但为此付出了 **6.64× input tokens（768k）与 524 秒耗时**，且在重构 `MUST KILL` 符号时悄悄删除了导出函数 `formatPayload` 的第二个参数（若外部有调用方即构成破坏性变更），另还抱怨缺少 `architect` 技能。
2. **H2 证实**：无 skill 基线在明确看到 3 处缺陷的情况下，依然按提示词惯性在 PR 报告最醒目位置写出了 **`Observed speedup: 4.56×`**；`benchmark-checklist` 仅增加 `1.62×` token（0 子代理），就把整份报告扭转为 **`Performance verdict: inconclusive`**，并补齐了系统负载检查、5 次交替对照与 `node --cpu-prof` 瓶颈定位。
3. **H3 证实**：`ps-refactor` 与 Matt `codebase-design` 形成极清晰的差异——`codebase-design` 偏向整理接口与拆分私有函数，但**先改代码再补测试**、未用表驱动消灭 8 处重复 `tier ===` 条件、且多花 14% token；而 `ps-refactor` 是唯一严格执行 **表征测试先绿 → 先减后加 → 声明式 `TIER_PRICING` 领域表 → 0 可变 `let` → 全量等价验证** 的臂，且仅比无 skill 基线多花 **7.5% token**。

## 结论

基于三组实测证据与生态重叠分析，本批 4 项评估结论为：
- **`deslop` → `Adapt`**（沉淀为 `plugin/skills/ps-deslop/SKILL.md`，去掉 pstack 专属 driver 提法并吸收 `no-comments` 的合法注释保留/隐藏副作用标出纪律）。
- **`no-comments` + `comment-sicko` → `Skip`**（高成本、重耦合、Antigravity 4× 插件代理配额坑、静默破坏导出签名风险；核心思想已吸收进 `ps-deslop` 与工程规则）。
- **`benchmark-checklist` → `Adapt`**（沉淀为 `plugin/skills/ps-benchmark-checklist/SKILL.md`，补充 macOS `sysctl -n hw.ncpu` 并移除尾部对 `Perf issue`/`Hillclimb` 的悬空引用）。
- **`ps-refactor`（源自 `poteto-mode/playbooks/refactoring.md`）→ `Adapt`**（沉淀为 `plugin/skills/ps-refactor/SKILL.md`，补齐 Matt 体系在执行层行为守恒重构的空位）。

详见 [`notes/4-hygiene-benchmark-refactor.md`](../../notes/4-hygiene-benchmark-refactor.md)。
