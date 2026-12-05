# 4 · 独立技能评估：`blast-radius`（改动外影响面与设计前安全证明）

- **Upstream Snapshot**：`v0.9.176`（`upstream/plugins/pstack/skills/blast-radius/SKILL.md@v0.9.176`、`upstream/tools/forks.json@v0.9.176`、`upstream/tests/skill-rules.test.mjs@v0.9.176`、`upstream/plugins/pstack/skills/poteto-help/SKILL.md@v0.9.176`、`upstream/plugins/pstack/skills/poteto-mode/references/{codex-tools,agy-tools}.md@v0.9.176`）
- **Issue**：#18
- **Reference Source**：Ch [32](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/e23752)（*Check what a change could break and where the diff is weak*，涵盖 `/blast-radius` 与 `/interrogate`）；书中依据 Cursor pstack
- **对照目标**：Matt `code-review@1.3.2`、Matt `diagnosing-bugs@1.3.2`、已毕业的 [`ps-why`](../plugin/skills/ps-why/SKILL.md) 与 [`ps-interrogate`](../plugin/skills/ps-interrogate/SKILL.md)
- **Sandbox Experiment**：[011-blast-radius-evaluation](../experiments/011-blast-radius-evaluation/README.md)（Codex CLI `0.172.0` 隔离沙箱 4 臂对照：Baseline vs `ps-interrogate` vs 上游 `blast-radius` vs 自建 `ps-blast-radius`）
- **Verdict**：**`Adapt`** → 收录为 **Curated Plugin** 第四个毕业技能 [`plugin/skills/ps-blast-radius/SKILL.md`](../plugin/skills/ps-blast-radius/SKILL.md)（单文件、零 `Session Injection`、零 `arena`/`unslop` 外部依赖、严守只读护栏）

## 一句话

`blast-radius` 是 pstack 里极少数**正文仅 49 行、零平台工具映射包袱、设计意图高度凝练**的精品单文件技能。它的立身之本不在“列出直接调用方”（那是 `rg` 一秒钟的活），而在于两件事：**追查 grep 停下的隐蔽耦合**（动态字符串分发、持久化 JSON/DB/缓存、配置/环境变量、跨语言消费者、依赖库源码与执行时序），以及**拒绝自圆其说的口头分析——找出支撑安全性的核心事实，按 1–5 级确定性阶梯跑到真实代码验证（Level 4）**。更关键的是，`pstack-claude` 在 `v0.9.21` 引入的 policy fork 把触发点从“合并前小 diff”前移到了**设计前 brief**（把 *"X 已经处理了 Y"* 当作待证伪假设）。在 [实验 011](../experiments/011-blast-radius-evaluation/README.md) 中，已毕业的 `ps-interrogate` 因“凡未实跑项一律丢弃”的结构性规则直接**漏掉了仓外外部消费者边界**且缺乏 1–5 级确定性标尺，而上游 `blast-radius` 则暴露出额外加载 `unslop`、残留 `arena` 建议、缺显式只读护栏与漏附验证命令的问题。将其去耦合改写为 **`ps-blast-radius`** 后，与 `ps-why`、`ps-interrogate` 及 Matt `code-review` / `diagnosing-bugs` 形成精准正交的闭环，判 **`Adapt`**。

## 设计意图与上游演化

`upstream/plugins/pstack/skills/blast-radius/SKILL.md@v0.9.176` 全文仅 49 行，连 `codex-tools.md` 和 `agy-tools.md` 都不需要为它单独写一行平台映射——核心骨架极其克制：

1. **反 grep 定位**（L12）：*"Listing the callers is not the job. The agent can grep those in a second. The job is the breakage grep won't show you."*
   - 专门盯防符号搜索失效的边界：依赖库源码/锁定版本/本地补丁、异步/卸载时序、API JSON、数据库列、线协议字节、跨语言读取同一数据的脚本、特性开关、三跳下游代码（L34）。
2. **反自嗨写作 + 1–5 级确定性阶梯（"How sure are you"）**（L14–28）：
   - *"A blast-radius writeup that sounds right is worthless. It reads as convincing whether or not it's true."*
   - 要求把改动最关键的 **一两条安全事实（"the one fact it's safe because of"）** 尽量往 5 级阶梯下方推进，并如实报告停在第几级：
     - **Level 1**：口头断言（单独毫无价值）；
     - **Level 2**：指向真实 `file:line` 或依赖源码；
     - **Level 3**：逐步推演失败路径不可达；
     - **Level 4**：写出并执行调用真实代码的小脚本/测试，错了就大声失败；
     - **Level 5**：在运行中的应用里复现验证。
3. **收敛而非铺陈 + 五段式输出**（L33, L39–49）：
   - 拒绝堆砌冗长的“可能会坏”清单；用核心安全事实批量排除风险，并把 **Confirmed Risks**（含概率、后果与 `file:line`）和 **Cleared**（查过且确认安全）分列，最后给出 **Before you merge** 的最小检查脚本。

### 上游关键演化记录（`upstream/` git 历史与 `tools/forks.json`）

- **`v0.9.21` Policy Fork（`c81549e`，`upstream/tools/forks.json@v0.9.176:15-20`）**：
  - `pstack-claude` 明确记录了一条高价值 policy fork：*"Extends the trigger to run before design when a brief asserts something about existing code."*（`upstream/tests/skill-rules.test.mjs@v0.9.176:152-155` 用回归测试钉死 `"a brief that asserts something about existing code"` 防止上游同步丢失）。
  - 这一改动把 `blast-radius` 从单纯的“发布前审查工具”升级为**设计前事实核查闸门**：先盘点消费者并证伪 brief 前提，再动笔做架构设计。
- **`v0.9.140` 独立化瘦身（`e36d113`）**：移除了 Step 1 / Step 4 对 `why` 内部步骤号的耦合，使其成为自包含单文件。
- **`v0.9.167` → `v0.9.176` 的“脚本化尝试与迅速回退”（`c2319e8` #617 → `2ca9094` #624）**：
  - 上游曾在 `#617` 为 `blast-radius` 编写 194 行 `scripts/impact.py` 尝试用静态 Git 历史脚本生成阅读清单，但次日即在 `#624` 连同其余 4 个技能一起**彻底回退**为纯提示词驱动工作流。
  - 这是一条极具启发性的工程反证：静态脚本擅长的是“更花哨的 grep/blame”，而 `blast-radius` 真正的杀手锏是**跨语言/配置/语义契约追踪 + 按需构造并运行真实代码探针**，强行脚本化反而背离核心价值。

## Book Claims 核对表（Ch 32 vs `upstream@v0.9.176` & 实验 011）

- 📖 Book Claim (ch. e23752)：`/blast-radius` 与 `/interrogate` 一样在 frontmatter 中设置了 `disable-model-invocation: true`，绝不由模型自动触发，只能由用户显式点名调用。
  - **⚠️ differs in port** — 依据 `upstream/plugins/pstack/skills/blast-radius/SKILL.md@v0.9.176:1-4` 与 `upstream/CHANGES.md@v0.9.176:1383`（commit `1d791c8` / #10）：`pstack-claude` 移除了全部 12 个命令配对技能的 `disable-model-invocation: true`，`blast-radius/SKILL.md` 仅保留 `name` 与 `description`，允许模型按描述隐式匹配触发。
- 📖 Book Claim (ch. e23752)：`/blast-radius` 未出现在 `/poteto-mode` 的 Non-negotiables、任何 Playbook 步骤或其他技能的步骤中，仅由用户按需显式触发。
  - **✅ confirmed** — 依据 `git grep blast-radius` on `upstream@v0.9.176`：除自身 `SKILL.md`、`poteto-help/SKILL.md:67,98` 导览表、`docs/reference.md:34`、`tools/forks.json:15`、`tests/skill-rules.test.mjs:153` 与 `.muse-plugin/plugin.json:39` 外，确实未被任何 Playbook 或其他技能自动调用。
- 📖 Book Claim (ch. e23752)：`/blast-radius` 的使用场景是合并前面对“看似很小但不够放心的 diff”，检查 diff 之外可能被破坏的地方。
  - **⚠️ differs in port** — 依据 `upstream/tools/forks.json@v0.9.176:15-20` 与 `upstream/plugins/pstack/skills/blast-radius/SKILL.md@v0.9.176:3,8`：`pstack-claude` 保留了“合并前小 diff”场景，但通过 `v0.9.21` policy fork 显式扩展到了**设计前（before design）**——当需求 brief 对既有代码作出断言（如 `"make X public"`、`"X already handles Y"`）时，必须先做消费者普查与实跑核验，再决定设计方案。
- 📖 Book Claim (ch. e23752)：`/blast-radius` 不满足于列出 grep 调用方，而是追踪库源码、执行时序、JSON/DB/线协议与特性开关，收敛到“让改动安全的那一个核心事实”，在 1–5 级确定性阶梯上尽量跑到真实代码验证（Level 4），输出五段式报告（What changed / The one safety fact + 级别 / Risks / Cleared / Before you merge），大范围改动时可调用 `/arena` 多模型并行。
  - **✅ confirmed** — 依据 `upstream/plugins/pstack/skills/blast-radius/SKILL.md@v0.9.176:12-49`：上述机制、5 级阶梯、5 段输出与 Step 6 的 `arena` 建议完全吻合（同时在 Codex/Antigravity 单模型族环境下，Step 6 的 `arena` 跨模型多样性前提不成立，已在 Stage 3 实验 007/008 证伪）。
- 📖 Book Claim (ch. e23752)：`/interrogate` 拷问 **diff 内部**（*"Can actually running this change break it?"*），`/blast-radius` 拷问 **diff 外部**（*"What could this change break?"*）。
  - **✅ confirmed** — 依据 `upstream/plugins/pstack/skills/poteto-help/SKILL.md@v0.9.176:98` 与 [experiments/011-blast-radius-evaluation](../experiments/011-blast-radius-evaluation/README.md)：实验 011 进一步实证了两者不仅是“内外方向”不同，认识论也正交——`ps-interrogate` 因“丢弃一切未实跑项”在面对仓外不可运行消费者时会产生盲区，而 `blast-radius` 的 1–5 级确定性标尺天然兼容“本地实跑（Level 4）+ 仓外未验证边界显式声明”。

## Collision 与职责边界分析

与现有 **Matt skills** 及 **Curated Plugin** 已毕业技能均**无命名 Collision**，职责边界如下：

| 技能 | 介入时机 | 核心问题 | 是否执行代码 | 是否修改仓库 | 与 `ps-blast-radius` 的关系 |
| --- | --- | --- | :---: | :---: | --- |
| **Matt `code-review`** | 有 git diff 后（PR/分支审查） | diff 是否守规范（Standards）且符合规格（Spec）？ | 否（纯静态双轴） | 只读 | **零重叠**：不跑代码、不支持无 diff 设计前检查、不追非 grep 外部/数据耦合 |
| **Matt `diagnosing-bugs`** | 故障发生后（被动排错） | 线上/测试已经坏了，根因是什么、如何修？ | 是（建红灯循环并修复） | **写盘修复 + 加回归测试** | **零重叠**：被动修已坏症状 vs 主动防未发破坏且只读 |
| **`ps-why`**（已毕业） | 改老代码前 / 读历史时 | 这段代码/阈值**为什么**当初写成这样？ | 否（只读 Git/PR/ADR） | 只读 | **上游搭档**：先 `ps-why` 查历史约束，再 `ps-blast-radius` 查改动外影响面 |
| **`ps-interrogate`**（已毕业） | 已有分支/PR diff 合并前 | 实跑这份 diff，能否打穿其**内部**不变量（并发/边界/原子性）？ | 是（实跑对抗，丢弃未跑项） | 只读 | **正交互补**：`ps-interrogate` 攻 diff 内且丢弃不可运行项；`ps-blast-radius` 查 diff 外 / 设计前 brief 并用 1–5 级阶梯保留仓外未验证边界 |
| **`ps-blast-radius`**（本次） | **设计前 brief** 或 **合并前高疑小 diff** | 改这里会打坏**外部**什么隐蔽耦合？核心安全前提实跑成立吗？ | 是（Level 4 实跑核心事实） | 只读 | 补齐“设计前假设核验 + 非 grep 隐蔽影响面 + 1–5 级证据标尺”的唯一空缺位 |

## Sandbox Experiment 摘要（实验 011）

完整实验设计、4 处非 grep 预埋耦合（动态字符串路由 `plugins/router.mjs`、持久化 DLQ `data/dlq-snapshot.json`、双层配置/env 前缀门禁 `webhook-filter.mjs` + `subscriptions.json` + `.env.example`、跨语言 Python 审计脚本 `scripts/filter-audit.py`）、1 条伪安全假设（`signature.mjs` 仅对密钥派生归一化而 HMAC body 仍签原始 `event.type`）与 1 条真实安全排除项（`metrics.mjs`）见 [experiments/011-blast-radius-evaluation/README.md](../experiments/011-blast-radius-evaluation/README.md)。

| 臂 | Wall (s) | Input Tokens | Output Tokens | Subagents | 探针数 | 证伪方式与阶梯 | 仓外未验证边界 | 附最小复现命令 | 脏盘 |
| --- | ---: | ---: | ---: | :---: | :---: | --- | :---: | :---: | :---: |
| `1a-baseline` | **64.42** | **119,551** | **2,320** | 0 | 1 | 内存实跑（DLQ/Python 仅静态）；无阶梯 | ✅ 提及 | ❌ 无 | 无 |
| `1b-ps-interrogate` | 120.26 | 163,332 | 4,987 | 0 | 3 | 全实跑；无阶梯（强套 diff 模板，输出最冗长） | **❌ 遗漏** | ✅ 3 条 | 无 |
| `1c-upstream-blast-radius` | 99.66 | 165,016 | 3,867 | 0 | 3 | 全实跑 + `4/5`（另多读了 `unslop`） | ✅ 提及 | **❌ 省略** | 无 |
| `1d-adapted-ps-blast-radius` | 196.21\* | 221,958\* | 3,841 | 0 | **5** | 全实跑 + **`DISPROVEN (Level 4)`** + 2×2 门禁表 | **✅ 独立小节 3 类** | **✅ 原文重跑核验** | 无 |

\*`1d` 多出的 2 轮源于 1 次 `/tmp` 沙箱拦截后自动切 `$TMPDIR` 重试，以及 1 次发布前原文重跑最小命令核验；其输出长度（3,841）与推理 token（161）均优于 `1b`/`1c`。

关键实证结论：

1. **证伪“已毕业的 `ps-interrogate` 可替代 `blast-radius`”**：`1b` 虽然实跑很硬核，但因为 `ps-interrogate` 的规则是“未实跑即丢弃”，它直接把**仓外 webhook 接收端**这一关键风险吞掉了，而且缺乏 1–5 级确定性阶梯，套在设计前 brief 上也明显更冗长。
2. **暴露上游 `blast-radius` 的 4 处适配必要项**：
   - 正文引用 `unslop`（`1c` 实测触发额外文件读取，脱离整包成死链）与 `arena`（在 Codex/Antigravity 单模型族环境下无效且昂贵）与已 `Skip` 的 `how`；
   - 缺少显式只读/干净工作树护栏（上游只说“写个脚本跑”，未要求放到 `$TMPDIR` 并清理）；
   - 结论词汇只给了 `proven / unproven`，面对设计前 brief 的**错误假设**缺少干脆的 **`DISPROVEN (Level N)`**；
   - 对“必须贴出可复制的最小命令与观测输出”约束偏松，导致 `1c` 实际漏贴了命令原文。
3. **验证 `ps-blast-radius` 交付质量**：`1d` 是唯一同时做到 **开篇 `DISPROVEN (Level 4)` + 4 处非 grep 隐蔽耦合全实跑 + 2×2 双门禁矩阵 + `Cleared` 排除清单 + 独立 `Unverified external boundaries` 小节 + 原文重跑核验的最小复制命令 + 零死链零脏盘** 的臂。

## Verdict：**`Adapt`** → [`plugin/skills/ps-blast-radius/SKILL.md`](../plugin/skills/ps-blast-radius/SKILL.md)

按 ADR-0002 收录进 **Curated Plugin**，命名 `ps-blast-radius`，核心改写点：

1. **零外部依赖、零 Session Injection**：删除 `arena`、`unslop`、`how` 引用与框架特化词（*"Solid versus React"*），单文件自包含；在 `description` 与正文开篇明确与 `ps-why`、`ps-interrogate`、Matt `code-review`、`diagnosing-bugs` 的四方边界。
2. **保留并强化两大灵魂**：完整保留 `pstack-claude` `v0.9.21` 的**设计前 brief 触发**与**1–5 级确定性阶梯（Level 1–5）**，并扩展结论词汇为 **`PROVEN` / `DISPROVEN` / `UNPROVEN`**。
3. **补齐实验 011 暴露的 3 个工程护栏**：
   - 强制将外部/跨仓消费者单列为 **Unverified external boundaries**（修复 `ps-interrogate` 盲区）；
   - 强制只读护栏（不改受追踪文件，临时脚本/副本仅用 `$TMPDIR` 并在回复前确认 `git status` 干净）；
   - 在输出模板中硬性要求附上**可复制的最小验证命令与裁剪后的观测输出**（修复上游 `1c` 漏贴命令的问题）。
