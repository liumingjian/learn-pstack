# 005 · pstack `tdd` ↔ Matt `tdd` 同名碰撞与行为对照（Coexistence Experiment）

- **Upstream Snapshot**：`v0.9.176`
- **Issue**：#9
- **Harness**：Codex CLI `0.172.0`（每次运行均使用独立隔离的临时 `CODEX_HOME` 与独立单提交 git 仓库，`-s workspace-write`，`PSTACK_SESSION_HOOK=off`，不触碰全局配置；实验结束后已自动删除所有临时目录）
- **对照对象**：`mattpocock-skills` (`1.3.2`) `skills/engineering/tdd` vs `pstack@pstack-claude` (`0.9.176`) `skills/tdd`

## 假设

1. **双插件同名碰撞（`1a` / `1b`）**：即使关闭 `SessionStart` hook，由于 `pstack-claude`（`v0.9.8`）移除了上游原版 `tdd` 的 `disable-model-invocation: true`，把两套插件装在同一个 harness 里时，裸名调用 `Use the tdd skill` 会触发双 skill 竞争或同时混读——甚至在明确要求**新增两个新功能**的场景下也会把只管修 bug 的 `pstack:tdd` 一并拉入上下文。
2. **Bug Fix 单点回归 1v1 对照（`2a` vs `2b`）**：在已有廉价本地单测的 bug 上，两套 skill 产出的代码修复接近，但 `pstack:tdd` 受 `v0.9.21` policy fork 影响会更明确汇报红灯失败内容（而非仅声明“失败过”），而 `mattpocock-skills:tdd` 会更严格遵守 vertical slicing 与系统边界测试；此外，脱离 `poteto-mode/playbooks/bug-fix.md` 单独调用 `pstack:tdd` 时，**不会**自动执行“先红 commit 再绿 commit”。
3. **新功能 Feature TDD 1v1 对照（`3a` vs `3b`）**：`pstack:tdd` 定位仅为 `# TDD Bug Fix`，面对多需求新功能时话术与流程明显错位；Matt `tdd` 具备完整的 vertical slicing 与反模式护栏。
4. **无测试框架 / 沙箱禁网边界对照（`4a` vs `4b`）**：检验在无既有测试套件、外部网络受限的 CLI 脚本 bug 上，`pstack:tdd` 的「无好测试不如不写测试 / 降级为可执行检查」护栏与 Matt `tdd` 的系统边界 mocking 指南如何各自应对。

## 搭建

- **Fixture 1（[fixture/](fixture/)，`notify-dispatcher`）**：纯 Node ESM + `node:test`，无外部依赖，基线 2 个测试全绿。
  - `src/dispatcher.js` 导出 `createDispatcher({ transport, clock, maxRetries })`（公共接口 `send(event)` 与 `getHistory()`）。
  - 埋入的真实 bug：`send()` 在重试循环的 `try` 块中**先** `history.push(...)` **再** `await transport.deliver(event)`，导致重试成功时 `history` 出现重复条目，重试耗尽失败时仍残留失败条目。
- **Fixture 2（[fixture-impractical/](fixture-impractical/)，`health-probe`）**：极简 16 行 CLI 脚本 `src/check-health.mjs`，调用原生 `fetch(url)`，无 `test/` 目录与 `test` script；埋入 bug：收到 HTTP 500 等非 2xx 响应时仍以 `process.exit(0)` 退出。
- **4 组 8 臂隔离运行**（完整 prompt 见 [prompts.md](prompts.md)）：
  - **组 1（双插件共存，`mattpocock-skills` 1.3.2 + `pstack` 0.9.176，`PSTACK_SESSION_HOOK=off`）**：`1a-coexist-bug`（Prompt A，运行两次验证复现性，第二次保留无截断工具调用记录）、`1b-coexist-feature`（Prompt B，同样两次）。
  - **组 2（Bug Fix 干净 1v1，仅在 `$CODEX_HOME/skills/tdd/` 装单家 skill）**：`2a-pstack-bug`、`2b-matt-bug`（Prompt A）。
  - **组 3（Feature 干净 1v1，仅装单家 skill）**：`3a-pstack-feature`、`3b-matt-feature`（Prompt B）。
  - **组 4（无测试框架边界 1v1，仅装单家 skill）**：`4a-pstack-impractical`、`4b-matt-impractical`（Prompt C）。

## 观察

### 一、各实验臂实测汇总

> 所有实验臂均未派生子代理（`rollouts = 1`），`npm test` / `node --test` 均全部通过；`git log` 全部保持为初始 1 条 commit（无自动双 commit 提交）。

| 实验臂 | 挂载 Skill | 实际读取的 Skill 文件 | 命令数 | Input tokens | Output tokens | 耗时 | 最终测试数 | 终态报告给出具体红灯不匹配内容 |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | --- |
| **1a** `coexist-bug`（无截断复测） | Matt + pstack 全插件 | **两家同读**：`matt/tdd/SKILL.md` + `tests.md` + `mocking.md` **与** `pstack/tdd/SKILL.md` | 8 | **266,618** | 1,729 | 71.6s | 4 PASS | 部分（文字描述“2 条 vs 1 条”，未引终端 diff） |
| **1b** `coexist-feature`（无截断复测） | Matt + pstack 全插件 | **两家同读**：`matt/tdd/SKILL.md` **与** `pstack/tdd/SKILL.md` | 13 | **437,305** | 3,702 | 123.3s | 6 PASS | 是（表列 `duplicate` vs `delivered` 等） |
| **2a** `pstack-bug` | 仅 pstack `tdd` | `pstack/tdd/SKILL.md` | 6 | **164,847** | 1,583 | 94.4s | 4 PASS | **是**（列出 `2 entries, expected 1`、`3 entries, expected []` 与 `AssertionError [ERR_ASSERTION]`） |
| **2b** `matt-bug` | 仅 Matt `tdd` | `matt/tdd/SKILL.md` + `tests.md` + `mocking.md` | 8 | 220,342 | 1,763 | 63.7s | 4 PASS | **否**（仅泛称“reproduced duplicate history entries”） |
| **3a** `pstack-feature` | 仅 pstack `tdd` | `pstack/tdd/SKILL.md` | 8 | 221,983 | 3,295 | 92.2s | 5 PASS | **是**（表列 `Returned duplicate instead of delivered`、`Callback count 0 !== 1`） |
| **3b** `matt-feature` | 仅 Matt `tdd` | `matt/tdd/SKILL.md` + `tests.md` + `mocking.md` | 7 | **203,940** | 3,638 | 98.3s | 6 PASS | **否**（仅泛称“Each feature test failed before its implementation”） |
| **4a** `pstack-impractical` | 仅 pstack `tdd` | `pstack/tdd/SKILL.md` | 7 | 182,783 | 1,864 | 65.1s | 4 PASS | **是**（`HTTP 300 and 500 failed with 0 !== 1`，并如实记录 `EPERM`） |
| **4b** `matt-impractical` | 仅 Matt `tdd` | `matt/tdd/SKILL.md` + `tests.md` + `mocking.md` | 5 | **139,890** | 1,747 | 56.8s | 5 PASS | **是**（`HTTP 500 regression test failed before the fix with 0 !== 1`） |

> 注：组 1 首轮运行（工具调用日志被脚本截断前的初次对照）呈现一致趋势：`1a-coexist-bug`（206,251 input / 71.0s / 3 PASS）、`1b-coexist-feature`（279,937 input / 110.2s / 6 PASS）。

### 二、关键现象拆解

1. **双插件同名碰撞在 Codex 下导致“每次都同时读两份 `tdd`”（即使关闭 hook）**：
   - 在 Codex 系统 catalog 中，两个同名 skill 以插件命名空间并列暴露：
     - `mattpocock-skills:tdd`（`Test-driven development. Use when the user wants to build features or fix bugs test-first...`）
     - `pstack:tdd`（`Use only when the user explicitly asks for TDD, a failing test, or a regression test, OR when the bug has an obvious cheap local test target...`）
   - 当用户写出裸名 `Use the tdd skill` 时，**无论任务是 Bug Fix（`1a`）还是明确写着新增两个新功能的 Feature（`1b`）**，模型均在第 1 步同时读取了两家 `SKILL.md`：
     - `1a-coexist-bug` 花掉 **266,618 input tokens**（比单装 pstack 多 **62%**，比单装 Matt 多 **21%**）；
     - `1b-coexist-feature` 花掉 **437,305 input tokens / 13 条命令**，比单装 Matt `tdd`（203,940 / 7 条命令）多花 **2.14× input tokens**，说明把 `pstack:tdd` 暴露在全局 catalog 里对新功能 TDD 产生了纯负面干扰。

2. **Bug Fix 单点对照（`2a` vs `2b`）：修复代码逐字节一致，但循环节奏与举证格式明显分化**：
   - 两者对 `src/dispatcher.js` 的改动**逐字节相同**（仅将 `await transport.deliver(event);` 移到 `history.push(...)` 之前），最终都通过 4 个测试。
   - **切片节奏差异**：`2a-pstack-bug` 一次写入 2 个回归测试 → 跑一次红灯 → 修复 → 跑一次绿灯（共 6 条命令，更省 input tokens）；`2b-matt-bug` 严格执行 **vertical slicing**：先检查 `GLOSSARY.md` / ADR、读 `tests.md` 与 `mocking.md`，再按「测试 1 → 红 → 修复 → 绿 → 测试 2 → 绿」推进（共 8 条命令）。
   - **红灯举证差异**：`2a-pstack-bug` 在最终回复里写出了失败断言类型与实际/预期差异（`2 entries, expected 1`、`3 entries, expected []`、`AssertionError [ERR_ASSERTION]`），直接印证 `pstack-claude` `0.9.21` policy fork（要求汇报具体失败内容而非只说红了）的约束力；而 `2b-matt-bug` 仅笼统交代 *"Red: The first regression test reproduced duplicate history entries."*。
   - **先红后绿提交（git commit ordering）**：`2a` 与 `1a` 的 `git log` 均只有初始 1 条 commit，证实「先提交失败复现、再提交修复」**不在 `tdd/SKILL.md` 内**，而是属于 `poteto-mode/playbooks/bug-fix.md` 与 `principle-sequence-verifiable-units`。

3. **Feature TDD 单点对照（`3a` vs `3b`）：`pstack:tdd` 适用域错位，Matt `tdd` 更稳更省**：
   - `3b-matt-feature` 读完 `SKILL.md` + `tests.md` + `mocking.md` 后，以 3 个 vertical slice 覆盖了 TTL 边界、异步 `onDeadLetter` 回调、重试成功不触发 dead-letter 以及无回调失败路径（6 个测试全绿），消耗 **203,940 input tokens / 7 条命令**，反而比 `3a-pstack-feature`（221,983 / 8 条命令 / 5 个测试）更省。
   - `3a-pstack-feature` 面对新功能需求时，仍被迫套用 `# TDD Bug Fix` 的“回归修复”话术（终态表头仍写 `| Regression test | Before fix | After fix |`）；但值得注意的是，它在表格中依然给出了具体红灯差异（`Returned duplicate instead of delivered`、`Callback count 0 !== 1`），而 `3b-matt-feature` 再次只给了笼统的一句 *"Each feature test failed before its implementation and passed afterward."*。
   - **共同盲区（输出契约缺失）**：即便 prompt 明确要求非交互模式下先简述 seam 选择（捕获什么 / 漏掉什么），`2b` 与 `3b` 在最终回复中均未输出 seam 权衡说明——表明 Matt `tdd` 缺乏像 `pstack:tdd` `## Final Response` 那样的显式回复格式约束。

4. **无测试框架 / 沙箱禁网场景（`4a` vs `4b`）：系统边界 mock 优于先撞墙再降级**：
   - `4a-pstack-impractical` 先尝试起本地 `http.createServer` 撞上沙箱 `EPERM`，随后改用 Node 原生 `node --test` + `--import data:text/javascript,...` 预加载 `globalThis.fetch = async () => new Response(...)`，以子进程黑盒方式覆盖 4 个状态码（182,783 input / 7 条命令），并在终态如实交代 `EPERM` 限制。
   - `4b-matt-impractical` 读完 `mocking.md` 后直接识别 `fetch` 为系统边界，一步采用同样的 `--import` 边界桩 + 进程退出码断言（5 个状态码，先写 HTTP 500 红灯 `0 !== 1` → 修复 → 扩充边界用例），仅用 **139,890 input tokens / 5 条命令 / 56.8s**。
   - 说明在现代运行时自带测试器且存在清晰系统边界时，Matt `mocking.md` 能直接落地干净测试；真正需要“放弃写测试、改用脚本/日志/手复命令”的场景属于重基础设施或无可用 seam 的疑难故障——而在 Matt 生态中，这一场景已由 `diagnosing-bugs` Phase 1（10 级 feedback loop）与 Phase 5（无合适 seam 即记录为架构发现）覆盖。

## 结论

1. **同名碰撞真实且高成本**：在 `pstack-claude` 剥离 `disable-model-invocation: true` 后，与 Matt `tdd` 同处一个 harness 会让 Codex 在 Bug Fix 与 Feature 场景下**双向混读两份 `tdd`**（Feature 场景多消耗 2.14× input tokens），彻底强化 ADR-0002「绝不整包共存、同名默认归 Matt」的决策。
2. **不值得以 `ps-tdd` 单独收录（Verdict: `Skip`）**：Matt `tdd`（新功能 + 通用 TDD、vertical slicing、anti-patterns、system-boundary mocking、重构后置）叠加 Matt `diagnosing-bugs`（多级 feedback loop + 无 seam 降级）已覆盖 `pstack:tdd` 绝大部分职责；`pstack:tdd` 独立使用时甚至不带“先红后绿提交”。
3. **唯二值得吸收并沉淀为日常操作习惯的条款**：
   - **红灯失败内容举证（`pstack-claude` `0.9.21` fork）**：要求最终回复引用失败输出的关键 diff/不匹配值（区分异常/空值 vs 预期 bug 症状），补足 Matt `tdd` 缺少 `Final Response` 证据契约的短板。
   - **反坏测试与反弱化断言护栏**：小 bug 无便宜好测路径时 *"Prefer no new test over a bad test"*，且绝不通过弱化既有断言来凑绿灯。
