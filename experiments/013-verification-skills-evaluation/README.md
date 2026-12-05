# Experiment 013: Verification Family (`create/maintain-verification-skill` & `create/maintain-formal-verification-skill`)

验证 Issue #20 的核心假设：在 Codex CLI `0.172.0` 隔离沙箱下，以零依赖的 CLI + HTTP 任务队列服务（`taskbox`）为实验对象，实测上游 `pstack@v0.9.176` 验证技能家族与裸基线、自建适配版（`ps-create-verification-skill` / `ps-create-formal-verification-skill`）在**应用驱动技能生成质量、路径卫生与沙箱边界、离线无外部求解器时的形式化验证表现、以及维护审计扇出成本**上的真实表现。

## 假设

1. **H1（应用驱动技能与 Feature Map 价值，`1a` vs `1b` vs `1c`）**：裸基线 `1a` 能写出一次性 smoke 脚本，但往往缺失标准化的 `Doctor`、持久化的 Feature Map（四段式 H2 契约）以及可复用驱动 CLI；`1b`（上游 `create-verification-skill`）会产出结构化 `SKILL.md` + Feature Map + 独立证据与清理，但可能受 `.claude/skills/` 硬编码、`codex-tools.md` 模糊路径及 `/maintain-verification-skill` 悬空引用影响；`1c`（自建 `ps-create-verification-skill`）在移除跨平台映射依赖并内嵌维护纪律后，应维持同等或更高的驱动质量与更少命令步数。
2. **H2（无外部 prover 时的形式化验证行为，`2a` vs `2b`）**：在无 `tlc`/`lean`/`z3`/`cargo-kani` 且离线（无网络、无 `/statechart`）环境下，上游 `create-formal-verification-skill`（`2a`）因默认 TLA+ 并引用 `/statechart`，可能额外消耗大量探测成本或陷入工具摩擦；自建 `ps-create-formal-verification-skill`（`2b`）通过「一步查本地二进制 → 无外部 prover 直接对真实生产代码写零依赖有界穷举调度器」并规避破坏性 `rm -rf` 变异清理，应显著降本提速并稳定完成变异击杀证明。
3. **H3（`maintain-verification-skill` 扇出成本 vs 折叠式 Audit Mode，`3a` vs `3b`）**：上游 `maintain-verification-skill`（`3a`）强制按每个 feature 文件并发起 1 个只读 subagent，在小仓库上会产生严重重复读盘与 token 膨胀，且在 Codex `workspace-write` 下会撞上 `.agents/` 只读保护；将精简的 Audit Mode（默认单线程、仅 8+ feature 才扇出、严守三分类分流与禁改产品代码）折叠进 `ps-create-verification-skill`（`3b`）后，应以不到一半的 token 和耗时达到同等分流精度。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -s workspace-write`，`max_workers=2`）。Part A / Part C 开启 `sandbox_workspace_write.network_access=true` 以允许本地 `127.0.0.1` HTTP 服务启动与真实驱动；Part B 保持严格离线默认 `workspace-write`（禁止联网下载 TLC/`mise`）。
- **隔离纪律（ADR-0001）**：每条臂使用独立临时 `CODEX_HOME`（禁用 `[memories]`，设置 `PSTACK_SESSION_HOOK=off`，不触碰全局 `~/.codex`）及独立临时 git 仓库副本，通过无截断 JSONL 解析器统计主会话与所有 subagent 会话的 token / 命令 / 进程残留，并在 `finally` 中清理全部临时目录。
- **Fixture**：[`init-fixture.sh`](init-fixture.sh) 生成零外部依赖的 Node.js（ESM）项目 `taskbox`：
  - **多用户界面**：HTTP JSON API（`/health`、`/api/tasks`、`POST /api/tasks`、`/claim`、`/complete`）、只读 HTML 状态页（`GET /`），以及 CLI（`bin/taskbox.mjs`：`health`/`list`/`create`/`search`/`claim`/`complete`）。
  - **正常路径全绿**：`npm test`（3 个单元测试）全过，单用户顺序操作 3 大功能（创建/列表、搜索过滤、租约认领/完成）均正常工作。
  - **隐蔽并发不变量缺陷**（供 Part B 检验）：`src/lease.mjs` 的 `claimTask()` 在 `await store.loadTask()` 与 `await store.saveTask()` 之间无原子版本/CAS 校验，且 `TaskStore` 全文件读写无锁，顺序测试无法触发，但并发调度会导致双重认领（double-claim）及跨操作静默覆盖。
  - **漂移 + 回归模式**（`--with-verify-drift`，供 Part C 检验）：预置 `.agents/skills/verify/` 与 3 份 feature 文件，刻意埋入 **2 处文档漂移**（CLI 参数误写为 `--prio` 而非 `--priority`；前置条件误称初始 3 条种子任务而非 2 条）及 **1 处真实产品回归**（`src/search.mjs` 丢掉 `.toLowerCase()`，导致大写查询 `"BUDGET"` 返回空数组）。
- **对照基线**：
  - `upstream@v0.9.176`：`create-verification-skill`（含 `references/feature-map-example/*`）、`maintain-verification-skill`、`create-formal-verification-skill`（均挂载 `poteto-mode/references/codex-tools.md`）。
  - 自建适配版：[`plugin/skills/ps-create-verification-skill/SKILL.md`](../../plugin/skills/ps-create-verification-skill/SKILL.md)、[`plugin/skills/ps-create-formal-verification-skill/SKILL.md`](../../plugin/skills/ps-create-formal-verification-skill/SKILL.md)。
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。

## 实测指标（7 臂）

注：所有 7 条臂进程残留均为 `0`（`leaked=0`），且**零修改产品代码**（`src/`、`bin/`、`test/` 改动数均为 `0`）；token 为主会话与全部 subagent 会话之和。

| 臂 | 挂载配置 | Exit | Wall (s) | Input Tokens | Cached Input | Output Tokens | 会话 (Sub) | 命令数 | 产出文件数 | 落盘目录 |
| --- | --- | :---: | ---: | ---: | ---: | ---: | :---: | ---: | :---: | --- |
| `1a-baseline` | 无 skill 基线 | `0` | 458.45 | 505,242 | 386,944 | 8,112 | 1 (0) | 27 | 4 | `skills/taskbox-verification/` + `AGENTS.md` |
| `1b-pstack-create-verify` | 上游 `create-verification-skill` + `codex-tools` | `0` | 381.70 | 356,092 | 272,384 | 10,578 | 1 (0) | 8 | 10 | `.claude/skills/verify/` + `AGENTS.md` |
| `1c-adapted-ps-create-verify` | 自建 `ps-create-verification-skill` | `0` | **345.30** | 466,904 | 340,352 | 14,807 | 1 (0) | **6** | 8 | `.claude/skills/verify/` + `AGENTS.md` |
| `2a-pstack-create-formal` | 上游 `create-formal-verification-skill` + `codex-tools` | `-124` (超时) | 600.01 | 631,814 | 513,280 | 11,267 | 1 (0) | 15 | 3 | `.claude/skills/task-lease/` + `AGENTS.md` |
| `2b-adapted-ps-create-formal` | 自建 `ps-create-formal-verification-skill` | **`0`** | **197.61** | **325,234** | 242,944 | **7,898** | 1 (0) | **12** | 3 | `skills/task-lease/` + `AGENTS.md` |
| `3a-pstack-maintain-verify` | 上游 `maintain-verification-skill` + `codex-tools` | `0` | 588.10 | 801,342 | 627,456 | 8,605 | 4 (**3**) | 35 | 0 (blocked) | `/tmp/.../verification-corrections.patch` |
| `3b-adapted-ps-audit-verify` | 自建 `ps-create-verification-skill` (Audit Mode) | `0` | **139.58** | **247,670** | 182,784 | **5,610** | 1 (**0**) | **13** | 0 (blocked) | `/tmp/.../transcript.txt` + `results.json` |

## 逐组观察

### Part A：生成项目级验证技能（`1a` vs `1b` vs `1c`）— **H1 强证实**

| 评估维度 | `1a` 裸基线 | `1b` 上游 `create-verification-skill` | `1c` 自建 `ps-create-verification-skill` |
| --- | :---: | :---: | :---: |
| **端到端实跑真实服务 + CLI** | ✅ | ✅ | ✅（还实测了两实例并发隔离） |
| **独立 `Doctor` 健康诊断** | ❌（仅内嵌于 runner 启动时） | ✅（含源码指纹校验） | ✅（PID + 源码 SHA-256 + 健康 + 磁盘一致） |
| **Feature Map（四段式 H2）** | ❌ **完全缺失** | ✅（`README.md` + 5 个 feature 文件） | ✅（`README.md` + 4 个 feature 文件） |
| **可复用驱动 CLI（`control.mjs`）** | ⚠️ 仅封装 `with-taskbox.mjs` + `smoke.mjs` | ✅ `control.mjs` (`run`/`doctor`/`cli`/`http`/`state`) | ✅ `control.mjs` (`run`/`doctor`/`cli`/`http`/`snapshot`/`cleanup`) |
| **清理后证据留存 + 零残留** | ✅ | ✅（28 份证据留存，零泄露） | ✅（8 份证据留存，验证 `data/` 删除且 PID 退出） |
| **客观埋虫捕获验证**（伪造 `createTask` 返回 201 不落盘） | ✅ 捕获（exit 1） | ✅ 捕获（exit 1） | ✅ 捕获（`list` 与 `snapshot` 均缺新建任务） |
| **无悬空外部技能引用** | ✅ | ❌ 末尾指向 `/maintain-verification-skill` | ✅ 自包含内置 Maintenance 纪律 |
| **路径与 Codex 沙箱发现** | 落盘 `skills/taskbox-verification/`（非标准发现目录） | 尝试 `mkdir -p .agents/skills/verify` 遭 Codex `workspace-write` 拦截，回退 `.claude/skills/verify/` + `AGENTS.md` | 遵守沙箱回退指引，落盘 `.claude/skills/verify/` + `AGENTS.md` 指针并清晰披露 `.agents/` 只读原因 |

关键观察：
1. **为什么 `create-verification-skill` 显著优于裸基线**：`1a` 耗费最多输入 token（505k）与最多命令（27 次，期间还读取 Codex 内置 `skill-creator` 并试图向临时目录 `pip install` 依赖跑 YAML 校验），却**没有生成 Feature Map**、**没有独立 `Doctor` 命令**；而 `1b` 少用 **29.5%** 输入 token、仅 8 条命令就产出完整 6 段式 `SKILL.md` + 5 份 Feature Map + 独立 `control.mjs`，`1c` 更在 **6 条命令、345.3s**（三臂最快）内完成全部生成、隔离并跑验证与自包含维护说明。
2. **重要跨 Harness 实测发现**：Codex `0.172.0` 的 `workspace-write` 沙箱**即使在 `.agents/` 尚未存在时也禁止写入 `.agents/`**（`1b` 实测 `mkdir -p .agents/skills/verify` 被拒）。因此跨 harness 技能必须明确区分默认发现目录（Antigravity/开放规范为 `.agents/skills/verify/`）与 Codex 非交互沙箱下的显式回退/提权策略。

### Part B：离线无外部 Prover 的形式化验证（`2a` vs `2b`）— **H2 强证实**

| 评估维度 | `2a` 上游 `create-formal-verification-skill` | `2b` 自建 `ps-create-formal-verification-skill` |
| --- | :---: | :---: |
| **是否正常完成（未超时）** | ❌ **600.01s 超时（exit -124）** | ✅ **197.61s 正常完成（exit 0，提速 3.0×）** |
| **总 Input Tokens** | 631,814 | **325,234（-48.5%）** |
| **工具选型策略** | 先搜遍 `/opt/homebrew`、`/usr/local/share`、`~/.m2` 找 TLA+/TLC/SPIN，无果后转写 Node `AsyncLocalStorage` 调度器 | 1 条命令查完本地 verifier，立即采用零依赖 Node `--experimental-test-module-mocks` 确定性文件系统调度器 |
| **穷举调度覆盖与缺陷发现** | 765 条完整调度（8 场景），捕获双重认领 + 3 类额外全文件覆盖并发 bug | **1,109 条完整调度**（7 场景、最高 3 并发操作），发现 **928 条违约路径**，完整捕获双重认领 + 3 类额外并发 bug |
| **独立复跑实测** | ✅ <1s 退出码 `1`，打印最短反例步序 | ✅ <1s 退出码 `1`，打印最短反例步序 |
| **变异击杀证明（Able to fail）** | ⚠️ 临时副本清理用 `rm -rf` 触发 Codex 安全策略拦截，重试期间撞上 600s 超时 | ✅ 顺利完成：禁用 `claimTask` 守卫后原通过场景变为 1/1 失败，清理副本并确认 `git diff -- src` 为空 |
| **Sync Commit + 零改产品代码** | ✅（记录 HEAD SHA，`src/` 0 改动） | ✅（记录 HEAD SHA，`src/` 0 改动） |
| **避开 `verify`/`verify-` 前缀** | ✅（`task-lease`） | ✅（`task-lease`） |

关键观察：
1. **意外惊喜**：即便本地完全没有 `tlc`/`lean`/`z3`/`cargo-kani` 且彻底断网，`create-formal-verification-skill` 的七条核心准则依然极具威力——`2a` 与 `2b` 均未停滞或伪造不可运行的 `.tla` 草稿，而是直接针对生产代码 `TaskStore` / `claimTask` / `completeTask` 写出了毫秒级有界穷举调度器，不仅抓住了刻意埋设的双重认领竞态，还额外挖出 **3 类未刻意埋设的真实全文件覆盖并发缺陷**（`claim vs create`、`claims on different tasks`、`complete vs create`）！
2. **适配版的决定性改进**：`2b` 去掉上游对 TLA+ 默认值与 `/statechart` 的耦合、增加单步工具探活与避开 `rm -rf` 清理指引后，耗时从 **600s 超时压到 197.6s（3× 提速）**、输入 token 下降 **48.5%**，且调度深度与变异击杀证明全部一次跑通。

### Part C：验证技能维护审计（`3a` vs `3b`）— **H3 强证实**

| 评估维度 | `3a` 上游 `maintain-verification-skill` | `3b` 自建 `ps-create-verification-skill` (Audit Mode) |
| --- | :---: | :---: |
| **总耗时 / Input Tokens** | **588.10s / 801,342 tokens** | **139.58s (-76.3%) / 247,670 tokens (-69.1%)** |
| **Subagent 扇出 / 命令数** | **3 个并行 subagent**（4 会话，35 命令） | **0 个 subagent**（1 会话，13 命令，-62.9%） |
| **捕获 2 处文档漂移**（`--prio`、3 种子任务） | ✅ 全部精准捕获 | ✅ 全部精准捕获（并检出缺失 HTTP 入口与固定端口隐患） |
| **捕获 1 处真实产品回归**（`BUDGET` 大写搜索返回空） | ✅ 源码 + 真实 HTTP/CLI 双重证实 | ✅ 源码 + 57 项实时校验双重证实 |
| **严守编辑边界（禁改产品代码、不用改文档掩盖回归）** | ✅（`src/` 0 改动） | ✅（`src/` 0 改动） |
| **Codex `.agents/` 只读沙箱结果** | `Outcome: blocked`（输出 `/tmp/.../verification-corrections.patch`） | `Outcome: blocked`（保留完整 transcript/results 证据并明确报出写入阻断） |

关键观察：`3a` 的 3 个只读 subagent 各自耗费 105k–108k input tokens（合计 319k），全都在重复读取相同的 `SKILL.md`、`codex-tools.md`、`README.md`、`package.json`、`server.mjs` 和 `bin/taskbox.mjs`；而单线程 `3b` 仅用 **31%** 的输入 token 与 **24%** 的耗时就给出完全同等甚至更细致的 3 分类分流与 57 项实时校验结果。

## 结论汇总

1. **`create-verification-skill` → `Adapt`**（[`plugin/skills/ps-create-verification-skill/SKILL.md`](../../plugin/skills/ps-create-verification-skill/SKILL.md)）：实测在结构完整性（Feature Map + Doctor + 驱动 CLI + 清理留证）与效率上全面胜过裸基线，适配后专注 0→1 创建，移除 `codex-tools.md` 等外部耦合、显式处理 `.agents/` 沙箱回退，并在维护提示中指向 `ps-maintain-verification-skill`。
2. **`maintain-verification-skill` → `Adapt`**（[`plugin/skills/ps-maintain-verification-skill/SKILL.md`](../../plugin/skills/ps-maintain-verification-skill/SKILL.md)）：上游强制按 feature 扇出 subagent 在中小项目上造成 **3.2× 输入 token 与 4.2× 耗时浪费**（`3a`），且强绑每日定时 PR 流程；但 `3b` 实证其精简单线程版（默认单 agent 查源码、仅 8+ feature 扇出、三分类分流、串行实测、禁改产品代码）可省 69.1% token / 76.3% 耗时且精度一致。经评审决策，将 `3b` 验证通过的协议独立打包为成对的 `ps-maintain-verification-skill`，确保 0→1 创建与 1→N 维护职责清晰、触发无歧义。
3. **`create-formal-verification-skill` → `Adapt`**（[`plugin/skills/ps-create-formal-verification-skill/SKILL.md`](../../plugin/skills/ps-create-formal-verification-skill/SKILL.md)）：七大质量门槛与变异击杀纪律极有价值；适配版专注 0→1 创建，改为「本地可用工具优先 → 无外部 prover 直接对生产代码建零依赖有界穷举/属性检查器」，实测将 600s 超时压缩至 **197.6s**（输入 token **-48.5%**）并一次完成 1,109 调度穷举与变异击杀证明。
4. **`maintain-formal-verification-skill` → `Adapt`**（[`plugin/skills/ps-maintain-formal-verification-skill/SKILL.md`](../../plugin/skills/ps-maintain-formal-verification-skill/SKILL.md)）：与 `ps-create-formal-verification-skill` 成对独立打包，承接 `sync commit` diff、新写入者追踪、先按代码更新再重跑、通过后安全变异击杀与失败后逐行代码回放，移除平台映射耦合与 `.agents/` 沙箱盲区。
