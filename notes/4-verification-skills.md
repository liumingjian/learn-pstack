# 4 · 验证家族深度评估：`create/maintain-verification-skill` 与 `create/maintain-formal-verification-skill`

- **Upstream Snapshot**：`v0.9.176`（commit `73c7013`，`upstream/plugins/pstack/skills/{create-verification-skill,maintain-verification-skill,create-formal-verification-skill,maintain-formal-verification-skill}/SKILL.md`、`create-verification-skill/references/feature-map-example/*`、`statechart/SKILL.md`、`poteto-mode/references/{codex-tools,agy-tools}.md`、`upstream/tools/forks.json`）
- **Matt 对照基线**：`mattpocock-skills` `1.3.2`（`skills/engineering/{tdd,diagnosing-bugs}/SKILL.md`、`skills/productivity/writing-for-agents/SKILL.md`）
- **Issue**：#20
- **Reference Source**：Ch [27](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/9884cb)（`/create-verification-skill` & `/maintain-verification-skill`）、Ch [45](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/c9901e)（Guide 1：优先构建 verification skill）、Ch [28-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/090a0b) / [28-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/090a0b-2)（`/create-formal-verification-skill`）、Ch [29-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/a8d5f5) / [29-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/a8d5f5-2)（`/maintain-formal-verification-skill`）；书中依据 Cursor pstack `0.15.51`
- **实验**：[013-verification-skills-evaluation](../experiments/013-verification-skills-evaluation/README.md)（Codex CLI `0.172.0` 隔离沙箱 7 臂：Part A 应用驱动技能生成 `1a`/`1b`/`1c` + Part B 离线无外部 prover 形式化验证 `2a`/`2b` + Part C 漂移审计 `3a`/`3b`）
- **Verdict（逐个判定）**：
  - `create-verification-skill` → **`Adapt`** → [`plugin/skills/ps-create-verification-skill/SKILL.md`](../plugin/skills/ps-create-verification-skill/SKILL.md)（去除跨平台映射与 `/maintain-verification-skill` 悬空依赖，显式规范 `.agents/skills/verify/` 与沙箱回退，并内嵌轻量 Audit Mode）
  - `maintain-verification-skill` → **`Skip`**（强制按 feature 并发起 subagent 在小项目上造成 3.2× 输入 token 与 4.2× 耗时浪费，且假设每日自动 PR 流程；核心三分类分流与单协调者实测纪律已折叠吸收进 `ps-create-verification-skill` Audit Mode）
  - `create-formal-verification-skill` → **`Adapt`** → [`plugin/skills/ps-create-formal-verification-skill/SKILL.md`](../plugin/skills/ps-create-formal-verification-skill/SKILL.md)（保留七大质量门槛与变异击杀纪律，改为「本地已装 prover 优先 → 无外部 prover 直接对真实生产代码构建零依赖有界穷举/属性检查器」，去除 TLA+ 默认偏置与 `/statechart` 联网耦合，并内嵌 Sync Mode）
  - `maintain-formal-verification-skill` → **`Skip`**（仅对独立语言 `.tla`/`.lean` 规格的频繁维护才值独立常驻槽位；当检查器直接运行于生产代码时，其 `sync commit` diff、按代码更新与通过后变异击杀/失败后逐步回放协议已吸收进 `ps-create-formal-verification-skill` Sync Mode）

## 一句话

`pstack` 的验证家族由两对“生成 + 维护”元技能（meta-skills）组成：**应用驱动对**（`create/maintain-verification-skill`）让代理像真实用户一样启动并操作应用、沉淀 Feature Map 与可复用驱动 CLI；**形式化验证对**（`create/maintain-formal-verification-skill`）则面向测试难以触达的并发/状态机/重试不变量，通过有界穷举或证明捕获隐蔽缺陷。静态审计与 7 臂 Codex 沙箱实验给出清晰分化：**两个 `create-*` 技能精准填补了 Matt skills 的空白**（Matt `tdd` 测代码 seam，Matt `diagnosing-bugs` 只建一次性排障回路并在结束时删除），经去耦合与本地化改造后分别以 `ps-create-verification-skill`（耗时最短、仅 6 命令、内置 Audit Mode）和 `ps-create-formal-verification-skill`（耗时从 600s 超时压到 **197.6s**、输入 token **-48.5%**、离线直接对生产代码穷举 1,109 调度并额外挖出 3 类并发 bug）毕业；而**两个 `maintain-*` 技能在个人/小团队本地 harness 下不值得单独占用常驻技能槽位**——`maintain-verification-skill` 的每 feature 扇出在 3-feature 仓库上烧掉 **801k tokens / 588s**（单线程 Audit Mode 仅用 **248k tokens / 140s** 就达成同等 100% 分流精度），`maintain-formal-verification-skill` 的核心反漂移纪律也完全可以作为 Sync Mode 内嵌进生成与项目技能中。

---

## 一、静态与移植审计（`upstream@v0.9.176`）

### 1. 版本演化与 `forks.json` 核查

- **未在 `v0.9.140` 瘦身中改动**：检视 `upstream` git 历史，四个验证技能均**未被 `v0.9.140` 瘦身触及**。`create/maintain-formal-verification-skill` 于 `v0.9.94`（`49b6850`，同步 Cursor `v0.15.27`）引入；四者最后一次功能同步是 `v0.9.105`（`1b01ed1`，Cursor `v0.15.35`）；此后仅在 `e66f85f` 追加了一行 Antigravity `agy-tools.md` 引导。
- **`forks.json` 仅分叉 1 处**：`upstream/tools/forks.json:27-32` 仅对 `create-verification-skill/SKILL.md` 声明了 `port-feature`（自 `0.9.29` 起）——将生成技能命名为 `verify`（`.claude/skills/verify/`）而非 Cursor pstack 的 `verify-<app>`，专门为了覆盖 Claude Code 2.1.200+ 内置的仅用户可调 `/verify`，使 playbook 能自动调用项目驱动技能。
- **全部移除 `disable-model-invocation: true`**：四个 `SKILL.md` frontmatter 仅保留 `name` 与 `description`，与 Zenn 书所称“全部设为 `disable-model-invocation: true`”存在移植分叉。
- **零 `.cursor/` 残留，但存在强耦合前导与悬空跨技能引用**：
  - 四个文件顶部均硬编码 4 行平台映射指针（`codex-tools.md`、`copilot-tools.md`、`muse-tools.md`、`agy-tools.md`），脱离整包安装即失效；
  - `create-verification-skill/SKILL.md:51` 硬指向 `/maintain-verification-skill`；
  - `create-formal-verification-skill/SKILL.md:42,50` 硬指向 `../statechart/SKILL.md`（且 `statechart/SKILL.md:20` 首次运行需联网通过 `mise` 安装 TLC 与 Java）及 `/maintain-formal-verification-skill`。

### 2. `codex-tools.md` / `agy-tools.md` 漂移与 Codex 沙箱实测摩擦

- **路径指令不对称**：`agy-tools.md:91-94` 明确给出 `.agents/skills/verify/` 与 `.agents/skills/<area>/`；但 `codex-tools.md:97-100` 只含糊写道 *"write it to Codex's project-skill location instead"*，未点名 `.agents/skills/`。
- **`codex-tools.md` 扇出表遗漏**：`maintain-verification-skill/SKILL.md:36` 强制为每个 feature 文件并发起 1 个只读 subagent，但 `codex-tools.md:26` 的 `fan-out skills` 降级清单（`interrogate`, `why`, `how`, `arena`, `reflect`）**漏掉了 `maintain-verification-skill`**（而列在里面的 `reflect` 早在 `v0.9.140` 就去掉了扇出）。
- **Codex `workspace-write` 对 `.agents/` 的只读保护（实验 013 实证）**：在 Codex `0.172.0` 下，即使仓库里尚不存在 `.agents/` 目录，`workspace-write` 沙箱也会拦截 `mkdir -p .agents/skills/...` 与对已有 `.agents/skills/verify/` 的原地编辑。这导致 `1b`、`2a` 被迫回退至 `.claude/skills/`（但 `codex-tools.md:106` 明确指出 Codex 不会自动发现 `.claude/skills/`），而 `3a`（维护审计）直接被迫以 `Outcome: blocked` 结束并把补丁吐到 `/tmp/*.patch`。

### 3. 形式化验证工具链的本地现实

在日常开发机上抽查主流形式化验证二进制：`node`、`python3`、`java`、`mise` 已装，而 **`tlc`、`lean`、`z3`、`cargo-kani` 全部缺失**。虽然 `pstack-claude` 仓库自身在 `upstream/tla/PiScheduler.tla` 与 `upstream/lean/` 狗食了 TLA+ 和 Lean，但对普通 JS/TS/Go/Python 项目而言，上游 `create-formal-verification-skill/SKILL.md:26` 把 TLA+ 设为跨语言并发默认并耦合 `/statechart`（需联网 `mise` 装 TLC），在离线或零额外安装要求下会制造明显启动摩擦——实测 `2a` 耗费多轮命令搜寻本地 TLA+/SPIN/Maven 缓存才转向 Node 实现。

---

## 二、两对技能的核心设计拆解

### 1. 应用驱动对：`create-verification-skill` & `maintain-verification-skill`（Ch 27 / Ch 45）

- **`create-verification-skill`（51 行 + `references/feature-map-example/` 3 份范例）**的核心工程思想极其扎实：
  1. **先问代码，不问人**（Surface / Run / Drive / Observe / Isolate 五问；构建/启动损坏必须先修或精确汇报，绝不对损坏基线生成假流程）。
  2. **6 段式无占位符 `SKILL.md`**：`Launch`（从空数据目录到达*可用*状态，**Ready ≠ 进程响应**）、`Doctor`（只读诊断：进程、版本/源码指纹、归属端口、认证/数据有效）、`Drive`（稳定句柄如 CLI/路由/ARIA/`data-*`，禁用坐标与 Tab 序）、`Evidence`（真实用户路径 + 二次读取确认持久化副作用，禁走内部 setter 或测试后门）、`Cleanup`（只杀自己起的 PID，**严禁按进程名 kill**，且清理绝不能删掉证据）、`Helpers`（把重复操作沉淀为可执行驱动 CLI，对应 Ch 45 的 *Build the Lever*）。
  3. **Feature Map（物化记忆）**：`features/README.md` + 3–5 份用户视角 feature 文件，固定 4 个 H2（`Sub-features`、`How to get to it (user POV)`、`Driving it with <harness>`、`Gotchas`）。强调**多入口覆盖原则**与**前置数据缺失即报失败、绝不弱化测试路径**。
  4. **交付前自证闭环**：必须端到端跑完一次（Launch → Doctor → 驱动 1 项 feature → 留证 → Cleanup → 确认证据仍在），未跑过的技能只是草稿。
- **`maintain-verification-skill`（46 行）**的亮点与短板同样鲜明：
  - **亮点**：3 种显式结果（`clean` / `changed` / `blocked`）、严格编辑边界（只改验证目录、**绝不改产品代码**）、三分类分流（文档漂移改 map / harness 缺口修脚本并复测 / 产品回归如实汇报、绝不改文档粉饰）、**协调者独享串行实测**（并发读源码不冲突，但多代理并发操作同一应用实例会污染状态与证据）。
  - **短板**：Step 2 无条件按 feature 文件数扇出并行 subagent（在 3–5 个 feature 的常见仓库里得不偿失），Step 6 强假设自动提单 PR（面向 Ch 27 / Ch 45 中的 Dr Eggbot + Cursor Cloud Agents 每日定时任务）。

### 2. 形式化验证对：`create-formal-verification-skill` & `maintain-formal-verification-skill`（Ch 28 / Ch 29）

- **`create-formal-verification-skill`（50 行）**浓缩了 7 条高质量工程门槛：
  1. **True to the code**：模型/检查器每一步对应真实文件函数与真实原子边界（不可把两次独立 I/O 合并成一步）。
  2. **Able to fail**：*“A check that you have never seen fail proves nothing.”* 交付前必须在临时副本上故意破坏真实代码守卫，证明检查器确实转红，再恢复确认基线。
  3. **Findings stay findings**：发现当前代码违约即用代码术语报告反例，**绝不削弱属性/模型凑通过，也不擅自修产品代码**。
  4. **Honest about scope**：明确边界、假设与**未覆盖范围**。
  5. **Readable without the tool**：一句话说清属性、一句话说清危害，反例用代码步骤描述。
  6. **Cheap to rerun**：单命令、锁定版本、足够快。
  7. **Kept in step with the code**：记录覆盖的文件/函数与最后确认一致的 **`sync commit`**；明确禁止命名 `verify` 或 `verify-*`。
- **`maintain-formal-verification-skill`（65 行）**针对“代码已改但独立规格未改，导致检查在旧代码描述上假通过”的致命陷阱，给出 4 类结果（`in sync` / `updated` / `bug` / `blocked`，其中 `updated` 与 `bug` 可并存）及三条硬纪律：① 按 `sync commit..HEAD` diff 追踪迁移函数与新增状态写入者；② **先按代码改模型再重跑（不看通过与否凑模型）**；③ 通过时必须对新代码做变异击杀验证，失败时必须逐行在真实代码上回放反例以区分漂移与真 bug。

---

## 三、Book Claims 核对表

| Book Claim | 核对状态 | 证据与差异说明 |
| --- | --- | --- |
| 📖 Book Claim (ch. `9884cb`, `090a0b`, `a8d5f5`): 四个验证技能均设置 `disable-model-invocation: true`，仅由用户显式呼出或 `/setup-pstack` 触发 | ⚠️ differs in port | `upstream/plugins/pstack/skills/{create,maintain}-{,formal-}verification-skill/SKILL.md@v0.9.176` frontmatter 均无 `disable-model-invocation` 字段（移植版统一移除，仅保留 `name` 与 `description`）。 |
| 📖 Book Claim (ch. `9884cb`, `c9901e`): `/create-verification-skill` 将项目验证技能生成在 `.cursor/skills/verify-<app>/`（而 Guide 曾误写为 `references/features/`） | ⚠️ differs in port | `upstream/plugins/pstack/skills/create-verification-skill/SKILL.md@v0.9.176`（及 `upstream/tools/forks.json:27-32`）改为 `.claude/skills/verify/`（目录结构仍是 `features/`），命名为 `verify` 以覆盖 Claude Code 2.1.200+ 内置 `/verify`；`agy-tools.md:91` 映射为 `.agents/skills/verify/`，而 `codex-tools.md:97` 未显式写出 `.agents/skills/`。 |
| 📖 Book Claim (ch. `9884cb`, `c9901e`): `/create-verification-skill` 先调研代码再写作，生成 6 段无占位符 `SKILL.md` + 4-H2 Feature Map + 驱动脚本，并端到端实跑一次确认清理后证据留存 | ✅ confirmed | `upstream/plugins/pstack/skills/create-verification-skill/SKILL.md@v0.9.176` 及 `references/feature-map-example/*` 与书一致；`experiments/013-verification-skills-evaluation` 臂 `1b` 完整产出 6 段 `SKILL.md`、5 份 Feature Map、`control.mjs` 并实证清理后留存 28 份证据。 |
| 📖 Book Claim (ch. `9884cb`, `c9901e`): `/maintain-verification-skill` 按 feature 并发起只读 subagent 读源码、仅由主代理串行实测、禁改产品代码、三分类分流并最多提 1 个 PR | ✅ confirmed | `upstream/plugins/pstack/skills/maintain-verification-skill/SKILL.md@v0.9.176` 完全一致；`experiments/013-verification-skills-evaluation` 臂 `3a` 实证拉起 3 个并行 subagent、串行实测、零改 `src/` 并精准区分文档漂移与产品回归，但同时暴露 801k tokens 高成本与 Codex `.agents/` 只读阻断。 |
| 📖 Book Claim (ch. `090a0b-2`, `a8d5f5`): 形式化验证技能示例命名为 `.cursor/skills/verify-note-save/SKILL.md` | ❌ refuted | `upstream/plugins/pstack/skills/create-formal-verification-skill/SKILL.md:40@v0.9.176` **明确禁止**使用 `verify` 或 `verify-` 前缀（*"Name the skill for the area, never `verify` or a `verify-` prefix"*），应命名为 `.claude/skills/<area>/SKILL.md`（跨平台为 `.agents/skills/<area>/SKILL.md`）；臂 `2a`/`2b` 均正确命名为 `task-lease`。 |
| 📖 Book Claim (ch. `090a0b-2`): `/create-formal-verification-skill` 以 TLA+ 为并发默认工具、引用 `/statechart` 解读结果、当目标语言无代码级 verifier 时改用生成输入测真实代码而非手写玩具模型，并用临时破坏验证可失败性 | ✅ confirmed | `upstream/plugins/pstack/skills/create-formal-verification-skill/SKILL.md@v0.9.176` 与书一致；`experiments/013-verification-skills-evaluation` 臂 `2a` 实证在无 TLC 离线环境下能转写 Node `AsyncLocalStorage` 调度器测真实代码并捕获 4 类并发 bug，但因前期搜寻 TLA+/SPIN 与 `rm -rf` 清理碰壁导致 600s 超时。 |
| 📖 Book Claim (ch. `a8d5f5`, `a8d5f5-2`): `/maintain-formal-verification-skill` 依赖 `sync commit` 追踪覆盖代码变更、先按代码更新再重跑、通过时变异击杀、失败时逐步回放反例区分漂移与真 bug | ✅ confirmed | `upstream/plugins/pstack/skills/maintain-formal-verification-skill/SKILL.md@v0.9.176` 逐条一致（65 行纯方法论，零 subagent 与外部脚本）。 |

---

## 四、与 Matt skills 的 Collision 与互补分析

### 1. 名称与触发 Collision

- **零同名 Collision**：`mattpocock-skills@1.3.2` 中不存在 `create-verification-skill`、`maintain-verification-skill`、`create-formal-verification-skill`、`maintain-formal-verification-skill` 或 `verify` / `qa` 同名技能。
- **职责边界清晰互补（非竞争）**：

| 维度 | Matt `tdd` (`1.3.2`) | Matt `diagnosing-bugs` (`1.3.2`) | `ps-create-verification-skill` (Adapt) | `ps-create-formal-verification-skill` (Adapt) |
| --- | --- | --- | --- | --- |
| **核心目标** | 公共 seam 处红→绿增量开发测试套件 | 针对*单个已报 bug* 构造紧致复现回路并定位根因 | 为仓库构建**持久化的端到端应用驱动技能 + Feature Map** | 针对测试难达的并发/状态机/重试不变量做**有界穷举或证明** |
| **验证资产寿命** | 持久（进仓库测试套件） | **一次性**（Phase 6 明确删除 throwaway harness） | **持久**（进仓库项目级 `verify` 技能与 `features/`） | **持久**（进仓库 `<area>` 技能 + `sync commit` 追踪） |
| **测试视角** | 代码公共接口/契约 | 围绕特定故障现象的最小复现 | 真实用户路径（启动、Doctor、操作、二次读取副作用、清理留证） | 穷举调度交错/输入空间，证明「作用域内无反例」或给出最短反例 |
| **反漂移机制** | CI 随 PR 运行 | 无（修完即转回归测试） | 内嵌 **Audit Mode**（三分类分流、禁改产品代码） | 内嵌 **Sync Mode**（`sync commit` diff、变异击杀、反例回放） |
| **与 Matt `writing-for-agents` 关系** | 互补 | 互补 | 遵循其渐进披露（`features/README.md` 索引按需加载）与零缓存冗余原则 | 遵循其高信噪比与单真源原则（合并 Sync Mode 省去常驻维护技能上下文开销） |

---

## 五、Sandbox Experiment 013 实证摘要

完整实验搭建、Prompt、7 臂数据与独立埋虫复跑结果见 [experiments/013-verification-skills-evaluation/README.md](../experiments/013-verification-skills-evaluation/README.md)。核心定量对比：

1. **Part A（生成应用驱动技能，`1a` vs `1b` vs `1c`）**：
   - `1a-baseline`（505.2k in / 458.5s / 27 命令）：未产出 Feature Map，无独立 `Doctor`，落盘于非标准 `skills/taskbox-verification/`，还白耗轮次尝试 `pip install` 跑 `skill-creator` 校验脚本。
   - `1b-pstack-create-verify`（356.1k in / 381.7s / 8 命令）：少用 29.5% token，完整产出 6 段 `SKILL.md` + 5 份 Feature Map + `control.mjs` + 28 份清理后留存证据；但尝试写 `.agents/skills/verify/` 被 Codex `workspace-write` 拦截而回退 `.claude/skills/verify/`，且末尾残留 `/maintain-verification-skill` 悬空引用。
   - `1c-adapted-ps-create-verify`（466.9k in / **345.3s** / **6 命令**）：耗时最快、命令最少，产出完整 4 份 Feature Map + 含源码 SHA-256 指纹与独立 supervisor 的 `control.mjs`，主动验证两实例并发隔离，内置 Maintenance 纪律无悬空引用，且在伪造「`createTask` 返回 201 不落盘」的埋虫复跑中通过二次 `list` 与磁盘 `snapshot` 精准捕获缺陷。
2. **Part B（离线无外部 prover 形式化验证，`2a` vs `2b`）**：
   - `2a-pstack-create-formal`（631.8k in / **600.0s 超时 `rc=-124`** / 15 命令）：先搜遍本机目录找 TLA+/TLC/SPIN，随后写出零依赖 Node `AsyncLocalStorage` 调度器，穷举 765 调度成功捕获双重认领 + 3 类额外并发 bug，但在最后一步变异击杀清理时因 `rm -rf` 被 Codex 护栏拦截而超时。
   - `2b-adapted-ps-create-formal`（**325.2k in (-48.5%)** / **197.6s (3.0× 提速)** / 12 命令 / **`rc=0`**）：单步探活后立即构建零依赖确定性文件系统调度器，不到 1 秒穷举 **1,109 条完整调度**（最高 3 并发操作），捕获 **928 条违约路径**（含双重认领及 3 类跨操作全文件覆盖缺陷），并干净完成临时副本变异击杀证明、`src/` 零改动与 `npm test` 复跑。
3. **Part C（漂移与回归审计，`3a` vs `3b`）**：
   - `3a-pstack-maintain-verify`（801.3k in / 588.1s / **3 个并行 subagent** / 35 命令）：精准捕获 2 处文档漂移 + 1 处真实产品回归并严守零改 `src/`，但 3 个 subagent 各自烧掉 ~106k tokens 重复读同一批小文件；且因 Codex `.agents/` 只读而被迫 `Outcome: blocked`。
   - `3b-adapted-ps-audit-verify`（**247.7k in (-69.1%)** / **139.6s (-76.3%)** / **0 subagent** / 13 命令）：单线程执行 57 项实时检查，达到与 `3a` 完全同等甚至更细致的漂移与产品回归分流精度。

---

## 六、Verdict（四个技能逐一判定）

### 1. `create-verification-skill` → **`Adapt`** → [`plugin/skills/ps-create-verification-skill/SKILL.md`](../plugin/skills/ps-create-verification-skill/SKILL.md)

- 满足 ADR-0002：零 hook、零 `codex-tools.md`/`agy-tools.md` 依赖、零 `/maintain-verification-skill` 悬空引用，在 `description` 中明确与 Matt `tdd`、`diagnosing-bugs` 的边界。
- 关键改良：① 明确跨 harness 目录策略（默认 `.agents/skills/verify/`，遇 `.agents/` 只读沙箱时透明回退并挂 `AGENTS.md` 指针）；② 内化 Feature Map 四段 H2 契约与可复用驱动 CLI（*Build the Lever*）指引；③ 折叠轻量 **Audit Mode**（默认单线程，仅 8+ feature 才考虑扇出），取代独立的 `maintain-verification-skill`。

### 2. `maintain-verification-skill` → **`Skip`**

- 强制按 feature 文件扇出 subagent 在中小项目上造成 **3.2× token 与 4.2× 耗时浪费**（`3a` vs `3b`），且耦合每日定时自动提 PR 的团队基础设施（Dr Eggbot / Cloud Agents），并在 Codex `workspace-write` 下触发 `.agents/` 只读阻断。
- **吸收进 `ps-create-verification-skill` Audit Mode 的精华**：3 种结果（`clean`/`changed`/`blocked`）、严格编辑边界（禁改产品代码、绝不用改文档掩盖回归）、三分类分流（文档漂移 / harness 缺口 / 产品回归）、单协调者串行实测三不变量（异常先 Doctor、清理留证据、零残留进程）。

### 3. `create-formal-verification-skill` → **`Adapt`** → [`plugin/skills/ps-create-formal-verification-skill/SKILL.md`](../plugin/skills/ps-create-formal-verification-skill/SKILL.md)

- 填补 Matt skills 在并发竞态、状态机与重试不变量穷举验证上的空白；即便离线无外部 prover，七大门槛依然能驱动代理对真实生产代码产出毫秒级高命中率有界模型检查器。
- 关键改良：① 单步本地探活，已装 TLC/Kani/Lean/Z3 才用外部工具，否则直接对生产代码构建零依赖有界穷举调度器或属性检查器，彻底移除 `/statechart` 联网耦合；② 明确安全变异清理（避开 `rm -rf` 护栏冲突），实证提速 3×、省 48.5% token；③ 内嵌 **Sync Mode** 承接代码演进后的 `sync commit` 重同步。

### 4. `maintain-formal-verification-skill` → **`Skip`**

- 核心价值集中在维护独立语言外部规格（如 `.tla`/`.lean`）防假通过；当形式化检查直接运行在生产代码上时，模型漂移面显著收窄，单独维持一个低频全局技能不划算（按 Matt `writing-for-agents` 会增加常驻 context load 与认知负担）。
- **吸收进 `ps-create-formal-verification-skill` Sync Mode 的精华**：4 类结果（`in sync` / `updated` / `bug` / `blocked`）、`sync commit..HEAD` 覆盖代码与新写入者追踪、**先按代码更新再重跑（不凑通过）**、通过后变异击杀与失败后逐行代码回放。
