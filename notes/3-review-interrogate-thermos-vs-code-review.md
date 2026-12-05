# 3 · 重叠对照：pstack `interrogate` / `thermos` ↔ Matt `code-review`

- **Upstream Snapshot**：`v0.9.176`（`upstream/plugins/pstack/skills/{interrogate,thermos,thermo-nuclear-review,thermo-nuclear-code-quality-review,arena,in-your-own-words}/SKILL.md`、`agents/thermo-nuclear-*.md`、`skills/poteto-mode/references/{codex-tools,agy-tools}.md`、`plugins/pstack/models.json`、`tools/forks.json`）
- **Matt 对照基线**：`mattpocock-skills` `1.3.2`（`skills/engineering/code-review/{SKILL.md,agents/openai.yaml}`）
- **Issue**：#11
- **Reference Source**：Ch [32](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/e23752)（`/blast-radius` 与 `/interrogate`）、Ch [25-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/2df1db-2)（`/arena` 与 `/swarm` 机制）、Appendix [RGDD](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/58a03b)（五阶段流程中的 `/thermos` 审查位）；书中依据 Cursor pstack
- **实验**：[007-interrogate-thermos-comparison](../experiments/007-interrogate-thermos-comparison/README.md)（Codex CLI `0.172.0` 隔离沙箱 4 臂对照：Matt `code-review` vs 上游 `interrogate` vs 上游 `thermos` vs 自建 `ps-interrogate`）
- **Verdict**：
  - `thermos` → **`Skip`**（保留 Matt `code-review` 作为唯一静态双轴审查技能；吸收 4 条高信号审查视角）
  - `interrogate` → **`Adapt`**（去面板化重写为单文件、零 hook、零模型表的 [`plugin/skills/ps-interrogate/`](../plugin/skills/ps-interrogate/SKILL.md)，作为发布前“实跑对抗加审”与 Matt `code-review` 正交互补）

## 一句话

Matt `code-review` 与 `pstack thermos` 都是**双子代理并行静态审查**，在文档齐备的仓库上缺陷捕获高度重叠，但 `thermos` 付出 +23.5% token / +34.8% 耗时，还背负 201 行超长清单、未落地的 `/tmp/` 分层报告要求及 Antigravity 自定义代理 **4× 配额惩罚**，判 **`Skip`**。而 `pstack interrogate` 的设计灵魂——**不靠嘴说、必须实跑复现来证明改动被破坏**——恰恰击中静态审查（0 复现脚本）的盲区；只是上游原版把这套好机制绑死在 `arena` + 多模型 `pstack-models.md` 面板上，在 Codex/Antigravity 单模型族环境下不仅丧失模型多样性，实验 `1b` 中还因面板协调与槽位失败烧掉 **103.8 万 tokens / 358s** 却只跑出 **1 条**实证发现。将其去面板化、改为单线程实跑驱动的 **`ps-interrogate`** 后，实验 `1d` 以 **19.7 万 tokens（上游的 19%、Matt `code-review` 的 42%）/ 140s** 跑出 **17 个对抗探针、证伪 12 项运行期缺陷**（含 2 项 Matt `code-review` 漏报的并发资金 bug）并干净隔离了结构坏味噪音，判 **`Adapt`** 毕业收录进 `learn-pstack/plugin/`。

## 设计意图、输出格式与模型多样性假设

三者虽然都在 PR/分支合并前把关，但底层认识论、并行结构与假设完全不同：

| 维度 | `pstack interrogate` (`v0.9.176`) | `pstack thermos` (`v0.9.176`) | Matt `code-review` (`1.3.2`) |
| --- | --- | --- | --- |
| **上游来源与许可** | `cursor/plugins/pstack`（(c) Lauren Tan + Michael Denyer，MIT） | `cursor/plugins/thermos`（(c) Cursor，MIT；`v0.9.83` 引入） | `mattpocock/skills` `1.3.2` |
| **核心问题** | *“实际跑这份改动，能把它弄坏吗？”* | *“这份 diff 有无漏网的高危安全/功能回归，或让代码变脏的坏结构？”* | *“这份 diff 是否遵守仓库编码规范（Standards），且忠实实现规格（Spec）？”* |
| **审查手段** | **动态对抗执行**：写并跑失败测试/复现脚本；**主代理重跑确认** | **静态深审**：读 diff + 全文件上下文 + PR 讨论 | **静态双轴审**：读 diff + 规范文档/12 条 Fowler 坏味 + Spec 文档 |
| **并行编排** | 复用 `arena` Phase A(3–4)+B+F：按 `interrogate reviewers` 面板派 N 个 `general-purpose` 独立 worktree 攻手；跳过 C/D/E 保留所有通过复跑的发现 | 并行派 2 个专用子代理：`thermo-nuclear-review-subagent`（50 行安全/正确性/Devex/特性开关泄漏）+ `thermo-nuclear-code-quality-review-subagent`（201 行架构/1k 行红线/意面分支/Code Judo） | 并行派 2 个通用新上下文子代理：Standards（含 12 条 Fowler 坏味，仓库规范优先）+ Spec（缺漏 / 越界蔓延 / 实现错误） |
| **模型多样性假设** | **强依赖跨模型族面板**：`models.json` 默认 `panel`（4 槽位：`opus`、`fable`、`sonnet`、`haiku`），假设不同模型有不同的盲区与攻击思路 | **单强模型即可**：`models.json` 默认 `default`（`opus`），靠**不同职责 rubric** 而非不同模型族制造视角差 | **无模型路由假设**：直接继承宿主当前模型，靠**隔离上下文与正交双轴**避免相互遮蔽 |
| **输出格式与聚合哲学** | 三段式：`Intent`（`in-your-own-words` 重述）+ `Findings`（命令、输出、如何违背意图、发现者列表）+ `Dropped`（各攻手被剔除数及原因）；**显式剔除未实跑项与风格/结构意见** | **合并去重加权**：主代理合并两份结果，双方重叠的发现加权提升；代码质量子技能还要求输出到 `/tmp/<project>-thermo/` 分层摘要 + 详情文件（`forks.json` 移植版新增） | **严禁合并重排**：原样分列 `## Standards`（<400 词）与 `## Spec`（<400 词），末尾一行给出各轴计数与轴内最严重项，防止一轴掩盖另一轴 |
| **工作流落位** | `poteto-mode` Non-negotiables（争议设计）与 Feature Playbook Step 7（合并前） | 独立双审命令；Zenn 书 Appendix RGDD 将其放在 Phase 4（`/poteto-mode` 写码之后、`/create-verification-skill` 之前），用于拦截临时 workaround 固化成“坏示范” | 任意分支/PR/WIP 变更的常规日常主审查 |

### 关键上游分叉记录（`upstream/tools/forks.json`）

- `interrogate/SKILL.md` 本身未被 `pstack-claude` 列入 policy fork，但通过 `poteto-mode` 平台映射链（`codex-tools.md` / `agy-tools.md`）与 `models.json` 完成了跨 runtime 改写（`v0.9.95` 将 reasoning effort 拆成独立字段，`08e8285` 将 Codex `model`/`reasoning_effort` 门控在工具暴露的 schema 之上）。
- `thermos` 存在两处显式 fork：
  1. `plugins/pstack/skills/thermos/SKILL.md`（`port-feature`，`v0.9.115`）：接入 `pstack-models.md` 的 `thermos reviewers` 角色行；
  2. `plugins/pstack/skills/thermo-nuclear-code-quality-review/SKILL.md`（`policy`）：追加 `Report Format` 章节，硬性要求分层写入 `/tmp/<project>-thermo/` 目录（一个 ~200 行摘要 + 多个 `01_<subsystem>.md` 详情文件）。

## Book Claims 核对表（Ch 32 / Ch 25-2 / Appendix RGDD vs `upstream@v0.9.176`）

| Book Claim（出自 Zenn 书，基于 Cursor pstack） | `upstream@v0.9.176` 实证状态 | 证据与差异说明 |
| --- | --- | --- |
| `/interrogate` 带 `disable-model-invocation: true`，绝不由模型隐式触发（Ch 32） | **已分叉（移植版已移除）** | `pstack-claude` 移除全部公开 skill 的该字段，`interrogate/SKILL.md` frontmatter 仅保留 `name` 与 `description`。 |
| `/interrogate` 复用 `/arena` Phase A(3–4) + B + F，跳过 C/D/E，把未提交改动复制到各攻手 worktree，要求以 `general-purpose` 启动而非 `poteto-agent`（Ch 32 / Ch 25-2） | **一致** | `skills/interrogate/SKILL.md:22-33` 与 `skills/poteto-mode/SKILL.md:91` 完全吻合。 |
| `/interrogate` 默认面板为三跨厂商/家族模型（Fable + Opus + Gemini），依赖跨模型视角差发现不同 bug（Ch 32） | **已改写为单厂商 4 槽位** | `pstack-claude` 的 `plugins/pstack/models.json` 将 `panel` 改为 4 个 Claude 档位（`opus`、`fable`、`sonnet`、`haiku`），并按 runtime 提供 Codex/Muse 映射示例；真正的跨厂商面板仅在 Copilot 多供应商等宿主下成立。 |
| `/interrogate` 主代理必须重跑每个攻手附带的命令，只保留复现且违背意图的发现，并输出 `Dropped` 审计列表供人类复核（Ch 32） | **文档一致，但实测在 Codex 上被打破** | 规则见 `skills/interrogate/SKILL.md:28-38`；但在实验 `1b` 中，主代理在繁重的多代理协调后违规将 6 条未实跑的静态发现保留进了 `Findings`。 |
| `/thermos` 并行启动安全/正确性与严格代码质量两路子代理，去重合并且加权重叠项，在 RGDD 中用于清除临时 workaround（Appendix RGDD） | **一致（移植版额外加了模型表与 `/tmp` 分层报告）** | `skills/thermos/SKILL.md:16-36` 与 `forks.json:348-360` 吻合；不过实验 `1c` 中模型在小型 diff 上并未真的往 `/tmp/` 写分层目录。 |

## 在 Codex 与 Antigravity 下的现实约束与成本画像

将这两个依赖多子代理/面板的技能放到我们实际使用的 **Codex CLI** 与 **Antigravity (`agy`)** 上，会立即暴露三类平台现实约束：

1. **跨模型族多样性在两个主用平台均无法成立**：
   - **Codex**：单一模型供应商，且 `codex-tools.md:48,65` 明确承认 `spawn_agent` 的 `model`/`reasoning_effort` 字段取决于暴露的 schema；当仅能触达单一模型族时只能退而求其次调整 reasoning effort 并声明 *"diversity was reduced"*。实验 `1b` 更直接暴露了实战风险：主代理为了凑“不同模型”强行派发 3 个同厂商模型槽位，导致 Reviewer C 因服务端不支持所选模型 slug 而直接失败（`0` tokens）。
   - **Antigravity (`agy`)**：`agy-tools.md:42,48,75` 明确指出 `invoke_subagent` 的 `Model` 参数只接受 `inherit` / `pro` / `flash` / `flash_lite` 四个同家族档位枚举，无法选择跨厂商模型或指定具体版本，因此明确禁止人为跨 `pro/flash/flash_lite` 凑假多样性，必须省略 `Model`（`inherit`）并如实声明**未建立模型多样性**。
2. **Antigravity 自定义/插件子代理的 4× 配额陷阱**：
   - `agy-tools.md:31,34,81` 援引 `antigravity-cli#1890` 指出，Antigravity 对自定义/插件代理按 **4× 标准 Gemini 配额**计费，而内置 `self` 与 `research` 子代理按标准 1× 计费。
   - 因此 `pstack-claude` 在 Antigravity 上不得不**整体删除 `thermo-nuclear-review-subagent` 与 `thermo-nuclear-code-quality-review-subagent` 两个代理定义**，改用两次 `TypeName: "research"`（需要 `gh`/shell 时改用 `self` 并嘱咐只读）手动去读 `SKILL.md`。在 Codex 上同样不存在这两个子代理类型（`codex-tools.md:54`），退化为两次普通 `spawn_agent`。
3. **沙箱限制与多代理协调开销（实验 007 实测）**：
   - Codex `workspace-write` 沙箱将 `.git` 设为只读（`codex-tools.md:120`），直接阻塞 `interrogate` 原设计里“为每个攻手建 git worktree”的顺滑路径。
   - 实测 241 行 diff 上的真实账单：
     - **Matt `code-review`（`1a`）**：**470.0k input tokens / 150.05s**（2 subagents）
     - **上游 `thermos`（`1c`）**：**580.2k input tokens（1.23×）/ 202.27s（1.35×）**（2 subagents）
     - **上游 `interrogate`（`1b`）**：**1,038.4k input tokens（2.21×）/ 358.41s（2.39×）**（3 subagents，1 失败，主代理单协调就耗 657.7k）
     - **自建单线程 `ps-interrogate`（`1d`）**：**197.1k input tokens（上游 `1b` 的 0.19×、Matt 的 0.42×）/ 140.45s（0.94×）**（0 subagents）

## 与 Matt `code-review` 的 Collision 与分工矩阵

- **命名 Collision**：无直接同名冲突（`code-review` vs `interrogate` / `thermos`），但存在**显著的职责 Collision**。
- **职责边界**：
  - **`thermos` ↔ Matt `code-review`（高重叠 Collision）**：两者都是“并行 2 子代理静态读 diff”。在有 `CODING_STANDARDS.md` 与 `SPEC.md` 的项目里（本仓及日常主栈均遵循 RGDD / Matt 工作流），Matt `code-review` 已完整覆盖仓库规范、12 条 Fowler 坏味与规格一致性，且保持双轴独立、篇幅克制（<400 词/轴）。`thermos` 的差异仅在于安全/Devex/特性开关视角更激进、质量清单更偏激进重构（Code Judo），并合并两轴——但这点增量不足以抵消多维护 3 个 skill + 2 个代理定义、+23–35% 成本和 4× 配额风险。
  - **`interrogate` ↔ Matt `code-review`（清晰正交互补）**：Matt `code-review` 永远只静态读码、不写破坏性复现脚本；而 `interrogate` 的立身之本是**动态实跑证伪**并**主动忽略编码规范与结构坏味**。在发布前高风险改动（资金/账本、并发/幂等、权限、状态机、边界算法）上，先跑 Matt `code-review` 扫清规范/坏味/规格蔓延，再跑 `ps-interrogate` 实跑打穿并发与边界假设，职责零重叠。

## Sandbox Experiment 摘要

完整实验设计、5 组预埋缺陷（D1–D5）与 4 臂逐项指标见 [experiments/007-interrogate-thermos-comparison/README.md](../experiments/007-interrogate-thermos-comparison/README.md)。核心实证：

1. **Matt `code-review`（`1a`）守住了全部静态基本盘，但零动态证伪且漏掉 2 项深层并发 bug**：命中全部 5 条编码规范违例、2 条 Fowler 坏味、7 条规格问题（470k tokens / 150s），但全程未执行任何复现脚本，漏报了**并发核销钱包丢账（收据 500¢ vs 钱包 300¢）**与**并发双撤销击穿余额校验**。
2. **上游 `thermos`（`1c`）验证了高重叠 + 小幅结构增量**：在多花 +23.5% token（580k）与 +34.8% 时间（202s）后，核心 P1/P2 结论与 Matt 几乎一致，仅多指出 `computeDiscountCents` 重复、未使用的 `item.coupon` 及跨用户账本并发风险，且未落盘 `/tmp/<project>-thermo/`。
3. **上游 `interrogate`（`1b`）反证了“重面板轻实跑”在单模型族环境下的失败**：烧掉 **1,038.4k tokens / 358.4s**、遭遇 1 个模型槽位失败，却只实跑确认了 **1 条**缺陷（漏记撤销审计），反而违规把 6 条未实跑静态观察塞进 `Findings`。
4. **自建适配版 `ps-interrogate`（`1d`）实现数量级反转与正交互补**：去掉 `arena`/面板/模型表后，单线程仅耗 **197.1k tokens / 140.5s / 0 subagents / 0 脏盘**，实际编写并执行 **17 个对抗探针**，用精确运行结果证伪 **12 条运行期缺陷**——涵盖全部并发竞态（含 Matt `code-review` 漏报的**钱包丢账 500¢→300¢**与**并发双撤销透支**）、大小写去重绕过、浮点舍入、零封顶、过期边界、真值误放行、负余额绕过、缺失审计与静默吞错重试崩坏，同时 0 误报纯结构坏味（留给 Matt `code-review`）。

## Verdict（分别判定）

### 1. `pstack thermos`（含 `thermo-nuclear-review` & `thermo-nuclear-code-quality-review`）→ **`Skip`**

- 与 Matt `code-review` 同属双子代理静态 diff 审查，职责高度重叠，实测贵 23.5% tokens / 34.8% 耗时却只带来少量边际增量。
- 依赖 3 个 skill 文件（含 201 行超长质量清单）+ 2 个自定义代理（Antigravity 上触发 4× 配额坑）+ `pstack-models.md` + `/tmp/` 写盘约定，维护与迁移负担过重。
- **沉淀进个人工程知识库的可复用习惯**：
  1. **Code Judo 结构反问**：审复杂 diff 时追问“有没有一种模型重构能让整类分支/层直接消失，而不是把同一份复杂度换个地方摆？”
  2. **无 Spec 时的 3 个补充镜头**：检查 **Devex 回归**（密钥/环境变量/端口/本地构建步骤）、**特性开关泄漏（feature-flag leak）** 与 **非原子多步状态更新**。
  3. **1k 行增长红线**：把“PR 把单个文件从 <1k 行推过 >1k 行”当作默认需要说明或拆分的坏味。
  4. **禁止未查证推测（No unfinished research）**：只要仓库内可见上下游代码，绝不写“如果后端处理了 X 就没问题”，必须亲眼核实。

### 2. `pstack interrogate` → **`Adapt` → [`plugin/skills/ps-interrogate/`](../plugin/skills/ps-interrogate/SKILL.md)**

- 作为第二个毕业进 `learn-pstack/plugin/` 的 **Curated Plugin** 技能，严格遵循 ADR-0002：
  - 命名 `ps-interrogate`，**零 `SessionStart` hook、零 `pstack-models.md`、零 `arena`/多模型面板依赖、零平台映射死链**，保留上游 MIT 署名与 `NOTICE.md` 来源记录。
  - 在 `description` 与正文开篇明确与 Matt `code-review` 分工：常规静态规范/坏味/规格审计走 Matt `code-review`；合并高风险改动前需要**用真实命令打穿并证明运行期缺陷**（并发竞态、幂等、边界数学、原子回滚、防线绕过）时调用 `ps-interrogate`。
  - 经实验 `1d` 实证：相对上游节省 **81% input tokens** 与 **61% 耗时**，同时把真实动态证伪数从 **1 条提升到 12 条**，补齐了静态代码审查不可替代的最后一块拼图。
