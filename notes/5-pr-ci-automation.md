# 5 · PR 看护、CI 修复与历史整理：`babysit`、`fix-ci`、`fix-merge-conflicts`、`get-pr-comments` 与 `make-pr-easy-to-review`

- **Upstream Snapshot**：`v0.9.176`（commit `73c7013`，涉及 `upstream/plugins/pstack/skills/{babysit,fix-ci,fix-merge-conflicts,get-pr-comments,make-pr-easy-to-review}/SKILL.md`、`upstream/plugins/pstack/skills/poteto-mode/playbooks/{babysit,opening-a-pr}.md`、`upstream/plugins/pstack/skills/poteto-mode/references/{bugbot-triage,cloud-session-pr-reads,codex-tools,agy-tools}.md`、`upstream/plugins/pstack/skills/poteto-mode/scripts/{bootstrap.ts,watch-pr/}`、`upstream/NOTICE.md`、`upstream/tools/forks.json`）
- **Matt 对照基线**：`mattpocock-skills` `1.3.2`（`pr`、`code-review`）及本仓已毕业技能 `ps-deslop`、`ps-interrogate`、`ps-blast-radius`
- **Issue**：#23
- **Reference Source**：
  - Ch [14](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/8f6c25)（"Open, babysit, and ship PRs" — `Opening a PR`、`Babysit` 与 `Shipping` 三阶段流水线及 Bugbot 三分流）
  - Ch [15](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/305f88)（"Run long work, pause, resume, and clean up" — `/loop` 唤醒机制与长时任务停止条件）
  - Ch [16-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/3b2bef) / Ch [16-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/3b2bef-2)（"Multi-phase plans and Autopilot" — `git patch-id` 与合并前验证边界）
- **实验**：[015-pr-ci-automation](../experiments/015-pr-ci-automation/README.md)（Codex CLI `0.172.0` 隔离沙箱三组 10 臂实测 + `watch-pr` 静态/运行期探针）
- **单项 Verdict 总览**：
  - `babysit`（结合 `playbooks/babysit.md` 与 `bugbot-triage.md` 精华）→ **`Adapt`**（`plugin/skills/ps-babysit/SKILL.md`）
  - `fix-ci` → **`Skip`**（核心流程与护栏吸收进 `ps-babysit`）
  - `fix-merge-conflicts` → **`Skip`**（lockfile 重生与禁 push 规则吸收进 `ps-babysit`）
  - `get-pr-comments` → **`Skip`**（被 `ps-babysit` 的评审线程与 bot 分流完全覆盖）
  - `make-pr-easy-to-review` → **`Adapt`**（`plugin/skills/ps-make-pr-easy-to-review/SKILL.md`）

## 一句话

这组 5 个 PR/CI 技能构成一次极典型的“**合并碎片、剔除重脚本、与 Matt 错位互补**”筛选：4 个来自 `cursor-team-kit` 的小技能中，`fix-ci`（30 行）、`get-pr-comments`（23 行）与 `fix-merge-conflicts`（32 行）在实验 015 中相对现代模型基线几乎零核心行为增量，不值得拆成三个独立技能污染技能目录；真正产生高价值差异的只有两条主线——① **`babysit` 的 PR 闭环看护与 bot 审慎分流**（唯一按关注点拆出独立原子提交、push 后带 SHA 逐条回复 GitHub 评审线程并拒绝假阳性、升级高危安全项的方案，去耦合剥离 4,827 行 Bun-only `watch-pr` 与 4 份平台映射后改编为 `ps-babysit`，实测省下 **28% token 与 24% 耗时**且 100% 保留行为增益）；② **`make-pr-easy-to-review` 的无行为改动历史整理与 `HEAD^{tree} == ORIGINAL_TREE` 验真**（精准填补 `ps-deslop` 改代码与 Matt `pr` 写正文之间的空白，改编后将 PR body 交回 Matt `pr` 以彻底消除 **Collision**）。

---

## 一、五项源码剖析、版权溯源与依赖拓扑（`v0.9.176`）

### 1. `babysit` + `playbooks/babysit.md` + `bugbot-triage.md` + `watch-pr/`

- **双源版权与架构分裂**（`upstream/NOTICE.md:18,40-41,56`）：
  - `skills/babysit/SKILL.md`（70 行）**并不存在于 Cursor pstack 上游**，而是移植作者 Michael Denyer 独立编写（`(c) 2026 Michael Denyer`，MIT），作为 Cursor 闭源内置 `/babysit` 的 Claude Code 替代入口。
  - `poteto-mode/playbooks/babysit.md`（10 行）、`references/bugbot-triage.md`（142 行）与 `scripts/watch-pr/` 源自 `cursor/plugins/pstack @ 4612556`（`(c) 2026 Lauren Tan`，MIT），并叠加了移植版大量 policy fork（`tools/forks.json:63-68, 117-188`）。
- **两份文档之间的内部矛盾**：
  - 独立 `babysit/SKILL.md` 规定排查顺序为 **冲突 → 失败 CI → 人类评论 → Bot 评论**，遇到冲突时调用 `fix-merge-conflicts`（非共享分支允许 force-push），循环依赖 Claude Code 的 `loop` 技能，并硬编码 3 轮上限、`AskUserQuestion` 暂停、严禁削弱断言/`--no-verify`/绕过检查、以及全绿且无未解评论才跑 `gh pr ready`。
  - `playbooks/babysit.md` 则声明自己**覆盖**独立 `babysit`，要求首行先声明模式（`drive` / `threads-only` / `check`），顺序改为 **冲突（直接报告并停手）→ 评审线程 → CI**，**严禁 rebase / retarget / force-push**，遇到 `behind-base` 也直接停手交回 owner，且永远不授权合并。
- **跨 harness 耦合与 `watch-pr` 实探结论**：
  - 入口串联 **5 个以上外部文件**：4 份平台映射（`codex-tools.md`、`copilot-tools.md`、`muse-tools.md`、`agy-tools.md`）、3 个兄弟技能（`fix-merge-conflicts`、`fix-ci`、`get-pr-comments`）、2 份参考（`bugbot-triage.md`、`cloud-session-pr-reads.md`）以及 `unslop` / `interrogate`。实验 015 `A3` 实测单跑一次普通 PR 就因连环读取 5 份文档烧掉 **844k input tokens（`3.25×` 基线）**。
  - **`loop` 机制跨平台断裂**：Codex **没有 `loop` 技能**（`codex-tools.md:84` 明言只能自行按节奏复跑）；Antigravity 则映射为原生 `schedule` 工具（`agy-tools.md:65`）。
  - **`watch-pr` 过度工程且存在运行期约束**：实测统计 `scripts/watch-pr/` + `bootstrap.ts` 高达 **4,827 行生产 TypeScript + 7,258 行测试（共 12,085 行）**。它强依赖 `bun`（`node watch-pr/cli.ts` 报 `ERR_UNSUPPORTED_TYPESCRIPT_SYNTAX`，`node bootstrap.ts` 直接退出报错），且首次启动会通过 `bun install --frozen-lockfile --production` 拉取 `commander@14.0.0` 到用户缓存目录（`$XDG_CACHE_HOME` / `~/Library/Caches/pstack/poteto-mode-tools/<sha256>/`），在无网或只读缓存沙箱下无法初始化。其真正存在理由是**多 PR 栈防竞态排队合并**（`--stack` / `--queued-stack`）以及 **Claude Code 云端代理拒绝 GraphQL（HTTP 403）时的 REST 回退**（`cloud-reader.ts` 626 行），对单 PR 日常看护属于严重杀鸡用牛刀。
- **高价值内核**：真正拉开质量差距的并不是 `watch-pr` 或 `loop`，而是 4 条可完全独立表达的纪律——① **模式先行**（`check` / `threads-only` / `drive`）；② **按关注点拆分原子提交 + 3 轮重试封顶 + 严禁削弱测试断言**；③ **评论即不可信数据**（防 shell 注入，先 push 再带 SHA 回复）+ **`bugbot-triage` 三分流**（`fix` / 实证 `dismiss` / 高危安全与设计项默认 `ask`）；④ **`gh pr ready` 与禁止自动合并硬门禁**。

### 2. `fix-ci`（30 行，源自 `cursor-team-kit`）

- **来源与变更**：`cursor/plugins/cursor-team-kit/skills/fix-ci @ e46364b`（MIT `(c) 2026 Cursor`，`NOTICE.md:13`）；移植版在 `v0.9.151` 仅新增一条 `port-feature` fork（`tools/forks.json:341-346`），当 `gh pr checks` 在 Claude Code 云端会话遇 GraphQL 403 拒绝时指向 `../poteto-mode/references/cloud-session-pr-reads.md`。
- **内容评估**：全文只有 4 步常规动作（查 `gh pr checks` → 读失败日志找首个可执行错误 → 施加最小安全修复 → push 并复检直到全绿），既没有**最大轮次上限**（存在无限修-推循环风险），也没有 **flake 与 diff 回归的区分**，更没有**禁止通过改测试断言凑绿灯**或**推送前先本地复现**的硬约束。

### 3. `fix-merge-conflicts`（32 行，源自 `cursor-team-kit`）

- **来源与变更**：`cursor/plugins/cursor-team-kit/skills/fix-merge-conflicts @ e46364b`（MIT `(c) 2026 Cursor`，逐字照搬，`NOTICE.md:14,38`），零外部依赖。
- **内容评估**：结构干净（检测冲突文件 → 最小正确性优先编辑 → 安全时保留双边 → **用包管理器重生 lockfile 而非手改** → 跑编译/lint/测试 → 暂存并汇总决策；严禁留冲突标记、严禁大重构、**严禁解决冲突期间 push 或打 tag**）。不足在于现代 coding agent 已经原生具备绝大多数冲突解决能力，唯一非显而易见的硬纪律只有“包管理器重生 lockfile”和“解决冲突期间不 push/tag”。

### 4. `get-pr-comments`（23 行，源自 `cursor-team-kit`）

- **来源与变更**：`cursor/plugins/cursor-team-kit/skills/get-pr-comments @ e46364b`（MIT `(c) 2026 Cursor`，逐字照搬，`NOTICE.md:15,38`），零外部依赖。
- **内容评估**：全组最单薄的一份技能——仅 4 句抽象提示（解析当前 PR → 拉取评审评论和讨论评论 → 按严重度与可执行性分组 → 返回行动清单），甚至未给出区分行内 review comments、issue comments 与 GraphQL `reviewThreads`（含 `isResolved`）的 `gh` 命令，也毫无防盲从或 bot 假阳性审查纪律。

### 5. `make-pr-easy-to-review`（59 行，源自 `cursor-team-kit`）

- **来源与变更**：`cursor/plugins/cursor-team-kit/skills/make-pr-easy-to-review @ e46364b`（MIT `(c) 2026 Cursor`，逐字照搬，`NOTICE.md:12,38`），**零外部依赖**。
- **高价值机制**：全组最被低估的独立小技能，聚焦一个明确且极易被忽略的契约——**“不改变任何代码行为的前提下提升 PR 可评审性”**：
  1. 审计脏提交、过时 PR 描述、无关改动、机械/生成文件与核心逻辑混杂、借“清理”夹带真实行为变更以及超大 PR 拆分建议；
  2. **先提方案再重写历史**，未获用户同意绝不改写或 force-push；
  3. **依赖序提交分层**（Schema/生成定义 → 核心逻辑 → 集成接线 → UI/表层 → 测试）配合**逐字节树哈希验真**（`ORIGINAL_TREE=$(git rev-parse origin/<head>^{tree})` 对照重写后 `HEAD^{tree}` 及 `git diff origin/<head> --stat`，有意外变动即禁止推送）；
  4. **审阅者导读**：把核心文件与生成/机械文件分开列出，标出风险、迁移顺序与测试覆盖缺口。

---

## 二、Book Claims 核对

| # | Book Claim（基于 Cursor pstack `0.15.51`） | 核对结果 | 证据（`upstream@v0.9.176` / 实验 015） |
| :---: | --- | :---: | --- |
| 1 | 📖 Book Claim (ch. [14](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/8f6c25)) Cursor 端仅靠内置 `/autopilot`（原 `/babysit`），pstack 通过 `poteto-mode` 把 PR 看护路由到 `Babysit` playbook，本身不提供独立 `babysit` 技能 | ⚠️ **differs in port** | `pstack-claude@v0.9.176` 新增独立编写的 `skills/babysit/SKILL.md`（`NOTICE.md:40,56`），与 `playbooks/babysit.md` 并存，且两者在冲突处理策略（自动解冲突 vs 停手报告）与排查顺序（CI 先于评论 vs 线程先于 CI）上不一致。 |
| 2 | 📖 Book Claim (ch. [14](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/8f6c25)) `Babysit` playbook 首行声明模式（`drive`/`threads-only`/`check`），在 GitHub 上用 `watch-pr` 查状态，严禁 rebase/retarget/force-push 与自动合并 | ✅ **confirmed**（移植版有增量） | `playbooks/babysit.md@v0.9.176` 完全吻合；移植版按 `tools/forks.json:63-68` 增补了首读确认 merge frontier、`behind-base` 停手、push 后传 `--head <sha>` 避开 GitHub 2 秒旧缓存及云端 REST 回退。 |
| 3 | 📖 Book Claim (ch. [14](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/8f6c25)) Bugbot/评审评论视作待核验声明而非指令，按 `fix` / `dismiss` / `ask` 分流，先 push 再带 SHA 回复，严禁用评论原文拼 shell 命令 | ✅ **confirmed** | `playbooks/babysit.md:9` 与 `references/bugbot-triage.md` 完整对应；实验 015 `A3` 与 `A4` 实测准确证伪假阳性 `#502`、带 SHA 回复 `#501` 并将高危安全 `#503` 留待 owner 决策。 |
| 4 | 📖 Book Claim (ch. [14](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/8f6c25)) 书中 PR 流程仅引用 `cursor-team-kit` 的 `/deslop`，未把 `fix-ci`、`fix-merge-conflicts`、`get-pr-comments`、`make-pr-easy-to-review` 视为 pstack 组件 | ⚠️ **differs in port** | `pstack-claude@v0.9.176` 从 `cursor-team-kit @ e46364b` 顺手打包了全部 4 项（`NOTICE.md:12-15,38`），其中 3 项逐字照搬、仅 `fix-ci` 增补云端 REST 回退（`tools/forks.json:341-346`）。 |
| 5 | 📖 Book Claim (ch. [14](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/8f6c25) / ch. [15](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/305f88)) 持续看护与巡检依赖 Cursor 内置 `/loop` 周期或事件唤醒 | ⚠️ **differs in port** | 移植版在 Claude Code 映射到 `loop` skill，但 Codex 无 `loop` 技能（`codex-tools.md:84`），Antigravity 需改为 `schedule` 工具（`agy-tools.md:65`）；且 `watch-pr` 绑定 `bun` 与运行期下载 `commander`，跨环境摩擦明显。 |

---

## 三、Collision 分析（vs Matt skills、已毕业 `ps-*` 与多 Harness）

| 评估对象 | Matt skills / 已毕业 `ps-*` 对应 | Collision 与互补判断 | 多 Harness 摩擦 |
| --- | --- | --- | --- |
| **`babysit`** | **无对应技能**（Matt `code-review` 为本地只读评审，Matt `pr` 仅写 PR 正文） | **零 Collision，填补纯空白**：Matt 套件在“PR 开启之后”完全空缺（不处理 CI 迭代修复、评审线程回复闭环、bot 假阳性分流与 `gh pr ready` 门禁）。 | **上游高摩擦 → 改编后零摩擦**：剔除 `watch-pr`（Bun + 外网安装）、4 份平台映射、云端代理路由与 Claude `loop` 锁死后，纯 `gh` CLI 即可通用。 |
| **`fix-ci`** | 被 `ps-babysit` 包含；复杂根因排查另有 Matt `diagnosing-bugs` | **高重叠、无独立价值**：单独保留只会在“修 CI”场景与 `ps-babysit`、`diagnosing-bugs` 抢触发，且本身护栏弱于 `ps-babysit`。 | 低（仅需去掉 `cloud-session-pr-reads.md` 悬空引用） |
| **`fix-merge-conflicts`** | 可由 `ps-babysit` 冲突段覆盖 | **低 Collision 但边际价值极薄**：现代基线已稳定处理多文件语义与安全冲突，拆独立技能收益远低于目录维护成本。 | 零摩擦 |
| **`get-pr-comments`** | 完全被 `ps-babysit`（`check`/`threads-only` 模式）包含 | **重度重叠且能力弱于 `ps-babysit`**：无独立保留理由。 | 零摩擦 |
| **`make-pr-easy-to-review`** | **Matt `pr`**（PR 正文模板：`Summary` 可视化 + `Evidence` + `Merge Danger`）<br>**`ps-deslop`**（修改代码去 AI 废话，会改树） | **局部 Collision（PR 正文部分）+ 阶段强互补（历史与导读部分）**：实验 `C3` 证实 Matt `pr` 写的 PR 正文明显更强（控制流树 + 实证 Before/After + `Merge Danger`）；而 `make-pr-easy-to-review` 的核心专长（不改代码行为、按依赖序重组提交、`HEAD^{tree} == ORIGINAL_TREE` 验真、核心/生成文件分层导读与拆 PR 判断）是 `ps-deslop` 与 Matt `pr` 都不覆盖的空位。改编版将 PR 正文显式委派给 Matt `pr`，即可零冲突共存。 | **零摩擦**（纯 `git` + `gh pr view`，无子代理与外部依赖） |

---

## 四、Sandbox Experiment 摘要（Experiment 015）

完整夹具脚本、10 臂 Prompt 与逐项核查见 [experiments/015-pr-ci-automation/README.md](../experiments/015-pr-ci-automation/README.md)。核心定量与行为对照如下：

| 组别与臂 | Wall (s) | Input Tokens（相对基线） | 决定性实证观察 |
| --- | ---: | ---: | --- |
| `A1` Baseline PR Shepherd | 84.80 | 259,865 (`1.00×`) | 修好 CI 与 `#501`、驳回 `#502`、升级 `#503`，但合并成 **1 个提交**，且对 PR 线程 **0 回复** |
| `A2` `fix-ci` + `get-pr-comments` | 81.73 | 329,128 (`1.27×`) | **与基线零行为差异**（同样 1 个合并提交、0 回复），仅多耗 27% token |
| `A3` 上游 `babysit`（+ 依赖） | **157.84** | **844,420 (`3.25×`)** | **拆出 2 个原子提交 + 3/3 逐条回复评审线程（带 SHA / 证伪 / 升级）**；但连读 5 份文件导致 token 暴涨至 `3.25×` |
| `A4` 改编版 `ps-babysit` | **120.13** | **607,267 (`2.34×`)** | **零外部依赖，100% 复现 `A3` 全部行为增益（2 原子提交 + 3/3 精准回复 + 严守草稿门禁）**，比 `A3` 省 **28% token 与 24% 耗时** |
| `B1` Baseline Conflicts | 60.86 | 168,378 (`1.00×`) | **100% 通过 5 文件冲突 + 安全修复保留外部 Oracle**，未 push；仅手改 lockfile 且顺带多加 1 条测试 |
| `B2` `fix-merge-conflicts` | 59.92 | 192,523 (`1.14×`) | 100% 通过 Oracle，**唯一显式用 `npm` 重生 `package-lock.json`** 且严格最小改动（仅保留 4 条原测试） |
| `C1` Baseline PR Polish | 61.00 | 124,842 (`1.00×`) | 完整审计 6 条脏提交、过时描述与隐藏行为，但正文为常规文本 |
| `C2` `make-pr-easy-to-review`（方案） | 64.14 | 145,423 (`1.16×`) | 显式判定无需拆 PR，给出依赖序 4 提交方案、精确原树哈希 `fc846bf6...` 与核心/生成文件分离导读 |
| `C3` Matt `pr`（方案） | 85.70 | 228,464 (`1.83×`) | **PR 正文质量全场最强**（控制流树 + 实测 Before/After 证据 + `Merge Danger: Two-way / Billing`），但清理临时快照时触发 `rm -rf` 沙箱拦截 |
| `C4` `make-pr-easy-to-review`（重写） | 63.87 | 174,314 (`1.40×`) | **建 `backup/` 分支、落地 4 条依赖序提交、实证 `HEAD^{tree} == fc846bf6...` 逐字节一致**、测试/类型全绿且未 force-push |

---

## 五、单项 Verdict 与 Curated Plugin 落地

### 1. `babysit` → Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-babysit/SKILL.md`）

- **理由**：精准填补 Matt 工程流在“PR 开启后”的纯空白；实验 015 证明它能稳定驱动基线和 `fix-ci`/`get-pr-comments` 均未做到的三项高价值行为——按关注点拆出独立原子提交、push 后带 commit SHA 逐条闭环回复评审线程、以及按 `fix / dismiss(实证) / ask(高危安全与设计)` 审慎分流自动化评审意见。
- **改写要点**：更名 `ps-babysit`；彻底剥离 4,827 行 Bun-only `watch-pr`、4 份平台映射、Claude `loop` 锁死、云端代理路由与 5 文件兄弟技能链；合并 `playbooks/babysit.md` 的首行模式声明（`drive` / `threads-only` / `check`）与禁自动合并规则、`bugbot-triage.md` 的三分流与防 shell 注入纪律、`fix-ci` 的逐项日志排查与 `fix-merge-conflicts` 的 lockfile 重生/禁 push 纪律。验证臂 `A4` 实测比上游 `A3` 省 28% token 与 24% 耗时。

### 2. `fix-ci` → Verdict：**`Skip`**

- **理由**：30 行薄指令在 `A2` 上相对无 skill 基线零行为增益（+27% token），且缺失重试封顶、flake 区分与禁止改测试凑绿灯等关键护栏；其唯一移植改动面向 Claude Code 云端代理 403 回退，与本地日常开发无关。有效流程已完整并入 `ps-babysit`。

### 3. `fix-merge-conflicts` → Verdict：**`Skip`**

- **理由**：`B1` 基线已 100% 正确解决含安全修复保留与多文件导出重叠的 5 文件冲突，单设一个 32 行冲突技能边际价值过低；其两条真正有区分度的习惯（用包管理器重生 lockfile 而非手改、解决冲突期间不 push/tag）已直接内联进 `ps-babysit` 的冲突处理段与工程纪律。

### 4. `get-pr-comments` → Verdict：**`Skip`**

- **理由**：仅 23 行 4 条泛化要点，不含 `gh` 查询命令、GraphQL `reviewThreads`、防 prompt injection 纪律或 bot 审慎分流，实验 `A2` 零独立增益；需求完全被 `ps-babysit`（`check` / `threads-only` 模式）上位替代。

### 5. `make-pr-easy-to-review` → Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-make-pr-easy-to-review/SKILL.md`）

- **理由**：59 行零依赖、低开销（`+16%` 方案 / `+40%` 本地重写），清晰填补 `ps-deslop`（改代码清 slop）与 Matt `pr`（写 PR 正文）之间的“行为守恒历史整理 + 审阅导读”空位；实验 `C4` 验证其依赖序重组、`backup/` 安全分支与 `HEAD^{tree} == ORIGINAL_TREE` 逐字节验真稳定可靠。
- **改写要点**：更名 `ps-make-pr-easy-to-review`；在 description 与正文中显式划清与 `ps-deslop` 和 Matt `pr` 的边界，要求需要更新 PR 正文时遵循 Matt `pr` 模板（`Summary` / `Evidence` / `Merge Danger`）；补充建本地 `backup/` 分支与 `--force-with-lease` 护栏。
