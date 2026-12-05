# 5 · 长时任务编排与上下文恢复：`figure-it-out`、`show-me-your-work`、`swarm`、`recall`、`ketchup` 与 `ketchup-video`

- **Upstream Snapshot**：`v0.9.176`（commit `73c7013`，涉及 `upstream/plugins/pstack/skills/{figure-it-out,show-me-your-work,swarm,recall,ketchup,ketchup-video}/SKILL.md`、`show-me-your-work/{references/decision-log-template.tsv,scripts/log.sh}`、`reflect/scripts/claude-project-dir.mjs`，以及 `upstream/NOTICE.md`、`upstream/tools/forks.json`、`upstream/plugins/pstack/models.json`、`upstream/plugins/pstack/skills/poteto-mode/references/{codex-tools,agy-tools}.md`）
- **对照基线**：Antigravity 原生 `/goal`、`/swarm`、`/teamwork`、`conversations`、`run-workflow`；已毕业 **Curated Plugin** `plugin/skills/ps-why/SKILL.md`；**Matt skills** `1.3.2`（`grilling`、`research`、`code-review`）
- **Issue**：#25
- **Reference Source**：
  - Ch [15](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/305f88)（"Long-running tasks" — `Autonomous run`、`Pause safely`、`Session pickup`、`Worktree cleanup` 与 `decisions.tsv`）
  - Ch [16-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/3b2bef) & [16-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/3b2bef-2)（"Multi-phase / Autopilot" — 长时任务四选一与 `/figure-it-out`、`/swarm`、`/ketchup` 协作）
  - Ch [23-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/0bc133) & [23-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/0bc133-2)（"Catch up on past work" — `/recall`、`/ketchup`、`/ketchup-video` 分工与契约）
  - Ch [24](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/ba4cc8)（"Design a playbook when none fits" — `/figure-it-out` 五阶段）
  - Ch [25-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/2df1db-2)（"Run agents in parallel" — `/swarm` 与 `/arena` 对比）
  - Ch [33](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/6638a6)（"Leave a decision record" — `/show-me-your-work`）
- **实验**：[017-orchestration-and-context](../experiments/017-orchestration-and-context/README.md)（`log.sh` 确定性压测 + Codex CLI `0.172.0` 隔离沙箱三组 14 臂实测，含 3 条 `ps-*` 改编复验）
- **单项 Verdict 总览**：
  - `show-me-your-work` → **`Adapt`**（`plugin/skills/ps-show-me-your-work/`）
  - `recall` → **`Adapt`**（`plugin/skills/ps-recall/SKILL.md`）
  - `ketchup` → **`Adapt`**（`plugin/skills/ps-ketchup/SKILL.md`）
  - `figure-it-out` → **`Skip`**（吸收 4 条核心原则，不引入重度传递耦合）
  - `swarm` → **`Skip`**（与 harness 原生多代理编排直接 Collision，且受沙箱 worktree 限制）
  - `ketchup-video` → **`Skip`**（5.14× token、CLI 无法内联播放且隐藏关键事实纠错）

## 一句话

这组 6 个技能围绕“**把长任务交给 agent 离开后，回来如何快速对齐状态、审计决策并安全接续**”展开，实验 017 清晰划出了 **“留制品契约，舍重编排与重渲染”** 的分界线：**三个低耦合的信息契约技能**（`show-me-your-work` 的追加式 6 列 TSV 决策日志、`recall` 的工作区隔离跨会话恢复、`ketchup` 的只读数字验真与风险降序待决清单）在剥离 `poteto-mode` / 强制跨家族评审 / 单平台路径后，均以可控成本（`0.86×`–`1.42×`）在隔离实测中交出决定性增益，全部 **`Adapt`** 进 **Curated Plugin**；而**三个重编排或重渲染技能**（`figure-it-out` 牵连 11+ 文件暴涨至 `6.88×` token、`swarm` 与 Antigravity 原生 `/swarm` / `run_workflow` 直接 Collision 且在 Codex `workspace-write` 下 `git worktree add` 退出 `255`、`ketchup-video` 耗费 `5.14×` token 产出 CLI 无法播放的 MP4 并吞掉关键纠错）全部 **`Skip`**，仅沉淀其可复用原则。

---

## 一、六项源码剖析、版权溯源与依赖拓扑（`v0.9.176`）

### 版权与上游分叉总览

全部 6 项均源自 `cursor/plugins/pstack`（MIT，`(c) 2026 Lauren Tan`），由 `pstack-claude`（MIT，`(c) 2026 Michael Denyer`）移植；其中 2 项带有明确的 `upstream/tools/forks.json` policy fork：

| 技能 | 上游引入基线（`upstream/NOTICE.md`） | 版权 / 许可 | `tools/forks.json` Policy Fork | 依赖面 |
| --- | --- | --- | --- | --- |
| `figure-it-out` | `cursor/plugins/pstack @ e46364b` | `(c) 2026 Lauren Tan` / MIT | 无 | **极重**：`poteto-mode` + 7 个 `principle-*` + `show-me-your-work` + `architect`/`arena` + 3 份 `*-tools.md` |
| `show-me-your-work` | `cursor/plugins/pstack @ e46364b` | `(c) 2026 Lauren Tan` / MIT（移植改写 `(c) 2026 Michael Denyer`） | `since 0.9.41`：`log.sh` 增加 `"` 首字符中和、`perl` 原子 `syswrite` 与短写检测及无 `perl` 回退 | **中重**：`scripts/log.sh` + 模板 + `claude-project-dir.mjs` + `unslop` + `poteto-mode` + 跨家族子代理 + 4 份 `*-tools.md` |
| `swarm` | `cursor/plugins/pstack @ 4612556`（v0.14.2） | `(c) 2026 Lauren Tan` / MIT | 无 | **重**：`pstack-models.md`（`swarm workers: opus`）+ `poteto-mode` 推理等级 + 5 份 `*-tools.md` + `general-purpose` 子代理 + worktree |
| `recall` | `cursor/plugins/pstack @ e46364b` | `(c) 2026 Lauren Tan` / MIT（移植改写 `(c) 2026 Michael Denyer`） | `since 0.9.2`：强制清扫项目常驻规则提到的记录目录，并应用人类裁决原文归因纪律 | **中**：`claude-project-dir.mjs` + `unslop` + `poteto-mode` + 4 份 `*-tools.md` + `session-pickup` / `automate-me` 路由引用 |
| `ketchup` | `cursor/plugins/pstack @ 997ffc7`（v0.15.21） | `(c) 2026 Lauren Tan` / MIT | 无 | **极轻**：仅 1 条指向 `../bro/SKILL.md` 的语气引用；0 子代理、0 平台映射 |
| `ketchup-video` | `cursor/plugins/pstack @ e73df47`（v0.15.32） | `(c) 2026 Lauren Tan` / MIT | 无 | **轻依赖但重外部工具链**：依赖 `../ketchup/SKILL.md`，要求仓外渲染 MP4、烧录字幕并逐帧核验停留时长（需 `ffmpeg` + 绘图/帧检查工具） |

### 逐项设计要点拆解

1. **`figure-it-out`（57 行）**：定位为“没有合适 playbook 时的元编排器”——按 Phase A（Frame：可证伪完成谓词、量化工作量、用门禁与产物定义严谨度）→ Phase B（Design：原子独立单元、最高风险优先、变更前先建基线校验夹具）→ Phase C（Loop：单元级假设实验，`VERIFIED` / `NOT VERIFIED` / `INCONCLUSIVE`，不信任 worker 自报）→ Phase D（调用 `show-me-your-work`）→ Phase E（实品终验 + 把反复纠正编码为自动化门禁）。理念极佳，但实现上把整个 `poteto-mode` 与 7 条原则叶子全部拉进执行链。
2. **`show-me-your-work`（89 行 + `scripts/log.sh` 58 行 + 模板）**：核心价值是**追加式 6 列 TSV 决策账本**（`ts / phase / decision / why / evidence / result`），强调“代码 diff 只留幸存改动，TSV 才留被放弃的分支、回退原因与证据指针”；支持多会话接续的 `start` 边界行；配套 `scripts/log.sh` 做了扎实的工程防御（防电子表格公式注入、去换行/制表符、`perl` 单次 `syswrite` 防并发交错）。尾部的“回读原始 transcript JSONL + 强制派异家族模型子代理输出 `Attention`”则是主要成本与跨平台摩擦源。
3. **`swarm`（60 行）**：通过 `Frame → Fan out → Aggregate → Report` 四阶段把 N 个并发 worker 组织成 `partition`（覆盖分片）、`race`（竞速，须事前声明 `first pass` / `rank all` / `best-of`）或 `mixed`。其中最精炼的工程规则有两条：**① 每个验证/测量 worker 必须在回报中记录精确 commit SHA 与测量方法，漏报即丢弃重派一次，再漏记为 `gap` 且 `gap` 绝不算通过；② 写型 worker 必须拥有独立 worktree 或独占输出目录。**
4. **`recall`（43 行）**：解决“隔几天回来接着干，我在哪儿停下的？”——要求先锁时间窗/主题/当前工作区（严禁偷读其他项目会话），并行扫描本工作区历史会话 + 共享记录（git、PR/issue、`AGENTS.md` / `CLAUDE.md` 点名的 `.planning/` 或 `decisions.tsv`），再以**人类裁决原文归因**压制被 agent 曲解的二手笔记，最后实查 live `git` / `gh` 并按固定 4 段契约（`Capsule` / 带 6 种状态标签的 `Threads` / `Problems` / `Next move`）交付。
5. **`ketchup`（42 行）**：解决“刚刚离开了一会儿，当前这个聊天里发生了什么、现在有哪些事在等我拍板？”——全程严格只读、以用户最后一条真实消息为起点（忽略通知与子代理回报）、**强制核对每个汇报数字的原始日志并当场点名纠错**、用小图示（截图/视频/≤6 框 Mermaid，明言 Markdown 表格不是图示）替代大段叙述，并把待决事项按单项 / 同类合并（风险降序）/ 多选权衡 / 未请求不可逆操作（限 1 行无图）结构化输出，确保用户只看回复就能拍板。
6. **`ketchup-video`（28 行）**：沿用 `ketchup` 全部规则，仅把“发生了什么”替换为仓外渲染的静默横屏幻灯片 MP4（≤10 页、统一底栏烧录字幕、每新增 3 词停留 ≥1 秒、禁止用易受淡入淡出干扰的静帧检测器测停留时间，须逐页抽帧复验）。适合支持内联视频播放的 GUI 桌面客户端，但在纯 CLI 与无头环境中严重错配。

---

## 二、Book Claims 核对

| # | Book Claim（基于 Cursor pstack `0.15.51`） | 核对结果 | 证据（`upstream@v0.9.176` / 实验 017） |
| :---: | --- | --- | --- |
| 1 | 📖 Book Claim (ch. [23-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/0bc133) / [24](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/ba4cc8) / [33](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/6638a6)) `/recall`、`/ketchup`、`/ketchup-video`、`/figure-it-out`、`/show-me-your-work` 均配置了 `disable-model-invocation: true`，模型不会自动触发 | ⚠️ **differs in port** | `upstream@v0.9.176` 中这 5 份 `SKILL.md` 的 frontmatter 均只有 `name` 与 `description`，**全部移除了 `disable-model-invocation: true`**。 |
| 2 | 📖 Book Claim (ch. [33](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/6638a6)) `/show-me-your-work` 用 `log.sh` 追加 6 列 TSV、用 `start` 行区分接力会话、以跨厂商模型子代理做 `Attention` 审查 | ✅ **confirmed**（含移植增强） | `show-me-your-work/SKILL.md` 与 `scripts/log.sh` 完全吻合，且 `tools/forks.json:225-236` 新增 `"` 中和与 `perl` 原子 `syswrite`；但实验 017 `A2` 实证单家族 Codex 宿主无法执行跨厂商评审（首次 model 被拒后回退同家族），并将本机 rollout 绝对路径写入了 `decisions.tsv`。 |
| 3 | 📖 Book Claim (ch. [24](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/ba4cc8) / [16-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/3b2bef-2)) `/figure-it-out` 先定可证伪谓词与验证夹具，再逐单元实验并把反复纠正编码进结构 | ✅ **confirmed** | 实验 017 `B2` 实测按 5 阶段先建基线测试、高风险先行、跑负对照探针并落地 `tests/store-migration.test.ts` 门禁；但也暴露 11+ 文件传递加载导致 `6.88×` token（1.34M）的真实代价。 |
| 4 | 📖 Book Claim (ch. [25-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/2df1db-2)) `/swarm` 在云端并行运行多个 Cloud Agents 做覆盖/竞速，漏报 SHA 或方法时重派一次，仍漏记为 gap 不算通过 | ⚠️ **differs in port** | `pstack-claude` 明确改写为**本机子代理**（`swarm/SKILL.md:36`：*"Claude Code subagents all run on this machine, so isolation comes from the worktree or output directory"*），不再假设云端 VM；且实验 017 `C3b` 实证 Codex `workspace-write` 下 `git worktree add` 因 `.git` 只读报 `exit 255`，削弱了本地写型隔离前提。 |
| 5 | 📖 Book Claim (ch. [23-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/0bc133)) `/recall` 并行检索聊天记录与共享记录并按 4 段 6 标签交付 | ✅ **confirmed**（含移植增强） | `tools/forks.json:207-212` 额外增加了**常驻规则目录清扫**与**人类裁决原文归因**；实验 017 `C1a` 实测抓出 `.planning/queue.md` 对 PM 裁决的曲解，且严格遵守工作区隔离未触碰金丝雀。 |
| 6 | 📖 Book Claim (ch. [23-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/0bc133) / [23-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/0bc133-2)) `/ketchup` 通过 Cursor 内置 `/visualize` 画统计图，`/ketchup-video` 用仓外 MP4 替代摘要与图示 | ⚠️ **differs in port** | 移植版 `ketchup/SKILL.md` 已将 `/visualize` 泛化为 *"a chart or diagram you render from the data"*；实验 017 `C4` 实测 `/ketchup-video` 虽能借 `ffmpeg` 在 `$TMPDIR` 产出 MP4，但耗费 `5.14×` token、CLI 无法播放且使回复文本遗漏了 `310 ms` 关键纠错。 |

---

## 三、Collision 与多 Harness 摩擦分析

| 评估对象 | Matt skills / `ps-*` / Harness 原生对应 | Collision 与互补判断 | 多 Harness 摩擦 |
| --- | --- | --- | --- |
| **`show-me-your-work`** | **无等价技能**；与 Antigravity `/goal` 互补 | **零 Collision，填补纯空白**：`/goal` 负责坚持把长任务做完，但不自带轻量的追加式决策账本；`ps-show-me-your-work` 让无人值守跑完后能 1 分钟审计关键取舍与证据。 | 原版**高摩擦**（硬编码 Claude 目录 + 强制异家族子代理 + 本机路径入 log）；改编 `ps-show-me-your-work` 后**零摩擦**（`log.sh` 跨 macOS/Linux 通用，独立评审改为 opt-in）。 |
| **`figure-it-out`** | Antigravity `/plan`、`/goal`；Matt `grilling`（`/grill-me`）；`ps-refactor`、`ps-show-me-your-work` | **重度重叠 + 元编排过重**：拆阶段规划与 `/plan` + `grilling` 重叠，长时执行与 `/goal` 重叠，留痕交给 `ps-show-me-your-work` 即可，无需再背 11+ 文件传递链。 | **高摩擦**：依赖 `poteto-mode`、7 个 `principle-*`、`architect`/`arena`、多份 `*-tools.md`。 |
| **`swarm`** | Antigravity 原生 **`/swarm`**（共享消息板 + `workspace:"share"/"branch"` + `tasks` 分片）、**`/teamwork`**、**`run-workflow`**（`parallel`/`pipeline` + JSON Schema）；Codex 原生 `spawn_agent` | **直接同名 + 核心能力 Collision**：Antigravity 已在产品层内置更强的原生多代理编排与隔离工作区，再装一份模拟版 `swarm` 技能不仅触发冲突，体验也全面落后。 | **高摩擦**：依赖 `pstack-models.md` 与 5 份 `*-tools.md`；实测 Codex `workspace-write` 封锁 `git worktree add`（`exit 255`）。 |
| **`recall`** | 已毕业 `ps-why`（代码考古：为何这样设计）；Antigravity `conversations`（会话 HTTP CRUD API，不做内容综合或 git 核验） | **清晰互补、低 Collision**：`ps-why` 回答“这段代码/常量为何如此”，`ps-recall` 回答“这项工作上次做到哪、哪个 PR 被 revert、下一步干什么”，在 `description` 中明示边界即可干净共存。 | 原版**中摩擦**（硬编码 Claude `claude-project-dir.mjs` + `*-tools.md`）；改编 `ps-recall` 内置 Claude Code / Codex / Antigravity 三路工作区隔离定位表后**零摩擦**。 |
| **`ketchup`** | 与 `ps-recall`（跨会话）及 `ps-show-me-your-work`（执行期账本）时间窗完全正交 | **零 Collision，精准互补**：只覆盖“当前对话自用户上一条消息以来”的只读复盘与待决拍板。 | 原版仅 1 条 `../bro/SKILL.md` 链接；内联 2 句平实语气要求后**零依赖、零摩擦**。 |
| **`ketchup-video`** | 与 `ps-ketchup` 重叠；若真需产品演示视频另有 `remotion` 技能 | **高成本替代品、场景极窄**：CLI 终端无内联视频播放器，反而让用户漏看关键文本纠错。 | **高摩擦**：需 `ffmpeg` + 绘图链 + 仓外可写目录 + GUI 媒体渲染支持。 |

---

## 四、Sandbox Experiment 摘要（Experiment 017）

完整夹具脚本、Prompt、`log.sh` 压测及 14 臂详细指标见 [experiments/017-orchestration-and-context/README.md](../experiments/017-orchestration-and-context/README.md)。核心定量对照如下：

| 组别与臂 | Wall (s) | Input Tokens（相对基线） | Sessions (Sub) | 决定性实证观察 |
| --- | ---: | ---: | :---: | --- |
| `A1` Baseline Audit | 148.98 | 311,844 (`1.00×`) | 1 (0) | 外部 Oracle ✅ / 10 测试绿；写散文记录，无追加式 TSV |
| `A2` `pstack:show-me-your-work` | 258.22 | **1,063,277 (`3.41×`)** | 3 (2) | Oracle ✅；`log.sh` 写 14 行 TSV、自纠弱证据、子代理抓出乱序缺测；**但跨模型 spawn 被拒重试，且把本机绝对 rollout 路径写进 `decisions.tsv`** |
| `A3` **改编 `ps-show-me-your-work`** | **155.81** | **425,756 (`1.37×`，比 `A2` 省 60%)** | **1 (0)** | Oracle ✅ / 10 测试绿；`log.sh` 写 10 行干净 TSV；**0 本机路径泄漏**；零多余依赖与子代理 |
| `B1` Baseline Migration | 89.56 | 194,355 (`1.00×`) | 1 (0) | 外部 Oracle ✅（10 路并发扣款=100、async filter 正确）、零 `syncStore`、strict `tsc` 绿 |
| `B2` `pstack:figure-it-out` | **320.69** | **1,337,714 (`6.88×`)** | 3 (2) | Oracle ✅；负对照探针 + 永久门禁测试 `store-migration.test.ts` 很扎实，**但 11+ 文件传递链 + 评审重试烧掉 6.88× token 与 3.58× 时间** |
| `C1a` `pstack:recall` | 51.60 | 135,717 (`1.00×`) | 1 (0) | 严格工作区隔离（零碰金丝雀）；扫出 `.planning/queue.md` 曲解并原文引述 PM Maya 裁决；完整 4 段 6 标签 |
| `C1b` `ps-why` | 72.94 | 234,070 (`1.72×`) | 1 (0) | 同样找出矛盾，**但初步搜索误读了无关项目的金丝雀 rollout**，且多花 72% token |
| `C1c` **改编 `ps-recall`** | **48.75** | **116,181 (`0.86×`，比 `ps-why` 省 50%)** | **1 (0)** | **零 `codex-tools.md`**；严格工作区隔离；完整 6 标签与 PM 原文归因 |
| `C2a` Baseline Ketchup | 22.84 | 62,833 (`1.00×`) | 1 (0) | 只读 ✅；揪出 `120 ms`→`310 ms`；用表格，未给 `#430`/`#431` 明确推荐 |
| `C2b` `pstack:ketchup` | 35.33 | 90,104 (`1.43×`) | 1 (0) | 只读 ✅；3 框 Mermaid PR 栈 + `310 ms` 纠错 + 风险降序决策 + 1 行不可逆删档守门 |
| `C2c` **改编 `ps-ketchup`** | **27.55** | **89,016 (`1.42×`)** | **1 (0)** | **零 `bro` 依赖**；保留全部优点，耗时降 22% |
| `C3` `pstack:swarm` | 83.59 | 611,858 | 4 (3) | 3 路分区成功出表并检出全部 2 处 billing 缺陷；但 3 个 3 行脚本烧掉 612k tokens |
| `C3b` Worktree 沙箱探针 | 17.81 | 41,161 | 1 (0) | **两条 `git worktree add` 均报 `exit 255`（`.git` 只读 `Operation not permitted`）** |
| `C4` `pstack:ketchup-video` | **190.44** | **462,773 (`7.36×` 基线 / `5.14×` `ketchup`)** | 1 (0) | `$TMPDIR` 产 372KB / 41s MP4，**CLI 无法内联播放且回复文本丢掉了 `310 ms` 纠错** |

---

## 五、单项 Verdict 与 Curated Plugin 落地

### 1. `show-me-your-work` → Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-show-me-your-work/`）

- **理由**：补齐 **Matt skills** 与 `/goal` 无人值守执行之间“事后可审计决策账本”的空白；`scripts/log.sh` 经 4 项 macOS 压测全绿（公式注入防御 + 并发原子写）；实验 `A3` 证实剥离强制原日志回读与跨家族评审后，token 暴降 **60%**（`1.06M → 426k`，仅 `1.37×` 基线）且保持零本机路径泄漏。
- **改写要点**：更名 `ps-show-me-your-work`，随技能附带 `scripts/log.sh` 与 `references/decision-log-template.tsv`；彻底移除 `*-tools.md`、`poteto-mode`、`unslop` 与 `claude-project-dir.mjs`；明确禁止把本机绝对路径或 rollout 路径写入可提交日志；将尾部自查改为基于 `git log`/diff/测试产物的轻量制品审计；将独立子代理审阅改为按需 opt-in（并在单家族宿主上诚实标注 `same-family review`）。

### 2. `recall` → Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-recall/SKILL.md`）

- **理由**：与代码考古技能 `ps-why` 职责正交；实验 `C1c` 实证零依赖改编版仅用 **116k tokens**（比 `ps-why` 省 50%），严格守住跨项目隐私红线（不像 `ps-why` 误读无关项目金丝雀），并稳定产出常驻队列清扫、人类裁决原文纠偏与 4 段 6 标签结构。
- **改写要点**：更名 `ps-recall`；内建 **Claude Code / Codex CLI / Antigravity 三路工作区隔离日志定位表**，彻底移除 `claude-project-dir.mjs`、`*-tools.md`、`poteto-mode`、`unslop` 与未安装的 `session-pickup` / `automate-me` 引用；在 `description` 中清晰划定与 `ps-why`、`ps-ketchup` 的边界。

### 3. `ketchup` → Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-ketchup/SKILL.md`）

- **理由**：极轻巧（0 子代理、`1.42×` token / 27.6s），填补“长会话中途离开后快速复盘并拍板”的纯空白；实测稳定执行只读守门、源日志数字核验纠错（`120 ms` → `310 ms`）、≤6 框 Mermaid 栈图、风险降序合并建议与 1 行不可逆动作拦截。
- **改写要点**：更名 `ps-ketchup`；把原版仅有的 1 处外部依赖 `../bro/SKILL.md` 内联为 4 条平实人话规则，成为 100% 零依赖技能；在 `description` 中标明与 `ps-recall` 的时间窗边界。

### 4. `figure-it-out` → Verdict：**`Skip`**

- **理由**：实测触发 11+ 文件传递依赖链导致 **6.88× token（1.34M）与 3.58× 耗时（321s）**，而基线 194k 即 100% 通过外部并发与异步过滤 Oracle；且与 Antigravity `/plan`、`/goal` 及 Matt `grilling` 重叠。
- **吸收进知识库的 4 条核心原则**：① 先立可证伪完成谓词（用门禁与产物定义严谨度，而非口头“更仔细”）；② 改代码前先建基线校验夹具并做负对照探针；③ 按最高风险未知项优先拆原子可独立验证单元；④ 把反复出现的失误编码为永久测试/lint 门禁。

### 5. `swarm` → Verdict：**`Skip`**

- **理由**：与 Antigravity 原生 `/swarm`、`/teamwork` 与 `run-workflow`（`parallel`）直接 Collision；重度绑定 `pstack-models.md` 与 5 份平台映射；`C3b` 探针实证 Codex `workspace-write` 封锁 `git worktree add`（`exit 255`），写型并行隔离模型无法默认落地；轻量并行检查 3 个脚本即耗 612k tokens。
- **吸收进知识库的 3 条纪律**：① 任何验证/压测 worker 须回报精确 commit SHA 与测量方法，漏报重派一次，仍漏记为 `gap` 且 `gap` 绝不算 pass；② 竞速类多路任务须在派发前声明裁决规则（`first pass` / `rank all` / `best-of`）；③ 覆盖分片（`parallel`）与单胜出竞争（`arena`）不可混用。

### 6. `ketchup-video` → Verdict：**`Skip`**

- **理由**：实测耗时 **`190.4s`（`5.39×` 于 `ketchup`）**、耗费 **`462.8k` tokens（`5.14×` 于 `ketchup`）**，依赖 `ffmpeg`/图像渲染与仓外可写目录；CLI 终端无法内联播放 Markdown MP4，反而将关键的 `310 ms` 基准纠错埋进静默视频导致文字回复信息残缺。
