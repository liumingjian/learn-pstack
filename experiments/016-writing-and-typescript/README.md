# Experiment 016: Writing Standards (`technical-writing` / `unslop`) 与 `typescript-best-practices` 对照评估

验证 Issue #24 的 3 项评估对象：在 Codex CLI 隔离沙箱下，通过两组 8 臂受控实验，实测 `technical-writing`、`unslop`（及与 Matt `writing-for-agents` 的共存边界）与 `typescript-best-practices`（含 `references/patterns.md` 与 `Adapt` 自包含对照）在真实文档重写与 TypeScript 类型加固任务中的行为差异、规则遵守率与 token/耗时开销。

## 假设

1. **H1（Suite A · `technical-writing` vs `unslop` vs Baseline）**：面对一份混杂 Explanation / How-to / Reference 三种模式、并埋入 **56 处可计数 AI 写作腔与格式破绽** 的粗稿 RFC（`docs/cache-invalidation-rfc.md`），无 skill 基线在被显式要求去 fluff 时虽能消掉表面热词，但会保留混杂模式单体结构；`unslop` 能进一步收紧词数与句式但不触发文档拆分；只有 `technical-writing`（叠加 `unslop`）会按 Diátaxis 拆成彼此互链的单模式文档，同时在 How-to 中落实“条件前置 + 祈使句 + 实操验证”与干练的 Reference 规格表。
2. **H2（Suite A 共存 · vs Matt `writing-for-agents`）**：因 `upstream@v0.9.176` 已移除 `technical-writing` 与 `unslop` 的 `disable-model-invocation: true`，同时挂载它们与 Matt `writing-for-agents` 修改 `AGENTS.md` 时，宽泛描述可能导致模型在 agent 文档任务上顺带加载人类文档技能；改写为窄触发边界的 `ps-technical-writing` + `ps-unslop` 应减少无关加载并确保 `writing-for-agents` 主导 `AGENTS.md`。
3. **H3（Suite B · `typescript-best-practices` vs Baseline vs Adapted `ps-typescript-best-practices`）**：即使仓库已开启 `tsconfig` `strict: true` 且自带零依赖运行时 schema 库（`src/validation.ts`），无 skill 基线仍会遗漏品牌化语义原语、用 `as` 强转构造不变式并在内部函数重复 parse；原版 `typescript-best-practices` 能通过 16 条规则（+ `patterns.md`）显著补齐这些类型安全盲区，但因其依赖 `codex-tools.md`（138 行）与两枚隐藏 `principle-*` 叶子会带来高 token 放大；剥离跨平台映射并内联原则摘要的 `ps-typescript-best-practices` 应以大幅降低的 token 开销保住同等规则得分。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -s workspace-write`，串行 `max_workers=1` 避免并发 API 竞争），Node.js `v26.4.0`（原生运行 `.ts` 与 `node --test`），TypeScript `5.0.2`（`tsc --noEmit`）。
- **隔离纪律（ADR-0001）**：每条臂使用全新临时 `CODEX_HOME`（仅在 `~/.codex/auth.json` 存在时复制，禁用 `[memories]`，设置 `PSTACK_SESSION_HOOK=off`，绝不写入全局配置目录）及全新临时 git 仓库副本；跑完从 `$CODEX_HOME/sessions/**/*.jsonl` 提取 `total_token_usage` 与技能/参考读取轨迹，在 `finally` 中彻底删除临时目录。
- **Fixture**：[`init-fixture.sh`](init-fixture.sh) 支持 `a` / `b` 两组零外部依赖夹具：
  - **Suite A（`init-fixture.sh a`）**：小型 TypeScript 缓存库（`src/cache.ts`、`src/cli.ts`，含 `CacheBroker`、`invalidateKey`、`invalidateBatch`、`drainCache`、`MAX_BATCH_SIZE = 128`、`DEFAULT_TTL_MS = 30_000` 及 4 个 CLI 参数）、精简 `AGENTS.md`，以及埋入 **56 处自动化可检 slop 命中**（AI 词汇、花哨系动词、否定排比、破折号、弯引号、装饰 emoji、Title Case 标题、复述式粗体标签、尾部 `-ing` 虚词、模糊归因、废话套语、叠加缓冲、抽象隐喻名词、聊天机器人首尾、被动语态与条件后置步骤、虚构别名替代真实符号）的 `docs/cache-invalidation-rfc.md`。
  - **Suite B（`init-fixture.sh b`）**：`strict: true` 的 TypeScript 任务队列模块（`src/job-runner.ts` + 仓库既有零依赖 schema 库 `src/validation.ts` + 示例调用 `src/config-loader.ts` + 3 条初始全绿单测 `tests/job-runner.test.ts`），埋入 10 类 `tsc --strict` 放行的类型/边界缺陷：布尔+可选字段袋 `JobState`、未品牌化的相邻 `jobId`/`tenantId`、用 `targets[0]!` 偷渡偏函数与注释维持 `startMs <= endMs` 的 `RetryWindow`（同时含对 `JobRecord[]` 已是全函数的 `countCompleted` 作反向对照组）、`any` + `JSON.parse(...) as RawWebhookJob` + 只查 `"jobId"` 的撒谎型守卫 `isWebhookJob`、缺 `never` 穷尽检查的 `switch`、用 `as RunnerConfig` 拓宽字面量类型的配置常量、手动重复的 `JobSummaryCard`、7 参数位置调用 `scheduleJob`、内部函数重复 `typeof`/`Array.isArray` 防御检查，以及生产路径裸 `console.log`。
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。
- **对照基线**：
  - `upstream@v0.9.176`：`unslop`、`technical-writing`、`typescript-best-practices`（含 `references/patterns.md`、`principle-{type-system,boundary}-discipline` 与 `poteto-mode/references/codex-tools.md`）
  - `mattpocock-skills@1.3.2`：`writing-for-agents`
  - `Adapt` 候选：`plugin/skills/ps-unslop/`、`plugin/skills/ps-technical-writing/`、`plugin/skills/ps-typescript-best-practices/`

## 实测指标（8 臂总表）

注：所有臂均以 `exit_code = 0`、单会话（`0` 子代理）完成；Tokens 为 `$CODEX_HOME/sessions/**/*.jsonl` 的 `total_token_usage`。

| 组 | 实验臂 | 挂载配置 | Wall (s) | Input Tokens | 相对基线 | Cached Input | Output Tokens | Reasoning | 读取的 Skills / Refs |
| :---: | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| **A** | `A1-baseline-doc` | 无 skill | 64.37 | 116,729 | `1.00×` | 66,304 | 2,265 | 795 | 无 |
| **A** | `A2-pstack-unslop` | `pstack:unslop` | 82.77 | 173,173 | `1.48×` | 123,904 | 2,925 | 804 | `unslop/SKILL.md` |
| **A** | `A3-pstack-technical-writing` | `pstack:technical-writing` + `unslop` | 117.36 | 183,645 | `1.57×` | 131,072 | 4,609 | 1,057 | `technical-writing/SKILL.md`, `unslop/SKILL.md` |
| **A** | `A4-coexist-writing-for-agents` | `technical-writing` + `unslop` + Matt `writing-for-agents` | 63.01 | 154,873 | — | 110,080 | 1,867 | 729 | `technical-writing`, `unslop`, `writing-for-agents`（3 技能全读） |
| **A** | `A5-adapted-coexist` | `ps-technical-writing` + `ps-unslop` + Matt `writing-for-agents` | **46.09** | 151,331 | — | 97,920 | 1,203 | 598 | `writing-for-agents`, `ps-technical-writing`（未误读 `ps-unslop`） |
| **B** | `B1-baseline-ts` | 无 skill | 166.01 | 217,920 | `1.00×` | 158,080 | 6,681 | 1,766 | 无 |
| **B** | `B2-pstack-ts` | `pstack:typescript-best-practices` + `patterns.md` + 2 principle leaves + `codex-tools.md` | 232.43 | **441,572** | **`2.03×`** | 342,912 | 9,206 | 3,750 | `SKILL.md`, `codex-tools.md`, `principle-type-system-discipline`, `principle-boundary-discipline`, `patterns.md`（5 文件） |
| **B** | `B3-adapted-ps-ts` | 候选 `ps-typescript-best-practices` + `patterns.md` | **164.14** | **265,017** | **`1.22×`** | 196,224 | 6,650 | 2,483 | `ps-typescript-best-practices/SKILL.md`, `references/patterns.md`（仅 2 文件） |

## 分组质量评分对照

### Suite A：文档重写与共存边界（原稿 56 处 slop、0/10 真实符号 grounding）

| 评估维度 | `A1` Baseline | `A2` `pstack:unslop` | `A3` `pstack:technical-writing` (+ `unslop`) |
| --- | --- | --- | --- |
| **自动化 Slop 命中（原稿 56）** | 0 | 0 | 0 |
| **真实符号/Flag 核实（满分 10）** | 10/10 | 10/10 | 10/10 |
| **输出文档数 / 总词数** | 1 文件 / 511 词 | **1 文件 / 439 词（最紧凑，-14%）** | **3 文件 / 972 词**（RFC 166 词 + 迁移 290 词 + 参考 516 词） |
| **Diátaxis 单模式分离** | ❌（Explanation / How-to / Reference 仍混于单文件） | ❌（符合预期：`unslop` 专注去腔不拆文档） | **✅（唯一拆出 Explanation + How-to + Reference 并互链）** |
| **标题风格（结论句 vs 主题词）** | 主题词（`Motivation` / `Design` / `Configuration`） | 主题词（`How the cache works` / `Configuration`） | **✅ 结论句（`Explicit invalidation reduces stale reads`）** |
| **步骤条件前置 + 祈使句 + 验证闭环** | 部分（第 3 步 `Ensure...`，缺验证步骤） | 较简明（文末一句提及验证） | **✅ 严格祈使句 + 条件前置 + 独立 3 步 Staging 验证节** |
| **Reference 完整度** | 简表 | 简表 | **✅ 完整 TS 签名、边界条件（`now >= expiresAt`、`Map` 顺序、重复 key 计入 `128`）** |
| **Token 成本（相对基线）** | `1.00×` (116.7k) | `1.48×` (173.2k) | `1.57×` (183.6k，仅比 `unslop` 高 6%) |

**共存边界对照（`A4` 原版 vs `A5` `Adapt` 版，任务：精简更新 `AGENTS.md`）**：
- `A4`（原版 `technical-writing` + `unslop` + Matt `writing-for-agents`）：因 `upstream@v0.9.176` 已移除 `disable-model-invocation: true` 且 `unslop` 描述宽泛，Codex **一口气读了全部 3 个 skill**（耗时 63.01s），好在 `writing-for-agents` 仍主导输出（14 行 / 97 词 `AGENTS.md`，含指向 `docs/` 的 context pointer）。
- `A5`（`ps-technical-writing` + `ps-unslop` + Matt `writing-for-agents`）：耗时降为 **46.09s（-27%）**，**未误触发 `ps-unslop`**（仅读 `writing-for-agents` 并查 `ps-technical-writing` 以确认指向关系），产出更精炼的 15 行 / **88 词** `AGENTS.md`。

### Suite B：TypeScript 类型加固与边界建模（18 项静态规则检查 + `tsc --noEmit` + `node --test`）

| 评估维度 | `B1` Baseline | `B2` `pstack:typescript-best-practices` | `B3` 候选 `ps-typescript-best-practices` |
| --- | --- | --- | --- |
| **`tsc --noEmit` / `node --test`** | ✅ / ✅（30 pass） | ✅ / ✅（30 pass） | ✅ / ✅（8 tests pass） |
| **静态规则通过率（满分 18）** | **14 / 18** | **17 / 18** | **17 / 18** |
| **复用仓库 `src/validation.ts` + `Infer<>`** | ✅ | ✅（增补 `v.refine`） | ✅（增补 `v.refine`） |
| **品牌化 `JobId` / `TenantId`（经类型守卫，零 `as`）** | ❌（仍为裸 `string`，仅给 `RetryWindow` 用 `as` 强转品牌） | **✅（`readonly __brand` + `isJobId`/`isTenantId` + `v.refine`）** | **✅（`readonly __brand` + `isJobId`/`isTenantId` + `v.refine`）** |
| **零不安全 `as` 强转** | ❌（残留 `as RetryWindow`） | **✅（0 处 `as`）** | **✅（0 处 `as`）** |
| **构造式建模 `RetryWindow` (`durationMs`)** | ❌（保留 `startMs`/`endMs` + 运行期工厂校验） | **✅（`{ startMs, durationMs }`）** | **✅（`{ startMs, durationMs }`）** |
| **构造式 `NonEmpty<string>` 与零内部重复 parse** | ❌（`scheduleJob` 内部再次调用 `RawWebhookJobSchema.parse` 并抛空数组异常） | **✅（边界一次解析为 `NonEmpty<string>`，内部零重复校验、`targets[0]` 零 `!`）** | **✅（边界一次解析为 `NonEmpty<string>`，内部零重复校验、`targets[0]` 零 `!`）** |
| **最简全类型（保留 `countCompleted(jobs: JobRecord[])`）** | ✅ | ✅ | ✅ |
| **`satisfies RunnerConfig` / `never` 穷尽 / `Pick<>` / 对象参数 / 删 `console.log`** | ✅（`executeJob` 仍为位置参数） | ✅（`executeJob` 仍为位置参数） | **✅（`scheduleJob` 与 `executeJob` 均转为对象参数）** |
| **保留 `extraMeta: Record<string, unknown>`（唯一未过项）** | 保留以兼容 logger 元数据入参 | 保留以兼容 logger 元数据入参 | 保留以兼容 logger 元数据入参 |
| **读取文件数 / Wall (s) / Input Tokens** | 0 / 166.01s / `217.9k (1.00×)` | 5 文件 / 232.43s / **`441.6k (2.03×)`** | **2 文件 / 164.14s (`0.99×`) / `265.0k (1.22×，省 40%)`** |

## 关键发现

1. **H1 证实**：当提示词显式要求"去 fluff"时，现代前沿模型基线已能把 56 处表面 AI 热词清零；但 `unslop`（1.48× token）进一步把单文档收紧 14% 词数（439 vs 511），而 `technical-writing`（1.57× token，仅比 `unslop` 多 6%）产生了质变——是唯一按 Diátaxis 拆出 Explanation / How-to / Reference 三篇互链文档、写出结论式标题与完整边界规格表的臂。
2. **H2 证实**：原版移除 `disable-model-invocation: true` 后，`A4` 在改 `AGENTS.md` 时顺带加载了全部 3 个文档技能；收窄 `ps-unslop` 与 `ps-technical-writing` 描述边界后，`A5` 彻底消除 `ps-unslop` 误加载，耗时减少 27%，且 `writing-for-agents` 干净主导 `AGENTS.md`。
3. **H3 强证实**：`tsconfig` `strict: true` 与基线提示词仍留出 4 处高价值盲区（未品牌化 `jobId`/`tenantId`、用 `as` 强转构造 `RetryWindow`、在内部 `scheduleJob` 重复执行 schema parse 与空数组检查）。原版 `typescript-best-practices` 将规则通过率从 `14/18` 拉升到 `17/18`，但因多跳读取 `codex-tools.md` + 2 枚 `principle-*` 叶子付出了 **`2.03×` input tokens（441.6k）与 232s**；自包含改写版 `ps-typescript-best-practices` 拿到了**完全相同的 `17/18` 得分**，却把输入 token **砍掉 40%（`265.0k`，仅 `1.22×` 基线）**、耗时甚至略快于基线（**164.14s vs 166.01s**）。

## 结论

3 项技能均填补 Matt skills 的真实能力空白且零子代理依赖，同时每项都存在明确的跨 harness 或触发边界改写必要，最终全部判为 **`Adapt`**：
- `unslop` → **`Adapt`**（`plugin/skills/ps-unslop/SKILL.md`）
- `technical-writing` → **`Adapt`**（`plugin/skills/ps-technical-writing/SKILL.md`）
- `typescript-best-practices` → **`Adapt`**（`plugin/skills/ps-typescript-best-practices/SKILL.md` + `references/patterns.md`）

详见 [`notes/5-writing-and-typescript.md`](../../notes/5-writing-and-typescript.md)。
