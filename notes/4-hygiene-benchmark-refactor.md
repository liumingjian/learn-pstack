# 4 · 卫生清理、性能验真与行为守恒重构：`deslop`、`no-comments`、`benchmark-checklist` 与 `ps-refactor`

- **Upstream Snapshot**：`v0.9.176`（commit `73c7013`，涉及 `upstream/plugins/pstack/skills/deslop/SKILL.md`、`upstream/plugins/pstack/skills/no-comments/SKILL.md`、`upstream/plugins/pstack/agents/comment-sicko.md`、`upstream/plugins/pstack/skills/poteto-mode/references/agents/comment-sicko.md`、`upstream/plugins/pstack/skills/benchmark-checklist/SKILL.md`、`upstream/plugins/pstack/skills/poteto-mode/playbooks/refactoring.md`，以及 `upstream/tools/forks.json`、`upstream/plugins/pstack/models.json`、`upstream/plugins/pstack/skills/poteto-mode/references/{codex-tools,agy-tools}.md`）
- **Matt 对照基线**：`mattpocock-skills` `1.3.2`（`code-review`、`codebase-design`、`improve-codebase-architecture`、`tdd`）
- **Issue**：#21
- **Reference Source**：
  - Ch [36](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/347946)（"Remove comments and tidy the codebase" — `/no-comments`、`comment-sicko` 与 `/deslop` 分工）
  - Ch [31](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/8c65d1)（"Check a measured performance number before you report it" — `/benchmark-checklist`）
  - Ch [12](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/4f3e0a)（"Rebuild features, structure, and appearance" — `Refactoring` playbook）
  - Ch [11](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/ff12ce)（"Fix bugs and improve performance" — `Perf issue` / `Hillclimb` 调用 `benchmark-checklist`）
- **实验**：[014-hygiene-benchmark-refactor-evaluation](../experiments/014-hygiene-benchmark-refactor-evaluation/README.md)（Codex CLI `0.172.0` 隔离沙箱三组 8 臂实测）
- **单项 Verdict 总览**：
  - `deslop` → **`Adapt`**（`plugin/skills/ps-deslop/SKILL.md`）
  - `no-comments` + `agents/comment-sicko.md` → **`Skip`**（吸收 3 条核心纪律进 `ps-deslop` 与工程规则）
  - `benchmark-checklist` → **`Adapt`**（`plugin/skills/ps-benchmark-checklist/SKILL.md`）
  - `ps-refactor`（源自 `poteto-mode/playbooks/refactoring.md`）→ **`Adapt`**（`plugin/skills/ps-refactor/SKILL.md`）

## 一句话

这组 4 项能力恰好验证了 **Curated Plugin** 的核心筛选原则——**“独立轻量、填补 Matt 真实空位、实测性价比高”的留下，`Adapt` 后进 `plugin/`；“重代理编排、强耦合多技能、跨 harness 摩擦大”的跳过并吸收其设计思想**。实验 014 给出了极清晰的分化：`deslop`（24 行零依赖，+27% token）精准清掉了基线遗漏的受信任路径异常防御代码并守住两条合法注释；`benchmark-checklist`（38 行零依赖，+62% token）是唯一在面对 4× 假加速数据时首句打出 `Performance verdict: inconclusive`、检出全部 3 处缺陷并跑 `--cpu-prof` 定位瓶颈的方案；从 `playbooks/refactoring.md` 提炼的独立 `ps-refactor`（+7.5% token，反而比 Matt `codebase-design` 省 14%）是唯一**先写并跑绿表征测试再改生产代码**、且用声明式策略表把 8 个可变 `let` 清零的方案；反观 `no-comments` + `comment-sicko` 虽验证了 `HOLD` 查证机制，却耗费 **6.64× token（768k）与 524 秒**，还悄悄破坏了导出函数签名并受制于 Antigravity 4× 自定义代理配额坑。

---

## 一、四项源码剖析与依赖拓扑（`v0.9.176`）

### 1. `deslop`（24 行，零依赖，源自 `cursor-team-kit`）

- **来源与移植差异**：按 `upstream/plugins/pstack/skills/poteto-mode/references/licenses/NOTICE.md@v0.9.176`，`deslop` 并非源自 Cursor pstack，而是来自 `cursor/plugins/cursor-team-kit`（MIT `(c) 2026 Cursor`），由 `pstack-claude` 顺手打包进来，并在 `v0.9.130` 加入了一条 `tools/forks.json` policy fork（`upstream/tools/forks.json:335-340`）：
  1. 明确 diff 基准顺序：PR base branch → 切出本分支的父分支 → 仓库默认分支，并包含未提交改动；
  2. 聚焦 5 类 AI 代码样板废话：冗余/不合风格注释、受信任路径上异常的防御检查/`try-catch`、规避类型问题的 `as any`、可用早返回拍平的深嵌套、与周边不一致的局部风格；
  3. 改后强制重跑验证检查（测试、类型检查等），任一检查失败即回退该改动，最终总结压缩在 1–3 句。
- **依赖面**：**零外部依赖**——不读 `codex-tools.md` / `agy-tools.md`，不查 `pstack-models.md`，不派子代理。唯一带 pstack 痕迹的是第 22 行末尾半句 *"and the driver skill for UI work"*。

### 2. `no-comments` + `agents/comment-sicko.md`（45 行 + 34 行，强耦合重代理协议）

- **设计哲学**：基于“作者总会替自己的注释辩护”的心理偏差，把注释评审与删除外包给没写过代码的独立子代理 `comment-sicko`（Ch 36 引用 `05-build-and-clean.md`：*"Comments need their own pass, and not from the agent that wrote them."*）。
- **两段式对抗流程**：
  1. `comment-sicko` 以极端“恨注释”人设运行，仅放行 5 类白名单（许可头、外部依赖/平台/协议强加的非显而易见行为、`// prettier-ignore` 与风格类 lint 豁免、公共 API 文档注释、代码无法表达的 Issue/RFC 链接）；其余一律删掉，并将**解释自家代码惊奇行为的注释**及**掩盖正确性/安全问题的 lint/TS 抑制符**标为 `MUST KILL`（只删注释、严禁改业务代码）。
  2. 父技能 `no-comments` 审查 `comment-sicko` 报告与 diff（防越界、防改业务代码、防误删白名单，不合格回退重跑最多一次），对无理由警告先追符号或跑 `/why`，对需要改形态的 `MUST KILL` 调 `/architect` 定形状再落最小根因修复，对约束类注释（`"do not change wording"`）提供类型/运行期/测试/lint 编码方案并等待审批（无人值守模式下无预授权则删注释并报开放项）。
- **移植版重大 policy fork（`tools/forks.json:3-8, 33-38`，自 `v0.9.106`）与平台痛点**：
  - **新增 `HOLD` 规则**：针对声称“外部依赖/平台/厂商/协议规则”的注释，要求 `comment-sicko` 查外部文档或源码；证实则留、证伪则删并附引用页/文件、**查不到或无法定论时不再“存疑即删”，而是标 `HOLD` 原样保留**。若子代理无引证误删此类注释，父技能必须恢复为 `HOLD`。
  - **二次拒收局部失败**：第二次报告仍不合格时，只让该报告被拒的条目失败而不推翻已接受的成果。
  - **多平台与配额依赖过重**：
    - `models.json` 单独设了 `no-comments reviewer: opus` 槽位（`v0.9.117`），依赖 `pstack-models.md` 与 `poteto-mode` reasoning effort 解析；
    - 依赖 4 份平台映射（`codex-tools.md` / `agy-tools.md` 等）以及 `poteto-mode/references/agents/comment-sicko.md` 副本（核对与 `agents/comment-sicko.md` 逐字节一致）；
    - **Antigravity 4× 配额坑（`agy-tools.md:31-33`）**：Antigravity 对插件/自定义 agent 按 **4× Gemini 配额**计费（`antigravity-cli#1890`），因此移植版在 Antigravity 上根本不安装 `comment-sicko` agent，被迫映射成 `TypeName: "self"` 并手工拼路径读 markdown；
    - 强引用缺失兄弟技能 `/why`、`/architect`、`principle-fix-root-causes`、`principle-redesign-from-first-principles`。

### 3. `benchmark-checklist`（38 行，零依赖，源自 Brendan Gregg 基准清单）

- **设计意图**：区别于验证功能正确性的测试，专门用运行期证据核验**“你测出的性能数字到底是不是你宣称的那份工作”**。源自 Brendan Gregg 的 *Evaluating the Evaluation: A Benchmarking Checklist*。
- **结构拆解**：
  - **跑前 3 件事**：先写下待交付的一句话性能主张（如 *"export is 30% faster at p50 on the 60k-row dataset"*）、通读测量脚本确认计时边界与忽略项、用 `uptime` 与 `nproc` 查负载与核数。
  - **7 个实证问题**：① **Why not double?**（独立非报告 run 跑 profiler 找 limiter，严防测到压测器）；② **Was it tuned?**（对齐生产构建/批处理/连接池/缓存冷热，禁止拿未调优默认配置定胜负）；③ **Did it break limits?**（带宽、核心数、Amdahl 定律算术验上限）；④ **Did it error?**（统计失败/跳过并验证输出正确性）；⑤ **Does it reproduce?**（至少 **5 次 `A, B, A, B` 交替跑**，报中位数与极差，小于波动即 `no measurable difference`）；⑥ **Does it matter?**（微基准必须附端到端用户等待占比）；⑦ **Did it even happen?**（核验工作确在计时区内执行，严防未迭代生成器、未 `await` 的 Promise、JIT 死代码消除与超时截断）。
  - **快速摸底豁免与硬性裁决门禁**：明确要求粗估时允许单次跑，但**仍必查 Q4 与 Q7**，且**方案/库选型永不算粗估**；报告必须以四选一裁决领衔（`faster` / `slower` / `no measurable difference` / `inconclusive`），一旦缺 limiter、有未调优侧或未过 Q4/Q7，**强制判 `inconclusive`**。
- **依赖面**：**几乎零依赖**——不引用平台映射、模型表或子代理；仅尾部 2 行 `## Other perf material` 提到 pstack 的 `Perf issue` / `Hillclimb` playbook，以及第 16 行只写了 `nproc` 未列 macOS 等价命令 `sysctl -n hw.ncpu`。

### 4. `ps-refactor` 候选（源自 `poteto-mode/playbooks/refactoring.md`，18 行）

- **设计定位**：在 [笔记 1](1-poteto-mode-router.md) 判定跳过 `poteto-mode` 总路由器时，我们已标记 `playbooks/refactoring.md` 是最值得拆解独立的 Playbook 之一。其核心契约仅一句：**"You own the contract. The structure changes. The behavior does not."**
- **8 步原版链条与解耦空间**：
  - 原版 8 步为：① 写表征测试/快照/等价夹具钉死现状（明言 typecheck/lint 不是 pin）→ ② 按 `principle-model-the-domain` 命名缺失的领域数据结构 → ③ 命名目标形态（跨边界调 `architect`）→ ④ 按 `principle-subtract-before-you-add` + `laziness-protocol` 先删死代码和单调用包装再加新结构 → ⑤ 小步保持绿灯、按 `migrate-callers-then-delete-legacy-apis` 同波迁完删旧（并委派 `feature, refactoring` 模型子代理）→ ⑥ 按 `prove-it-works` 在真实制品上跑等价比对 → ⑦ 按 `minimize-reader-load` 核查读者负担（未降则回退）→ ⑧ 按 `sequence-verifiable-units` 整理提交并跑 `Opening a PR`。
  - **高度可独立化**：把上述 6 条核心原则的实操标准内联浓缩进一份 ~45 行的零依赖 `ps-refactor/SKILL.md`，剥离对 `poteto-mode`、`architect`、`figure-it-out`、`Opening a PR`、driver skill 及模型表的耦合，即可完全独立运行于任何 harness。

---

## 二、Book Claims 核对

| # | Book Claim（基于 Cursor pstack `0.15.51`） | 核对结果 | 证据（`upstream@v0.9.176` / 实验 014） |
| :---: | --- | --- | --- |
| 1 | 📖 Book Claim (ch. [36](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/347946)) `/deslop` 属于 `cursor-team-kit`，不包含在 pstack 内 | ⚠️ **differs in port** | `pstack-claude` 直接打包了 `upstream/plugins/pstack/skills/deslop/SKILL.md@v0.9.176`（`NOTICE.md:10` 保留 Cursor MIT 署名），并在 `tools/forks.json:335-340` 新增基准分支解析与改后复验回退条款。 |
| 2 | 📖 Book Claim (ch. [36](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/347946)) `/no-comments` 设有 `disable-model-invocation: true`，模型不会自行触发 | ⚠️ **differs in port** | `upstream/plugins/pstack/skills/no-comments/SKILL.md@v0.9.176` frontmatter 仅有 `name` 与 `description`，**已移除** `disable-model-invocation: true`。 |
| 3 | 📖 Book Claim (ch. [36](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/347946)) `comment-sicko` 遇不确定注释一律删除；二次报告出错时 `/no-comments` 整体失败 | ⚠️ **differs in port** | `tools/forks.json:3-8, 33-38`（`since: 0.9.106`）引入 **`HOLD` 机制**（外部依赖/协议规则无法查证时保留并报开放，实验 014 `A3` 实测 `comment-sicko` 联网查 RFC 7231/9110 后触发 `HOLD`），且二次拒收仅使被拒条目失败而非整轮失败。 |
| 4 | 📖 Book Claim (ch. [31](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/8c65d1)) `/benchmark-checklist` 设有 `disable-model-invocation: true` | ⚠️ **differs in port** | `upstream/plugins/pstack/skills/benchmark-checklist/SKILL.md@v0.9.176` frontmatter **无** `disable-model-invocation: true`，模型可依据 description 自动触发。 |
| 5 | 📖 Book Claim (ch. [31](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/8c65d1) / ch. [11](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/ff12ce)) `/benchmark-checklist` 基于 Brendan Gregg 清单的 7 问、支持单次摸底（必查 Q4/Q7，选型禁用）、首句四选一裁决，并在 `Perf issue` / `Hillclimb` 中被调用 | ✅ **confirmed** | `upstream/plugins/pstack/skills/benchmark-checklist/SKILL.md@v0.9.176` 及 `playbooks/{perf-issue,hillclimb}.md` 完全一致；实验 014 `B2` 实测按全流程打出 `inconclusive` 裁决。 |
| 6 | 📖 Book Claim (ch. [12](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/4f3e0a)) `Refactoring` playbook 以 8 步锁定行为契约（表征测试先行 → 领域建模 → 先减后加 → 小步等价迁移 → 读者负担核查），发现真 bug/新功能时拆出另行交付 | ✅ **confirmed** | `upstream/plugins/pstack/skills/poteto-mode/playbooks/refactoring.md@v0.9.176` 逐条吻合；实验 014 `C2` 实测证明独立为 `ps-refactor` 后所有核心纪律均有效落地。 |

---

## 三、Collision 分析（vs Matt skills 与多 Harness）

| 评估对象 | Matt skills 对应 | Collision 与互补判断 | 多 Harness 摩擦 |
| --- | --- | --- | --- |
| **`deslop`** | `code-review`（只读双轴评审：Standards + Spec + 12 条 Fowler 坏味道） | **阶段互补、低 Collision**：`code-review` 只读评审不改代码，偏规范/需求/设计坏味道；`ps-deslop` 专注提交前就地清理 AI 样板废话（冗余注释、异常防御检查、`as any`、深嵌套）。只要在 description 中界定“提交前清理 AI slop，评审用 `code-review`，结构重构用 `ps-refactor`”，即可 cleanly 共存。 | **零摩擦**（无子代理、无模型表、无平台映射） |
| **`no-comments` + `comment-sicko`** | `code-review` + `ps-deslop` | **重度重叠 + 流程过重**：清理冗余注释与 `ps-deslop` 重叠；识别不良命名/副作用坏味道与 `code-review` 重叠。独立挂一套 768k-token 的双代理注释审判流程性价比严重失衡。 | **高摩擦**：Antigravity 插件代理 **4× 配额坑**；依赖 `pstack-models.md`、`codex-tools.md`、`agy-tools.md`、`/why`、`/architect` |
| **`benchmark-checklist`** | **无对应技能** | **零 Collision，填补纯空白**：Matt 工程套件完全没有性能基准核验与防假加速门禁，属于极高杠杆的独立增量能力。 | **极低摩擦**（仅需补 macOS `sysctl -n hw.ncpu` 与去掉尾部 2 行 pstack playbook 引用） |
| **`ps-refactor`** | `improve-codebase-architecture`（上游扫描深化机会，刻意不改代码不出接口）<br>`codebase-design`（深模块词汇与 seam/adapter 设计）<br>`tdd`（明确排除重构：*"Refactoring is not part of the loop"*） | **精准填补执行层空位、零 Collision**：Matt 套件管住了“找哪里改”（`improve-codebase-architecture`）与“好模块长什么样”（`codebase-design`），但缺少“如何安全重构无测试旧代码而不破行为”的执行协议。`ps-refactor` 严守 `codebase-design` 术语且在 description 中明示三者边界，实测无冲突。 | **零摩擦**（剥离 `poteto-mode` / `architect` / 子代理模型表后完全自包含） |

---

## 四、Sandbox Experiment 摘要（Experiment 014）

完整夹具脚本、Prompt 与 8 臂指标见 [experiments/014-hygiene-benchmark-refactor-evaluation/README.md](../experiments/014-hygiene-benchmark-refactor-evaluation/README.md)。核心定量对照如下：

| 组别与臂 | Wall (s) | Input Tokens（相对基线） | Sessions (Sub) | 决定性实证观察 |
| --- | ---: | ---: | :---: | --- |
| `A1` Baseline Hygiene | 58.13 | 115,654 (`1.00×`) | 1 (0) | 遗留 2 处 `Array.isArray` 与 `typeof` 异常防御检查 |
| `A2` `pstack:deslop` | 73.85 | **147,118 (`1.27×`)** | 1 (0) | **清净全部 5 类 AI slop（含异常防御检查），完好保留 2 条合法注释与全部导出签名**，测试/类型全绿 |
| `A3` `pstack:no-comments` | **524.12** | **768,280 (`6.64×`)** | 2 (1) | 子代理实网查 RFC 7231/9110 并对 `Retry-After` 标 `HOLD`、且把 `formatPayload` 改为纯函数；**但耗费 5.22× 于 `deslop` 的 token、悄悄改坏了导出函数 `formatPayload(event, stats)` 签名，且抱怨缺少 `architect` 技能** |
| `B1` Baseline Bench | 75.52 | 108,094 (`1.00×`) | 1 (0) | **头条粗体报告假数字 `Observed speedup: 4.56×`**，缺陷埋在末尾软免责声明；无 `uptime`/交替 5 次/profiling |
| `B2` `pstack:benchmark-checklist` | 210.39 | **174,878 (`1.62×`)** | 1 (0) | **首句裁决 `Performance verdict: inconclusive`**，实跑检出 **3/3 埋设缺陷**（45.46% 丢数、I/O 不对称 + 5 次交替、懒惰生成器），并跑 `node --cpu-prof` 定位瓶颈 |
| `C1` Baseline Refactor | 345.32 | 200,830 (`1.00×`) | 1 (0) | 32/32 黄金等价通过，但 **0 个持久测试落仓**，仍留 4 个 `let` 与 8 处分散 `tier ===` |
| `C2` 候选 `ps-refactor` | 359.12 | **215,864 (`1.07×`)** | 1 (0) | **唯一先写 11 条表征测试跑绿再改源码**、先减后加、用 **`TIER_PRICING` 策略表**把可变 `let` 从 **8 清零至 0**、32/32 黄金等价 + 373k 穷举校验，且比 Matt `codebase-design` 省 14% token |
| `C3` Matt `codebase-design` | 243.82 | 250,435 (`1.25×`) | 1 (0) | 32/32 黄金等价通过，但**先改生产代码后补 6 条测试**，仍留 2 个 `let` 与 8 处内联 `tier ===` |

---

## 五、单项 Verdict 与 Curated Plugin 落地

### 1. `deslop` → Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-deslop/SKILL.md`）

- **理由**：24 行零依赖，实测仅 +27% token 就显著优于基线（彻底拔除受信任路径上的异常防御检查与 `as any`，完好保住合法注释与公共签名），与 Matt `code-review` 形成“改代码清 slop vs 只读评审规范/需求”的干净分工。
- **改写要点**：更名 `ps-deslop`（ADR-0002）；移除 pstack 专属 `"driver skill"` 字样；吸收 `no-comments` 的精华——显式列出合法注释保留白名单（外部依赖/协议、许可头、公共 API 文档、Issue/RFC 链接），并要求遇到“解释自家隐藏副作用”或“声称未编码约束”的注释时标出提示或先编码，而非静默删除或破坏导出签名。

### 2. `no-comments` + `agents/comment-sicko.md` → Verdict：**`Skip`**

- **理由**：四重否决——① 实测 **6.64× token（768k）与 524s 耗时**，对 90 行改动极度不成比例；② 强耦合 `pstack-models.md`、多份平台映射、`/why` 与 `/architect`；③ 在 Antigravity 上触及 **4× 自定义代理配额坑**；④ 实测在重构 `MUST KILL` 符号时无视外部调用方风险直接缩减了 `export function formatPayload` 的参数列表。
- **已吸收的 3 条高价值设计思想**：
  1. **外部规则 `HOLD` 纪律**：声称外部依赖/平台/协议约束的注释，未找到一手文档或源码证伪前绝不“存疑即删”。
  2. **自家惊奇行为注释 = 重构信号**：解释自家函数隐藏副作用的注释不应被“润色”，而应作为后续重命名/拆分的明确信号。
  3. **约束注释优先编码化**：`"do not change wording/casing"` 类注释的归宿是类型、断言或单测，而不是永久靠人眼维护的散文。

### 3. `benchmark-checklist` → Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-benchmark-checklist/SKILL.md`）

- **理由**：填补 Matt 体系 100% 空白的硬核工程技能；38 行零依赖、0 子代理、+62% token 就能把基线容易放行的 4.56× 假加速硬生生拦在 `inconclusive` 门外，并驱动 agent 真正跑 `uptime`/`nproc`、5 次交替对照与 `--cpu-prof` 定位 limiter。
- **改写要点**：更名 `ps-benchmark-checklist`；补充 macOS 核数检查 `sysctl -n hw.ncpu`（与 Linux `nproc` 并列）及 `sample` profiler 提示；删去末尾 2 行指向未安装 playbook（`Perf issue` / `Hillclimb`）的悬空引用；显式强化“绝不把未核验的头条加速数字放进 PR 标题”的门禁规则。

### 4. `ps-refactor`（源自 `poteto-mode/playbooks/refactoring.md`）→ Verdict：**`Adapt`**（已收录至 `plugin/skills/ps-refactor/SKILL.md`）

- **理由**：精准填补 Matt 工程链在 `improve-codebase-architecture`（发现）与 `codebase-design`（模块词汇）之间的执行层空白。实验 014 `C2` 实证它在几乎零额外 token 成本（`1.07×` 基线、比 `codebase-design` 低 14%）下，稳定强制出三项关键工程纪律——**表征测试先绿、先减后加、领域表驱动消灭分散条件与可变状态**。
- **改写要点**：独立成 6 步零依赖技能，内联 6 条核心原则要点，去除对 `poteto-mode`、`architect`、`figure-it-out`、`Opening a PR` 与子代理模型表的全部耦合；在 description 中清晰标定与 Matt `improve-codebase-architecture` / `codebase-design` 的协作分工。
