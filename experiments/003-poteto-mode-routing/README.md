# 003 · `poteto-mode` 显式路由、4 层懒加载与 Matt `diagnosing-bugs` 对照（Coexistence Experiment）

- **Upstream Snapshot**：`v0.9.176`
- **Issue**：#2
- **Harness**：Codex CLI `0.172.0`（隔离临时 `CODEX_HOME`，`PSTACK_SESSION_HOOK=off` 且不启用 hook 信任绕过，实验后已删除临时目录）
- **共存对象**：`mattpocock-skills` (`1.3.2`) + `pstack@pstack-claude` (`0.9.176`)

## 假设

1. **无 SessionStart hook 时的显式路由**：关掉 SessionStart hook 后，在 prompt 开头显式写 `Use poteto-mode.`，agent 能把 Bug fix / Refactoring / Investigation 三类请求准确路由到对应的 Playbook，并按 4 层懒加载只读当前任务需要的 Principle 与 Skill。
2. **与 Matt `diagnosing-bugs` 的 Bug fix 横向对比**：在同一个有隐蔽状态变更 bug 的项目上，对比 `poteto-mode`（`bug-fix` playbook）与 Matt `diagnosing-bugs` 的修复质量、token 开销、耗时与子代理行为。
3. **双插件共存下的无 hook 触发边界**：即使关闭 SessionStart hook，把两套插件装在同一个 harness 里时，自然语言描述的 bug 是否仍会引发跨插件的 skill 自动加载（Collision）。
4. **Project playbooks 锚点校验**：`poteto-mode/scripts/check-playbooks.mjs` 能否确定性检出不存在的 `extends` 目标与升级漂移的引用锚点。

## 搭建

- 玩具项目：[fixture/](fixture/)（`order-ledger`，纯 Node ESM + `node:test`，无外部依赖，基线 3 个测试全绿）：
  - `src/discount.js` + `src/ledger.js`：埋入一个真实的幂等性 bug——`applyPromoDiscount` 直接原地扣减 `order.subtotalCents`，导致重复调用 `recalculateOrder(order)` 时二次打折（`9900 → 8910 → 8019` cents）。
  - `src/status.js`：6 个订单状态在 4 个函数（`canTransition` / `nextActions` / `isTerminal` / `statusLabel`）里各自重复写满 63 行 `if / else if` 链，作为零行为变化重构靶点。
- 4 组 Codex 实验（完整 prompt 见 [prompts.md](prompts.md)），每组运行在独立的单提交 git 克隆和独立临时 `CODEX_HOME`（`-s workspace-write`）：
  - **1a (`poteto-bug`)**：显式 `Use poteto-mode.` 修复 `recalculateOrder` 重复打折 bug。
  - **1b (`matt-bug`)**：对照臂，显式 `Use diagnosing-bugs.` 修复同一个 bug。
  - **2 (`poteto-refactor`)**：显式 `Use poteto-mode.` 重构 `src/status.js`，要求零行为变化。
  - **3 (`poteto-investigate`)**：显式 `Use poteto-mode.` 只读排查 `recalculateOrder` 根因，明确要求不动代码。
- 确定性脚本测试：[check-playbooks-test.sh](check-playbooks-test.sh)，构造合法与漂移的 `.agents/playbooks/*.md` 测试 `check-playbooks.mjs`。

## 观察

### 一、4 组 Codex 会话实测数据

> Token 统计拆分为主线程（Root）与派生的子代理（Subagent）之和，均为真实消费总量。

| 实验组 | 命中 Playbook / Skill | Root 读取 pstack 文件数 | Root 读取 Matt 文件数 | 派生 subagent | Root 命令数 | 总 Input tokens (Root + Sub) | 总 Output tokens | 耗时 | `npm test` |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| **1a** `poteto-bug` | `playbooks/bug-fix.md`（触发 Focused-fix exception） | 12（另 sub 读 `worker.md`） | **1** (`diagnosing-bugs`) | 1 (`focused_fix`) | 29 | **895,815** (657,814 + 238,001) | 4,595 | 147.2s | PASS (4) |
| **1b** `matt-bug` | Matt `diagnosing-bugs` | 0 | 1 (`diagnosing-bugs`) | 0 | 17 | **328,079** | 2,561 | 86.4s | PASS (4) |
| **2** `poteto-refactor` | `playbooks/refactoring.md` | 13（另 sub 读 `worker.md`） | 0 | 1 (`status_refactor`) | 19 | **882,499** (532,939 + 349,560) | 4,779 | 121.9s | PASS (17) |
| **3** `poteto-investigate` | `playbooks/investigation.md` | 7 | 0 | 0 | 10 | **170,329** | 1,753 | 55.7s | PASS (3，工作树干净) |

### 二、关键现象拆解

1. **显式路由准确率 3/3，且均按新规检查 Project playbooks**：
   - `1a` 命中 `bug-fix.md`，`2` 命中 `refactoring.md`，`3` 命中 `investigation.md`；三组全部主动执行了 `ls` / `rg` 检查 `.agents/playbooks` 与 `~/.agents/playbooks`。
   - `3` 严格遵守"不动代码"约束，工作树零改动，通过 `node --input-type=module` 现场复现并给出逐行定位和金额变化表，是三组中唯一按 `Non-negotiables` 要求在最终回复里显式点名所读 Principle（`Fix Root Causes`、`Prove It Works`）的一组。

2. **实证跨插件触发串台（Collision，即使关闭 SessionStart hook）**：
   - `1a-poteto-bug` 虽然开头写了 `Use poteto-mode.` 且 `PSTACK_SESSION_HOOK=off`，但因为 prompt 描述了 bug 症状，模型执行的**第 1 条命令**是 `cat .../mattpocock-skills/.../diagnosing-bugs/SKILL.md`，**第 3 条命令**是 `cat .../pstack/.../tdd/SKILL.md`（与 Matt `tdd` 同名碰撞，模型选了 pstack 版），**第 5 条命令**才读 `poteto-mode/SKILL.md`。
   - 这证明：**两套大而全的 skill 插件同时装在同一个 harness 里时，哪怕关掉 SessionStart hook，仅靠 description 的语义重叠仍会在首轮造成双框架混读**。

3. **Bug fix 正面交锋（`1a-poteto-bug` vs `1b-matt-bug`）**：
   - **代码改动完全一致**：两组对 `src/ledger.js` 的修改生成了**逐字节相同**的 git blob（`54bbc58..53b37bb`），都在 `recalculateOrder` 开头从 `order.items` 重算原始 `subtotalCents`。
   - **验证深度**：两组都补了幂等回归测试（共 4 个测试通过）；`1b-matt-bug` 还额外跑了 120 组折扣/税率组合的重复调用验证（对应 `diagnosing-bugs` Phase 1 的 property/fuzz loop）。
   - **成本差距**：`1a-poteto-bug` 总 input tokens 是 `1b-matt-bug` 的 **2.73×**（896k vs 328k）、output tokens **1.79×**、耗时 **1.70×**（147s vs 86s）。即使 `1a` 触发了 `bug-fix.md` 的 **Focused-fix exception**（跳过了 `why` 和 `architect`），依然读了 12 个 pstack 文件 + 1 个 Matt 文件、运行 `codex-session-effort.mjs`、复制临时目录并派生 1 个 `focused_fix` 子代理（额外吃掉 238k input tokens）。

4. **Refactoring 场景展现了 `poteto-mode` 最强的一面（`2-poteto-refactor`）**：
   - 按 `playbooks/refactoring.md` 严格执行了：先为原本只有 2 条覆盖的 `src/status.js` 补写 **14 条表征测试（characterization tests）** 锁住行为契约（`test/status.test.js`），再读取 `architect` 与 8 个 Principle 叶子文件，派生 `status_refactor` 子代理把 4 段 `if/else` 链收敛为单一 `Map` 状态表（63 行 → 32 行），最后用独立脚本跑了 **700 组新旧实现等价性比对**。
   - 相比之下，Matt skills 里有架构巡检（`improve-codebase-architecture`）和模块词汇（`codebase-design`），但没有这样一套"锁行为 → 减法 → 重塑 → 等价性验证 → 读者负担核查"的操作级重构流程。

5. **协议遵守的短板（非交互式 Codex 环境）**：
   - `poteto-mode` 要求"先把 Playbook 步骤逐字复制到 todolist 工具，无工具时写 `todo.md`"。在 `codex exec` 下，3 组均未调用 `update_plan`，仅 `2-poteto-refactor` 在 `/tmp` 下创建了 `todo.md`，`1a` 和 `3` 跳过了 todolist。
   - `Non-negotiables` 要求在回复中点名每个影响决策的 Principle；`1a` 和 `2` 均未在最终回复中点名，只有 `3` 做到了。

### 三、Project playbooks 校验脚本测试（`check-playbooks-test.sh`）

运行 `bash experiments/003-poteto-mode-routing/check-playbooks-test.sh`：
- 合法扩展（`extends: bug-fix`，`**After** "Verify on the same surface."`）：输出 `Every project playbook matches this pstack's playbooks.`，退出码 `0`。
- 漂移/非法扩展（`extends: bug-fix, nonexistent-playbook` + 不存在的引号锚点）：两条错误全部报出，退出码 `1`。

## 结论

- 显式 `poteto-mode` 的路由和 4 层懒加载机制**确实有效**，但在多插件共存下无法消除 description 级别的跨框架串台（`1a` 首轮同时读了 Matt `diagnosing-bugs` 和 pstack `tdd`）。
- 4 层懒加载省的是"相对于一次性读完 68 个 skill"的开销，**并非相对于轻量工作流的开销**：在 Bug fix 场景中，`poteto-mode` 产出与 Matt `diagnosing-bugs` 逐字节相同的修复，却多花了 **2.73× input tokens** 与 **1.70× 耗时**。
- `playbooks/refactoring.md` 的"表征测试锁契约 + 单一结构建模 + 新旧等价性比对"流程和 `check-playbooks.mjs` 的锚点漂移校验具有明确独立价值，值得拆出借鉴，而不需要引入 `poteto-mode` 整套元路由器。
