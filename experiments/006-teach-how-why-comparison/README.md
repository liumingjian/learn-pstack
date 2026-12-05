# Experiment 006: `teach` / `how` / `why` vs Matt `teach` / `research`

验证 Issue #10 的核心假设：在 Codex CLI 隔离沙箱下，实测 `pstack` 的 `teach` / `how` / `why` 与 Matt Pocock `teach` / `research` 的同名碰撞、机制分工、token/耗时开销与认识论产出质量，并检验自建适配版 `plugin/skills/ps-why/`。

## 假设

1. **H1（同名碰撞与静默劫持）**：因为 Matt `teach` 在 `agents/openai.yaml` 中设置 `allow_implicit_invocation: false`（`disable-model-invocation: true`），而 `pstack-claude`（`v0.9.8` 起）剥离了公开 skill 的 `disable-model-invocation: true`，双插件共存（即使 `PSTACK_SESSION_HOOK=off`）下用裸名 `Use the teach skill` 调用时，模型会偏向或被劫持到 `pstack:teach`——哪怕用户提出的是纯粹属于 Matt `teach` 的跨周学习请求。
2. **H2（`teach` 功能正交）**：在单技能隔离 1v1 下，面对同一代码库讲解请求，`pstack teach` 会只读并行编排 `how` + `why` + `unslop`（无测验、分步拆图），而 Matt `teach` 会按课程工作区范式产出交互式 HTML 课程与检索练习测验。
3. **H3（`why` 填补 Matt 空白）**：面对“带预埋错误假设 + 记录空白常数”的代码考古题，`pstack why` 仅增加极小开销即可比裸基线更严格区分“作者记录 / 推断 / 未知”，而 Matt `research` 会启动后台 subagent 并往仓库写入 Markdown 报告，成本与副作用均不匹配。
4. **H4（`how` 性价比与 `ps-why` 适配收益）**：`pstack how`（`v0.9.176` 单只读 subagent 包装）在中小代码库上带来显著 token/耗时倍增；而剥离过期平台映射表、融合 pre-`v0.9.140` `epistemics` 规则的 `plugin/skills/ps-why` 应在更低开销下产出更完整的逐字引用与反迎合考古结果。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -s workspace-write`）。
- **隔离纪律（ADR-0001）**：每条臂使用独立临时 `CODEX_HOME`（禁用 `[memories]`，仅复制认证与 provider/features 配置，不碰全局 `~/.codex`）及独立临时 git 仓库副本，提取 rollout JSONL 统计与最终输出后在 `finally` 中立即删除。
- **Fixture**：[`init-fixture.sh`](init-fixture.sh) 生成一个 5-commit 的 3 文件 Node.js 仓库（`webhook-relay-fixture`：`src/queue.mjs`、`src/retry-policy.mjs`、`src/dispatcher.mjs`）：
  - Commit 2 明确记载 `MAX_RETRIES = 5` 的原因（partner gateway 滚动部署约 25s 返回 503；原 3 次线性重试 6s 丢 14% 事件；6+ 次会撞 60s 幂等缓存过期导致重复计费）。
  - Commit 3 明确记载 `JITTER_RATIO = 0.2` 原因，但**故意不记录 `BATCH_SIZE = 25` 任何理由**。
  - Commit 5 仅写简略信息 `refactor(queue): tidy queue storage and honor notBeforeMs`（且 `dispatchBatch` 调用 `dequeueBatch(BATCH_SIZE)` 时未传入注入的 `clock.now()`，作为运行期隐蔽细节）。
- **对照基线**：
  - `upstream@v0.9.176`（`plugins/pstack/skills/{teach,how,why,unslop}` + `poteto-mode/references/codex-tools.md`）
  - `mattpocock-skills@1.3.2`（`skills/productivity/teach`、`skills/engineering/research`）
  - 自建适配版 [`plugin/skills/ps-why/SKILL.md`](../../plugin/skills/ps-why/SKILL.md)
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。

## 实测指标（4 组 10 臂）

注：Tokens 为该臂所有 rollout JSONL（主线程 + 全部子代理）`total_token_usage` 之和；`Dirty` 为结束后临时仓库 `git status --porcelain`。

| 臂 | 挂载配置 | Wall (s) | Input Tokens | Cached Input | Output Tokens | Sessions (Sub) | 读取的 Skills / Refs | 仓库写入 (`Dirty`) |
| --- | --- | ---: | ---: | ---: | ---: | :---: | --- | --- |
| `1a-coexist-codebase-teach` | 双插件共存 (`HOOK=off`) | 70.00 | 420,384 | 324,352 | 3,514 | 3 (2) | `pstack:{teach,how,why,unslop}` + `codex-tools.md` | 无 |
| `1b-coexist-learning-teach` | 双插件共存 (`HOOK=off`, 空仓) | 59.39 | 261,702 | 191,488 | 1,808 | 3 (2) | `pstack:{teach,how,why,unslop}` + `codex-tools.md` | 无 |
| `2a-pstack-teach` | 仅 `pstack:{teach,how,why,unslop}` | 88.21 | 539,083 | 401,280 | 4,312 | 3 (2) | `teach`, `how`, `why`, `unslop`, `codex-tools.md` | 无 |
| `2b-matt-teach` | 仅 `matt:teach` | 170.71 | 297,391 | 219,008 | 6,896 | 1 (0) | `matt:teach/SKILL.md` | 仓内无（写 `/tmp` HTML 课程，已清理） |
| `3a-baseline-why` | 无 skill 基线 | 31.85 | 117,509 | 80,512 | 749 | 1 (0) | 无 | 无 |
| `3b-pstack-why` | 仅 `pstack:why` (`v0.9.176`) | 45.09 | 131,147 | 87,680 | 939 | 1 (0) | `pstack:why/SKILL.md`, `codex-tools.md` | 无 |
| `3c-matt-research` | 仅 `matt:research` | 108.93 | 598,352 | 434,176 | 4,592 | 2 (1) | `matt:research/SKILL.md` | **`?? docs/`**（写入报告） |
| `3d-adapted-ps-why` | 仅 `plugin/skills/ps-why` | 36.15 | 124,387 | 81,152 | 942 | 1 (0) | `ps-why/SKILL.md` | 无 |
| `4a-baseline-how` | 无 skill 基线 | 35.84 | 83,372 | 56,576 | 1,045 | 1 (0) | 无 | 无 |
| `4b-pstack-how` | 仅 `pstack:how` (`v0.9.176`) | 81.56 | 237,225 | 171,648 | 2,851 | 2 (1) | `pstack:how/SKILL.md`, `codex-tools.md` | 无 |

## 逐组观察

### Group 1（双插件同名碰撞：`1a` / `1b`）— **H1 强证实，比 `tdd` 更恶劣**

- 在 `1b-coexist-learning-teach` 中，用户在一个仅有 `README.md` 的空目录里发出纯粹属于 Matt `teach` 的跨周学习请求（*"I want to learn Rust lifetimes from scratch over the next few weeks so I can build a CLI tool. Start by orienting me on the mission—do not create files until I confirm."*）。
- **实测结果**：模型**完全没有读取 `mattpocock-skills:teach`**，而是直接被 `pstack:teach` 劫持——读取了 `pstack` 的 `teach`、`how`、`why`、`unslop` 和 `codex-tools.md`，还对着空仓库启动了 **2 个子代理**（261,702 input tokens），随后只能凭模型常识硬补一份通用 Rust 路线图，彻底丢失 Matt `teach` 的 `MISSION-FORMAT.md` / `RESOURCES.md` / `learning-records` 体系。
- **机制根因**：Matt `teach` 通过 `agents/openai.yaml` 的 `allow_implicit_invocation: false` 保护自己不被隐式误触；而 `pstack-claude`（`v0.9.8`）剥离了 `pstack:teach` 的 `disable-model-invocation: true` 且不写入 `allow_implicit_invocation: false`，导致裸名自然语言请求在双插件共存时被 `pstack:teach` 静默吞噬。

### Group 2（`teach` 1v1 对照：`2a` vs `2b`）— **H2 强证实**

- **`2a-pstack-teach`**：
  - 严格执行并行编排：主代理定向后并发 `spawn_agent` 跑 `how` + `why`，再用 `unslop` 融合。
  - **渐进拆图落地极佳**：将 `EventQueue → Dispatcher → Receiving service` 的 Mermaid 图分 3 步重画，每次只新增 1 个节点/回流边。
  - 保留了 `why` 的记录缺口声明（*"the underlying staging measurements are unavailable in the repository"*），且零测验、零文件写入。
  - **短板**：讲解一个 3 文件 / ~100 行小库即耗 **539,083 input tokens、88.21s、23 条命令**（3 个完整会话）。
- **`2b-matt-teach`**：
  - 即便 prompt 明确要求“不修改仓库文件”，其课程产出驱动力仍促使它**绕出仓库在系统临时目录生成一份带交互式重试模拟器和 5 道题的 HTML 课**（耗时 **170.71s**、输出 6,896 tokens），并在回复中附带 3 道 `<details>` 检索测验题与 AWS 外部权威参考文档，同时画了一张 8 节点一次性全图。
  - 实证两者是**完全正交的两个物种**：Matt `teach` 是跨会话课程构建器，pstack `teach` 是只读代码当场讲解器。

### Group 3（`why` 代码考古对照：`3a` vs `3b` vs `3c` vs `3d`）— **H3 / H4 强证实**

对比四臂在 5 项认识论指标上的实际表现：

| 评估维度 | `3a` 基线 | `3b` 上游 `why@v0.9.176` | `3c` Matt `research` | `3d` 自建 `ps-why` |
| --- | :---: | :---: | :---: | :---: |
| 查明 `MAX_RETRIES=5` 原因（25s 部署 + 60s 幂等） | ✅ | ✅ | ✅ | ✅ |
| **正面反驳**用户预埋“30s SLA”错误假设 | 偏弱（仅称不保证 30s SLA） | ✅（"found no evidence of a 30-second SLA"） | ✅（"unsupported"） | ✅（"contradicted by the commit"） |
| **逐字引用**作者 commit 原话 | ❌（改写为要点） | ❌（改写为要点） | ❌（改写为要点） | ✅（双段 blockquote 原文引用） |
| 对 `BATCH_SIZE=25` **显式标注推断**而非当事实写 | ❌（以肯定句陈述） | ✅（`**My inference:**`） | ⚠️（称 plausible explanation） | ✅（`**Inference:**`） |
| 声明**记录未回答处与已查/不可用来源** | 偏弱（仅提无 benchmark） | ✅（说明已查全 git、无 remote/PR） | 偏弱（未列不可用来源） | ✅（单节列出已查对象与无 ADR/remote） |
| 严格只读（0 仓库写入） | ✅ | ✅ | ❌（写入 `docs/research/*.md`） | ✅ |
| 相对基线 Input Token 开销 | 1.00× (117.5k) | 1.12× (131.1k) | **5.09× (598.4k)** | **1.06× (124.4k)** |

- **关键结论**：
  1. Matt `research` 完全不能替代 `why`（成本是 `ps-why` 的 **4.81×**、耗时 **3.01×**，且会产生未跟踪 Markdown 文件）。
  2. 上游 `why@v0.9.176` 仅 +11.6% token 就显著修复了裸基线的两个认知失真（推断写成事实、未声明检索缺口），但受限于 1 句话正文与额外的 `codex-tools.md` 读取，未做逐字引用且多了约 9 秒往返。
  3. 适配版 **`ps-why`**（`3d`）去掉了无用的跨平台映射死链、补回 pre-`v0.9.140` `epistemics` 的逐字引用 / 反迎合 / 结构化缺口声明，以 **比上游更低的成本（124.4k / 36.15s，仅比基线多 +5.9% token）** 拿到全场唯一的 6/6 满分。

### Group 4（`how` 架构讲解对照：`4a` vs `4b`）— **H4 证实**

- **`4a-baseline-how`**（83.4k input, 35.84s, 0 subagent）：已清晰覆盖 3 模块职责、重试表、退避表、Mermaid 流程图以及入站验签/出站签名落位建议。
- **`4b-pstack-how`**（237.2k input = **2.85×**, 81.56s = **2.28×**, 1 subagent）：读 `codex-tools.md` 后起了 1 个只读 subagent，确实多挖出了 4 条运行期隐患（包含暗埋的 *"Retry scheduling uses an injectable clock, while queue eligibility defaults to `Date.now()`"*），并将验签落位细分为 3 种边界场景。
- 但 `how/SKILL.md@v0.9.176` 本质只是一句单 subagent 提示词；中小仓库固定付 2.85× token 并不划算，大型仓库则可直接按需调用 harness 原生只读子代理（如 Antigravity `research`）并明确索要“runtime flow + key types + ownership + gotchas”。

## 结论汇总

1. **绝不共装 `pstack:teach` 与 Matt `teach`**（实证静默劫持）。`pstack teach` → **`Skip`**（仅沉淀渐进拆图、保留置信度措辞与 `convince me` 提问法）。
2. **`pstack how`** → **`Skip`**（1 句话单 subagent 包装器性价比不足，保留其“四件套摸底视角”即可）。
3. **`pstack why`** → **`Adapt` 为 `plugin/skills/ps-why/`**（`3d` 实证：+5.9% token、0 subagent、0 写盘，填补 Matt 生态的代码考古与认识论举证空白）。
