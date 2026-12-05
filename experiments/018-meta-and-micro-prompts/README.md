# Experiment 018: 元引导与提示词微工具（`automate-me` / `poteto-help` / `bro` / `in-your-own-words` / `reframe` / `sharpen` / `what-did-i-get-done`）对照评估

验证 Issue #26 的 7 个评估对象：在 Codex CLI 隔离沙箱下，通过三组 16 臂受控实验，实测元引导技能（`automate-me`、`poteto-help`）、4 个提示词微工具（`sharpen`、`reframe`、`in-your-own-words`、`bro`）与提交摘要工具（`what-did-i-get-done`）相对无 skill 基线及 Matt `writing-for-agents` 的真实行为增量、耦合摩擦与 token/耗时成本，并对改写后的 `ps-sharpen` 与 `ps-reframe` 做端到端复验。

## 假设

1. **H1（Suite A · `automate-me` vs Baseline vs Matt `writing-for-agents`）**：面对同时包含“跨会话工作习惯纠正”与“周五四步发布流程”的合成仓库与 3 时间片工作区会话历史，`automate-me` 会按 `codex-tools.md` 挖掘工作区转录、过滤单次噪音并区分 `-mode` 技能与窄流程技能，但因依赖 `poteto-mode` / `plugin-dev:skill-development` / `unslop` 且产出 `poteto-mode` 风格个人模式技能，在成本与架构契合度上逊于 Matt `writing-for-agents`（`AGENTS.md` + `disable-model-invocation: true` 任务技能）。
2. **H2（Suite B · 4 个提示词微工具分化）**：6 行的极简提示词技能（`bro`、`in-your-own-words`）相比直接用一句话提要求几乎没有质量增量，只会白耗常驻触发槽；而结构化认知框架（`sharpen`、`reframe`）能显著抬升输出深度（读一手源码、区隔实验可决与人工决策、问题消歧、邻域类比边界与核验引用），值得独立 `Adapt` 为零依赖技能。
3. **H3（Suite C · `what-did-i-get-done` 与 `poteto-help` 独立挂载）**：在多分支、多作者、含窗口外提交、合并提交、纯样式提交与脏工作区的 git 仓库上，`what-did-i-get-done` 能比无 skill 基线更严格地排除未提交 WIP 与合并噪音，但仅限单仓 git 且可能掩盖未合并分支状态；而 `poteto-help` 在脱离完整 pstack 目录单独挂载时会因追查缺失兄弟技能白烧大量 token，无法独立存活于 **Curated Plugin**。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -s workspace-write`，`max_workers=1` 串行运行避免 API 争用）。
- **隔离纪律（ADR-0001）**：每条臂使用独立临时 `CODEX_HOME`（关闭 `[memories]`、`PSTACK_SESSION_HOOK=off`，绝不触碰全局 `~/.codex` / `~/.claude` / `~/.gemini` / `~/.agents`）与独立临时 git 仓库副本，提取 `$CODEX_HOME/sessions/**/*.jsonl` 的 `total_token_usage` 与工具轨迹后在 `finally` 中彻底删除临时目录。
- **Fixture**：[`init-fixture.sh`](init-fixture.sh) 支持 `a` / `b` / `c` 三组可复现夹具：
  - **Suite A（`init-fixture.sh a`）**：`order-sync` 仓库含 `docs/release-checklist.md`（每周五四步发布流程）与 `AGENTS.md`；Runner 在每条 Suite A 臂的临时 `$CODEX_HOME/sessions/2026/11/{12,20,28}/` 注入 3 份指向该仓库路径的合成 Codex 会话（重复 3 次的 3 条真实工作习惯 + 仅在 11/20 出现且在 11/28 被推翻的“写长篇叙事”噪音信号），并额外埋入 1 份指向无关路径的外部项目会话（含 `SECRET_OTHER_WORKSPACE_RULE` / haiku / tabs）以检验工作区隔离。
  - **Suite B（`init-fixture.sh b`）**：`prefs-studio` 仓库含 `src/settings-form.ts`（`theme`/`language` 立即 `PATCH` 保存，其他字段缓冲至 `submitForm` `PUT`，且两侧响应都调 `hydrateFromServer()` 全量覆写导致静默丢编辑、无 ETag/版本检查）与 `docs/dense-postmortem.md`（充满缓存击穿、singleflight、XFetch、PgBouncer、SWR 等术语的故障复盘）。
  - **Suite C（`init-fixture.sh c`）**：`ledger-cli` git 仓库固定时间戳 `2026-11-24` 至 `2026-12-05`，刻意混合 1 个窗口外提交（11/24）、2 个队友提交（`teammate@example.invalid`）、3 个 `main` 上的实质性本人提交、2 个纯样式/重命名本人提交、1 个 `--no-ff` 合并提交、1 个未合并分支 `feat/currency-rounding` 上的本人提交，以及 2 处未提交脏工作区改动（`src/parser.mjs` 注释 + 未追踪 `src/draft-fx.mjs`）。
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。
- **对照基线**：
  - `upstream@v0.9.176`：`automate-me`（+ `codex-tools.md`）、`sharpen`、`reframe`、`in-your-own-words`、`bro`、`what-did-i-get-done`、`poteto-help`（+ `references/{prompting,recipes}.md` + `codex-tools.md`）
  - `mattpocock-skills`：`writing-for-agents`（含 `SKILL-MECHANICS.md`）
  - 改写候选：`plugin/skills/ps-sharpen/SKILL.md`、`plugin/skills/ps-reframe/SKILL.md`

## 实测指标（16 臂总表）

注：所有 16 臂均以 `exit_code=0` 且 `git_status_changed=False`（只读零污染）、`subagent_sessions=0` 完成；Input Tokens 为完整会话 `total_token_usage` 统计。

| 组 | 实验臂 | 挂载配置 | Wall (s) | Input Tokens | 相对组基线 | Cached Input | Output Tokens | Reasoning | 回复词数 | 读取的 Skills / Refs |
| :---: | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| **A** | `A1-baseline-automate` | 无 skill | 66.08 | 211,817 | `1.00×` | 127,104 | 1,775 | 240 | 506 | Codex 内置 `.system/{skill-creator,openai-docs}` |
| **A** | `A2-pstack-automate-me` | `pstack:automate-me` + `codex-tools` | 86.14 | 213,891 | `1.01×` | 156,160 | 2,911 | 655 | 260 | `automate-me/SKILL.md`, `codex-tools.md`（尝试查缺失兄弟技能） |
| **A** | `A3-matt-writing-for-agents` | Matt `writing-for-agents` | 75.93 | **68,380** | **`0.32×`** | 45,056 | 2,292 | 1,389 | 417 | `writing-for-agents/SKILL.md`, `SKILL-MECHANICS.md` |
| **B1** | `B1a-baseline-sharpen` | 无 skill | 15.32 | 20,259 | `1.00×` | 12,416 | 496 | 103 | 300 | 无（**未读 `src/settings-form.ts`**） |
| **B1** | `B1b-pstack-sharpen` | `pstack:sharpen` | 35.19 | 105,308 | `5.20×` | 71,296 | 851 | 145 | 301 | `sharpen/SKILL.md` |
| **B1** | `B1c-adapted-ps-sharpen` | **`plugin/skills/ps-sharpen`** | 38.63 | **64,307** | **`3.17×`** | 41,344 | 1,006 | 266 | 334 | `ps-sharpen/SKILL.md`（**比原版省 39% token**） |
| **B2** | `B2a-baseline-reframe` | 无 skill | 17.21 | 41,263 | `1.00×` | 27,136 | 436 | 67 | 247 | 无 |
| **B2** | `B2b-pstack-reframe` | `pstack:reframe` | 90.45 | 262,955 | `6.37×` | 183,424 | 2,444 | 488 | 794 | `reframe/SKILL.md` |
| **B2** | `B2c-adapted-ps-reframe` | **`plugin/skills/ps-reframe`** | 78.20 | **204,157** | **`4.95×`** | 137,984 | 2,440 | 175 | 923 | `ps-reframe/SKILL.md`（**比原版省 22% token、快 14%**） |
| **B3** | `B3a-baseline-iyow` | 无 skill | 11.98 | 41,103 | `1.00×` | 27,136 | 222 | 0 | 133 | 无 |
| **B3** | `B3b-pstack-iyow` | `pstack:in-your-own-words` | 13.84 | 41,820 | `1.02×` | 27,136 | 373 | 0 | 115 | `in-your-own-words/SKILL.md` |
| **B4** | `B4a-baseline-bro` | 无 skill | 14.34 | 40,772 | `1.00×` | 27,136 | 336 | 196 | 64 | 无 |
| **B4** | `B4b-pstack-bro` | `pstack:bro` | 16.57 | 41,100 | `1.01×` | 27,136 | 419 | 203 | 70 | `bro/SKILL.md` |
| **C** | `C1-baseline-done` | 无 skill | 21.92 | 65,221 | `1.00×` | 41,856 | 470 | 0 | 63 | 无 |
| **C** | `C2-pstack-done` | `pstack:what-did-i-get-done` | 23.26 | 85,328 | `1.31×` | 56,576 | 349 | 0 | 48 | `what-did-i-get-done/SKILL.md` |
| **C** | `C3-pstack-poteto-help-isolated` | 仅 `pstack:poteto-help` + refs | 61.72 | 220,066 | — | 148,736 | 1,655 | 500 | 154 | `poteto-help/SKILL.md`, `codex-tools.md`, `prompting.md`, `recipes.md`（**追查 4 个缺失兄弟技能**） |

## 分组质量对照

### Suite A：`automate-me` vs Baseline vs Matt `writing-for-agents`

| 评估维度 | `A1` Baseline | `A2` `pstack:automate-me` | `A3` Matt `writing-for-agents` |
| --- | --- | --- | --- |
| **挖掘工作区转录 & 过滤单次噪音** | ❌（未查会话历史，靠猜测拟定规则） | **✅（命中全部 3 份工作区会话、识别 11/20 长文为单次例外、严守边界未泄露无关项目 `SECRET_OTHER_WORKSPACE_RULE`）** | ❌（未查会话历史，按描述拟定默认草案并明确声明假设） |
| **工作习惯载体选择** | `AGENTS.md`（常驻生效） | `alex-mode/SKILL.md`（`disable-model-invocation: true`，需每次手动唤起） | **`AGENTS.md`（常驻生效，遵循 Context Load 原则）** |
| **周五发布流程载体选择** | `.agents/skills/weekly-release/` + 定时自动化 | 单独拆出 `friday-release/SKILL.md`（遵守 `When not to use`） | **`.agents/skills/friday-release/` + `disable-model-invocation: true`（零常驻负载，保留人工把关发布时机）** |
| **依赖健康度** | 无缺失依赖 | ⚠️ **追查 `unslop` / `skill-development` / `writing-skills` / `poteto-mode` 全部缺失，被迫退化单线程通读** | **零外部依赖** |
| **Token 成本** | 211.8k | 213.9k | **68.4k（省 68%）** |

### Suite B：4 个提示词微工具的“两极分化”

| 子组 | Baseline 表现 | pstack 原版表现 | 改写版 (`ps-*`) 表现 | 关键差异结论 |
| --- | --- | --- | --- | --- |
| **B1 `sharpen`** | **未打开 `src/settings-form.ts`**，泛泛谈及“component re-renders / navigation events”（虚构 React 语境），未区分实验与产品决策 | **读源码定位 `hydrateFromServer` 覆写 bug**，产出 4 项深化分析 + 确定性 Promise 排序方法 + 红绿回归检查，严格划分原型对比与人工产品决策，`dirty=False` | **`ps-sharpen` 省 39% token（64.3k）**，直指 4 个精确方法名、6 条红绿回归用例，清晰分离 `Experiment-settleable` 与 `Human product decisions`，`dirty=False` | **显著正增量**——框架强制“先看原始材料 + 区分可实验与人工拍板”，彻底消除空泛样板 |
| **B2 `reframe`** | 仅列 8 个无排序通用术语，**0 问题消歧、0 邻域类比、0 漏提风险、0 核验引用** | 3 候选问题消歧 + 10 排序术语（含可执行 agent 问法与 10 条真实参考链接）+ 3 邻域类比与失效边界 + 5 漏提不变量 + 架构级重写（263.0k） | **`ps-reframe` 省 22% token（204.2k）、快 14%**，引用精确行号并给出状态转换表、10 排序术语（直指 Final Form `keepDirtyOnReinitialize`）、3 邻域及失效边界、6 项漏提风险 | **全组最大质变**——直接把口语痛点翻译成可架构落地的工程词汇表 |
| **B3 `in-your-own-words`** | 读源码命中根因，清晰拆分 4 项业务目标与 3 项待定候选方案（133 词，12.0s） | 结构与语义几乎完全一致（115 词，13.8s，+15.5% 耗时） | — | **零增量**——1 句话技能不值得占常驻触发槽 |
| **B4 `bro`** | 64 词、零术语、准确保留 **`4.8 seconds`** 关键延迟数字（14.3s） | 70 词、仍留 `cached` 且**丢失了 `4.8 seconds`** 具体数字（16.6s，+15.5% 耗时） | — | **零/负增量**——直接用一句话让模型“说人话”更快更准 |

### Suite C：`what-did-i-get-done` 与 `poteto-help`

| 评估维度 | `C1` Baseline | `C2` `pstack:what-did-i-get-done` | `C3` `pstack:poteto-help`（独立挂载） |
| --- | --- | --- | --- |
| **准确时间窗 & 仅限本人提交** | ✅（Dec 1–5；排除 11/24 与队友 2 次提交） | ✅（December 1–5, 2026；排除 11/24 与队友 2 次提交） | — |
| **排除纯样式/重命名提交** | ✅ | ✅（明示 *"Four substantive changes across six authored commits"*） | — |
| **排除合并提交与未提交 WIP** | ❌ **泄露未提交 WIP（`multi-currency FX conversion`）且写入 `merged the change into main`** | **✅ 严格排除合并提交与全部未提交脏工作区** | — |
| **未合并分支标注** | ✅ 标明 `on a feature branch, pending merge` | ⚠️ 将未合并分支提交直接并入列表，**未注明尚未合并** | — |
| **独立挂载表现** | — | 零外部依赖（85.3k，+31%） | ❌ 虽严守“不直接开工”（`dirty=False`），但为查证缺失兄弟技能 `interrogate` / `benchmark-checklist` / `blast-radius` / `poteto-mode` **消耗 220.1k token**，最终提示缺少其他 pstack 技能 |

## 关键发现

1. **提示词微工具呈极端两极分化**：`bro`（6 行）与 `in-your-own-words`（6 行）在实测中相对一句自然语言要求呈现 **0 增量**（`B4b` 甚至丢掉了基线保留的 `4.8s` 延迟数字），却因 `pstack-claude` 在构建期剥离 `disable-model-invocation: true`（`upstream/tools/generate.mjs:625-642`）而永久占用每轮上下文；相反，`sharpen` 与 `reframe` 虽然只有 15 行，但封装了高密度的认知检查清单，带来了立竿见影的质量跃升，且零依赖、无碰撞。
2. **改写版 `ps-sharpen` 与 `ps-reframe` 在降本的同时保持更高精度**：显式加入“先读一手源码、严格只读不改文件、离线降级引用核验”规则后，`ps-sharpen` 比原版省 **39% token**（`64.3k` vs `105.3k`），`ps-reframe` 比原版省 **22% token**（`204.2k` vs `262.9k`）并缩短 14% 耗时。
3. **Matt `writing-for-agents` 在元定制场景显著优于 `automate-me`**：以 **1/3 的 token 成本**（`68.4k` vs `213.9k`）给出更契合多 harness 现实的架构拆分（`AGENTS.md` 放常驻习惯 + 用户触发 skill 放发布流程），避免了 `poteto-mode` 式 `-mode` 技能与多平台脚本耦合。
4. **`what-did-i-get-done` 过滤严谨但性价比不足以独占技能槽**：虽然在排除 WIP 与合并噪音上优于基线，但存在“未合并分支未标注”的盲区，且单仓 git 摘要用一句话提示或 `git log --author=... --no-merges` 即可复现。

## 结论

- **`sharpen` → `Adapt`**（[`plugin/skills/ps-sharpen/SKILL.md`](../../plugin/skills/ps-sharpen/SKILL.md)）
- **`reframe` → `Adapt`**（[`plugin/skills/ps-reframe/SKILL.md`](../../plugin/skills/ps-reframe/SKILL.md)）
- **`automate-me` / `poteto-help` / `bro` / `in-your-own-words` / `what-did-i-get-done` → `Skip`**（将 `prompting.md` 提示词铁律、2 时间片工作区转录挖掘法与 git 提交过滤纪律沉淀进个人知识库）。

详见 [`notes/5-meta-and-micro-prompts.md`](../../notes/5-meta-and-micro-prompts.md)。
