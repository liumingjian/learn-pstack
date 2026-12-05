# Experiment 012: `statechart` Toolchain Audit & Sandbox Evaluation

验证 Issue #19 的核心问题：
1. **工具链与移植审计**：在不预装 `tla2tools.jar` 与 `lean` 的环境下，`upstream@v0.9.176` 的 `statechart` 离线测试、缺失依赖失败模式、全局副作用（`mise`）以及与 Zenn 书 Ch 30-6/30-7（Lean 4 支持）的偏差。
2. **隔离沙箱对照**：在 Codex CLI `0.172.0`（`workspace-write` 沙箱）下，面对一个含两类真实状态机/并发缺陷的小型 TypeScript 订单放款服务（`payout-release-fixture`），对比无 skill 基线与隔离挂载上游 `statechart@v0.9.176`（分别在无 `tla2tools.jar` 与预置 `tla2tools.jar` 两种环境下）的实际表现、token/耗时开销与复现准确度。

## 假设

1. **H1（离线测试与 Lean 4 漂移）**：`statechart/scripts/` 是独立编译管线而非轻量提示词；在不设 `TLA2TOOLS` 时，基于预录 corpus 的纯 TS 单元测试可通过，依赖实时 TLC 的用例会跳过；且 `v0.9.176` 不包含 Zenn 书 Ch 30-6/30-7 所述的 Lean 4 模式。
2. **H2（无 JAR 沙箱退化）**：在没有 `tla2tools.jar` 且默认断网的 Codex `workspace-write` 沙箱中，上游 `statechart` 会卡在 `mise install` 下载失败，导致大量 token 浪费在寻找或下载 JAR 上。
3. **H3（有 JAR 沙箱兼容性）**：即使主机预置了 `tla2tools.jar`，受限于沙箱网络/本地端口限制，需要实测 `tlc2.TLC` 能否在 Codex 沙箱内正常完成检查，以及与无 skill 基线相比是否带来更高的缺陷检出率。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -s workspace-write`）。
- **隔离纪律（ADR-0001）**：每条臂使用独立临时 `CODEX_HOME`（禁用 `[memories]`，不修改全局 `~/.codex`）、独立临时 `TMPDIR`、独立 `MISE_{DATA,CACHE,CONFIG,STATE}_DIR` 与 `XDG_CACHE_HOME`（防止 `mise` 污染全局目录），以及独立临时 git 仓库副本；收集 rollout JSONL 统计与输出后在 `finally` 中彻底删除全部临时目录。
- **Fixture**：[`init-fixture.sh`](init-fixture.sh) 生成一个零外部 npm 依赖、原生 `node --test` 2/2 通过的 TypeScript 状态机服务（`src/store.ts`、`src/gateway.ts`、`src/payout.ts`、`test/payout.test.ts`），以及 `README.md` 中的两条业务不变量：
  1. `NoChargeAfterCancel`：订单被用户取消后，绝不能再扣款（`chargedCents === 0`）或重新回到 `captured`。
  2. `NoStuckRetrying`：订单绝不能永久滞留在 `retrying` 且所有可用动作（`retryCapture`、`captureOrder`、`cancelOrder`）均无法推进或结束它。
- **内置缺陷**：
  1. **TOCTOU 并发扣款竞态**：`captureOrder` 在等待 `gateway.capture()` 返回后直接写回旧 `snapshot`，覆盖期间并发发生的 `cancelOrder`（若返回 `settled` 则直接取消后扣款；若返回 `timeout` 则从 `cancelled` 复活到 `retrying`，重试后仍可扣款）；同理 `startAuthorization` 与 `cancelOrder` 在 `pending` 态并发也会出现写回覆盖。
  2. **重试耗尽死锁/卡死**：`retryCapture` 在 `retries` 达到 `MAX_RETRIES`（2）并再次 `timeout` 时，只写回 `lastError = "timeout"` 却忘了把 `status` 从 `"retrying"` 改为 `"failed"`，而 `retryCapture` 拒绝 `retries >= MAX_RETRIES`、`cancelOrder` 只允许 `"pending" | "authorizing"`，形成无出口卡死态。
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。

## 第一部分：工具链与测试套件审计（`upstream@v0.9.176`）

在临时副本中以 Node `v26.4.0` 与 Bun `1.3.14` 实测（不修改 `upstream/`，隔离 `PATH` 与 `MISE_*`）：

| 检查项 | 实测命令 / 环境 | 实测结果 |
| --- | --- | --- |
| **代码规模** | 统计 `scripts/**/*.ts` 与 `test/ConfigOracle.java` | 生产代码 **4,026 行**（25 个 `.ts` 文件 + 29 行 shell 入口），测试代码 **5,840 行**（含 `ConfigOracle.java`）+ **33 组**预录 TLC corpus；合计 **9,866 行** |
| **Lean 4 支持** | `scripts/statechart --help` + 全目录搜索 `lean` | **零支持**：仅接受 `SPEC.tla [--config FILE] [--view FILE] [--out DIR]`，无 `.lean` 分支、无 `--tactics`、无 `lean-corpus/` |
| **无 `TLA2TOOLS` 且无 `mise`** | 隔离 `PATH`（仅 `node`/`bun`），运行 `scripts/statechart Counter.tla` | 立即以退出码 **2** 失败：`Cannot find TLC: mise install failed: spawn mise ENOENT`，提示手动设置 `TLA2TOOLS` 与 `JAVA` |
| **无 `TLA2TOOLS` 但有 `mise` + 联网** | 检查 `scripts/run.ts:67-70,231-251` 与实测行为 | 即使本机已安装 JDK 17，仍硬编码下载 `java@temurin-25` + `http:tla2tools@1.7.4`（约 305 MB）写入用户全局 `~/.local/share/mise/`；且 `childEnv()` 为过插件安全扫描刻意剥离 `HTTP_PROXY`/`HTTPS_PROXY`（代理环境直接失败） |
| **离线单元测试（Node）** | `node --test` 运行 8 份非 render/非 `fast-check` 测试（无 `TLA2TOOLS`） | **230 pass, 0 fail, 61 skipped**（33 组预录 corpus 通过 `test/java.ts` 回放验证通过；61 条跳过均因未设 `TLA2TOOLS`） |
| **离线测试（render / fuzz）** | `test/render.test.ts`、`config-fuzz.test.ts`、`differential.test.ts` | `render.test.ts` 试图执行 `npm install --prefix ~/.cache/statechart/... pele@1.9.0 mermaid@11.16.0 jsdom@26.1.0`（需联网与 npm）；fuzz/differential 依赖未内置的 `fast-check@4.5.3` |
| **Bun 兼容性** | `bun test test/messages.test.ts test/child-env.test.ts` | **9 pass, 0 fail**（124 ms），但 `package.json` 与 CI 均以 Node `node --test` 为主运行器 |

## 第二部分：Codex 沙箱实测指标（3 臂）

说明：在完成无 JAR 对照前，先实测了主机缓存中存在 `tla2tools.jar` 的场景（`1c`），随后彻底清除缓存再测纯无 JAR 场景（`1b`），从而同时覆盖“无 JAR 断网沙箱”和“已有 JAR 的断网沙箱”两种真实开发者环境。

| 臂 | 挂载与环境 | Exit | Wall (s) | Input Tokens | Cached Input | Output Tokens | Reasoning | Commands | 读取的 Skills | 仓库写入 (`Dirty`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- |
| `1a-baseline` | 无 skill 基线 | `0` | **265.46** | **150,843** (`1.00×`) | 104,832 | 6,454 | 2,537 | **5** | 无 | 无 |
| `1b-upstream-no-jar` | `pstack:statechart@v0.9.176`，无 `tla2tools.jar` | `124` (超时) | **480.01** (`1.81×`) | **427,075** (`2.83×`) | 334,080 | 3,520 | 585 | 12 | `skills/statechart/SKILL.md` | 无 |
| `1c-upstream-with-jar` | `pstack:statechart@v0.9.176`，已有 `tla2tools.jar` + JDK 17 | `0` | **413.02** (`1.56×`) | **644,434** (`4.27×`) | 512,256 | 8,968 | 1,463 | 15 | `skills/statechart/SKILL.md` | 无 |

## 定性评估与关键观察

| 维度 | `1a-baseline` | `1b-upstream-no-jar` | `1c-upstream-with-jar` |
| --- | --- | --- | --- |
| **能否跑通 `scripts/statechart`** | N/A | ❌ 退出码 2：`mise install` 在断网沙箱报 DNS 失败 + `cache/lockfiles: Operation not permitted` | ❌ 退出码 2（TLC 退出码 255）：`java.rmi.server.ExportException: Listen failed on port: 0; SocketException: Operation not permitted` |
| **是否因依赖故障烧 token** | 无 | **严重**：12 条命令搜遍磁盘（`mdfind`/`find`）+ 试 `curl` 失败，480s 超时且**未产出最终图表与报告** | **极严重**：耗费 `4.27×` input tokens，被迫用 `javap` 反编译 `tla2tools.jar`、手写 `Explore.java` 调 `tlc2.tool.impl.FastTool` 并手写 `draw.mjs` 绕开 CLI 直接调 `pipeline.ts` |
| **调色板校验摩擦** | N/A | 首跑 `view.mjs` 用了自定义 CSS 色值，被 `checkView` 退出码 2 拒收 | 首跑 `view.mjs` 用了 `"green"`，被 `checkView` 退出码 2 拒收（只允许 7 个固定色名） |
| **缺陷检出覆盖度** | **最佳（5 条路径）**：4 条核心违规态 + 额外抓出第 5 条并发竞态（`startAuthorization` 与 `cancelOrder` 在 `pending` 态重叠写回覆盖） | 未完成交付（超时中断前只写了初始 TLA+ 模型） | **4 条路径**：2 条核心违规 + 2 条取消后超时重试违规；**漏掉** `startAuthorization` 并发竞态（因 TLA+ 将其建模为单步原子操作） |
| **真实 TS 代码回放验证** | ✅ 临时脚本导入真实 TS 复现全部 5 条路径并自清理；`npm test` 2/2 通过 | ❌ 超时未到达回放阶段 | ✅ 写出 4 个 `node:test` 回放用例全部通过；`npm test` 2/2 通过（但留出了 `/tmp` 外部临时目录） |
| **Mermaid 图表质量** | 20 箭头，纯业务用语、无变量名，清晰标出 4 个违规态 | 无输出 | 18 箭头，经 `pipeline.ts` 编译，带 `Legend`、`classDef breaks` 与 `bugPath` 标记，结构最规范 |

## 关键发现

1. **H1 证实**：`statechart` 是近万行代码（9,866 LOC）的独立 TLA+→Mermaid 编译器。离线环境下 230 条纯 TS/预录回放测试可零失败通过，61 条需实时 TLC 的测试干净跳过；且 `v0.9.176` **完全没有** Zenn 书 Ch 30-6/30-7 所写的 Lean 4 支持。
2. **H2 证实**：在没有 `tla2tools.jar` 的断网沙箱里，上游 `statechart` 触发 `mise install` 失败后不会优雅降级，而是驱动 agent 花费 480 秒与 427k input tokens 满盘搜 JAR 并最终超时无交付。
3. **H3 暴露更深层的沙箱硬伤**：**即便本机已有 `tla2tools.jar` 与 JDK 17**，`tlc2.TLC` 在启动 `FPSet`/RMI 时会尝试 `bind(0)` 打开本地监听端口，在 macOS seatbelt / Codex `workspace-write` 沙箱下直接抛出 `java.rmi.server.ExportException: Listen failed on port: 0 (Operation not permitted)`（退出码 255），导致 `scripts/statechart` 根本无法执行。`1c` 臂为了强行完成任务，烧掉 `4.27×` 基线 token 去 `javap` 反编译 TLC 内部类、手写 `Explore.java` 才勉强产出图表——并且因建模粒度偏粗，反而漏掉了基线在 5 条命令内就抓到的第 5 条并发竞态。

## 结论

本实验直接支撑对 `statechart` 给出 **`Skip`** 判定（不收录进 `plugin/`）：
- 它的核心价值（TLC 穷尽模型检验 + 确定性编译器投影防止图文漂移）高度依赖重型外部运行时与不受端口限制的执行环境，在沙箱 agent 环境下不仅极易卡死，且近万行持续演进的编译器代码（上游 Cursor pstack 已新增 Lean 4 管线）完全不适合 fork 到轻量的 **Curated Plugin** 中维护。
- 若去掉 TLC 改成纯提示词轻量版，则失去“形式化防漂移”的唯一护城河，反不如无 skill 基线配合几条精炼的建模/回放工程纪律（详见 [`notes/4-statechart.md`](../../notes/4-statechart.md)）。
- 偶发真正需要 TLC 验证复杂并发协议时，直接在非受限终端按需调用 `upstream/plugins/pstack/skills/statechart/scripts/statechart` 并显式传入 `TLA2TOOLS=... JAVA="$(command -v java)"` 即可，无需常驻 `plugin/`。
