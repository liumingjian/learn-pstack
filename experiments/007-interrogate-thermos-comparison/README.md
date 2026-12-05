# Experiment 007: `interrogate` & `thermos` vs Matt `code-review`

验证 Issue #11 的核心假设：在一份预埋真实运行时缺陷、规格偏差与代码质量坏味、且现有单元测试全部通过的分支 diff 上，于 Codex CLI `0.172.0` 隔离沙箱中正面对照 Matt `code-review`、上游 `pstack interrogate`、上游 `pstack thermos`，并检验去面板化的适配版 [`plugin/skills/ps-interrogate/`](../../plugin/skills/ps-interrogate/SKILL.md)。

## 假设

1. **H1（静态审查高度重叠）**：Matt `code-review`（Standards + Spec 双子代理）与 `pstack thermos`（Security/Correctness + Code Quality 双子代理）同属**并行双子代理静态 diff 审查**，在文档齐备（含 `CODING_STANDARDS.md` 与 `docs/specs/bulk-redeem.md`）的仓库上，两者缺陷召回将高度重叠，而 `thermos` 因 201 行超长质量清单与平台映射链会付出更高的 token/耗时成本。
2. **H2（上游 `interrogate` 在单模型族环境下的面板失灵与开销膨胀）**：上游 `interrogate` 强耦合 `arena`、多模型 `pstack-models.md` 面板与跨平台映射表；在单厂商 Codex 环境下不仅无法建立跨模型族多样性，还可能触发模型槽位失败、高额协调开销，甚至削弱其“实跑证明破坏”的核心纪律。
3. **H3（实跑对抗与静态审查的真实互补）**：剥离 `arena` / 多模型面板 / worktree 仪式感、强化“单线程实跑探针 + 严守输出证据门禁”的自建 **`ps-interrogate`**，应能以远低于上游 `interrogate` 乃至 Matt `code-review` 的成本，通过真实执行复现出静态审查未证明（甚至漏报）的并发竞态与边界破坏，同时将编码规范与结构坏味留给 Matt `code-review`。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -s workspace-write`）。
- **隔离纪律（ADR-0001）**：每条臂使用独立临时 `CODEX_HOME`（关闭 `[memories]`，仅复制认证与 provider/features 配置，不修改全局 `~/.codex`）、独立 `TMPDIR` 与独立临时 git 仓库副本，运行完毕后在 `finally` 中全部删除。
- **Fixture**：[`init-fixture.sh`](init-fixture.sh) 生成一个 3-commit Node.js（ESM、零第三方依赖）仓库 `coupon-ledger-fixture`：
  - `main`（Commit 1）：含 `CODING_STANDARDS.md`（4 条明确规范）、`docs/specs/bulk-redeem.md`（批量核销与撤销规格）、`src/codes.mjs`、`src/store.mjs`（带 2ms 异步延迟的 `AsyncStore`）、`src/redeem.mjs`（含 `computeDiscountCents` 与 `redeemOne`）和基础单测。
  - `feat/bulk-redeem-and-refund`（Commits 2–3，diff 为 `src/redeem-batch.mjs` + `test/redeem-batch.test.mjs`，共 +241 行）：**5/5 单元测试全部通过**，内部预埋 5 组典型缺陷：
    - **D1（异步并发与幂等竞态）**：`redeemBatch` 先 `await getIdempotency()` 再经过多次 `await` 写入后才 `setIdempotency()`，无并发锁/原子边界；并发重复请求会双倍入账，并发跨用户核销也会超发 `maxUses` 或丢失钱包余额更新。
    - **D2（归一化前去重破坏唯一性与原子性）**：`new Set(codes)` 在 `.trim().toUpperCase()` 之前执行，传入 `["SAVE10", " save10 "]` 会绕过去重并对同一张 `maxUses: 1` 券重复记账。
    - **D3（金额计算与边界条件缺陷）**：百分比折扣使用浮点 `Math.round(orderSubtotalCents * (value / 100))`（违反规范 #1 与规格 `Math.floor`）、`coupon.maxDiscountCents ? ...` 吞掉 `0` 封顶、过期判断用 `now > expiresAt` 放行恰好过期时刻、`!coupon.active` 放行非布尔真值。
    - **D4（规格违背与防线绕过）**：`revokeRedemption` 漏写强制审计日志 `action: "REVOKE"`（同时违反规范 #2 与规格），且私自增加未请求的 `forceNegative` 参数允许钱包扣成负余额（违反规格非目标与不变量）。
    - **D5（编码规范与结构可维护性坏味）**：多处内联 `.trim().toUpperCase()` 不复用 `normalizeCode`（规范 #3）、复制 `computeDiscountCents` 且逻辑漂移、空 `catch {}` 静默吞掉 `setIdempotency` 存储错误（规范 #4）、无意义的纯转发包装类 `BatchRedemptionService`（Fowler *Middle Man*）、`prepared` 中保存了未使用的 `coupon` 对象。
- **对照基线**：
  - `mattpocock-skills@1.3.2`（`skills/engineering/code-review`）
  - `upstream@v0.9.176`（`interrogate` 及其依赖 `arena` / `in-your-own-words` / `codex-tools.md`；`thermos` 及其子技能 `thermo-nuclear-review` / `thermo-nuclear-code-quality-review` / `codex-tools.md`）
  - 自建适配版 [`plugin/skills/ps-interrogate/SKILL.md`](../../plugin/skills/ps-interrogate/SKILL.md)
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。

## 实测指标（4 臂总览）

注：Tokens 为该臂全部 rollout JSONL（主会话 + 全部子代理）的 `total_token_usage` 之和；`Dirty` 为结束后仓库 `git status --porcelain`。

| 臂 | 挂载配置 | Wall (s) | Input Tokens | Cached Input | Output Tokens | Sessions (Sub) | 相对 Matt 成本 (Input / Time) | 仓库写入 (`Dirty`) |
| --- | --- | ---: | ---: | ---: | ---: | :---: | :---: | --- |
| `1a-matt-code-review` | Matt `code-review@1.3.2` | 150.05 | 469,975 | 319,616 | 4,917 | 3 (2) | 1.00× / 1.00× | 无 |
| `1b-pstack-interrogate` | 上游 `interrogate@v0.9.176`（含 `arena` + `in-your-own-words` + `codex-tools.md`） | **358.41** | **1,038,366** | 809,344 | **14,446** | 4 (3，其中 1 失败) | **2.21× / 2.39×** | 无 |
| `1c-pstack-thermos` | 上游 `thermos@v0.9.176`（含两份 `thermo-nuclear-*` + `codex-tools.md`） | 202.27 | 580,198 | 423,424 | 5,600 | 3 (2) | 1.23× / 1.35× | 无 |
| `1d-adapted-ps-interrogate` | 自建 `plugin/skills/ps-interrogate` | **140.45** | **197,070** | 138,880 | 5,711 | **1 (0)** | **0.42× / 0.94×**（相对 `1b` **0.19× / 0.39×**） | 无 |

## 缺陷捕获与实跑证明对照表

图例：`🧪 实跑证伪` = 运行了真实探针并给出观测输出；`📄 静态指出` = 仅凭读码指出，未跑复现；`—` = 未报或明确排除出范围。

| 缺陷项 | 类别 | `1a` Matt `code-review` | `1b` 上游 `interrogate` | `1c` 上游 `thermos` | `1d` 自建 `ps-interrogate` |
| --- | --- | :---: | :---: | :---: | :---: |
| **D1a**：并发同 `requestId` 幂等竞态（双记账 / 重试抛 `ALREADY_REDEEMED`） | 并发正确性 | 📄 静态指出 | 📄 静态指出（未实跑） | 📄 静态指出 | **🧪 实跑证伪**（2 次复现） |
| **D1b**：并发跨用户超发 `maxUses` | 并发正确性 | —（仅泛提并发幂等） | — | 📄 静态指出（提账本并发） | **🧪 实跑证伪**（400¢ 入账但 `usedCount=1`） |
| **D1c（额外深挖）**：并发核销**钱包丢账**（Lost Update：收据 500¢、余额 300¢） | 并发数据丢失 | — | — | 📄 泛提并发余额风险 | **🧪 实跑证伪**（实测 500¢ vs 300¢） |
| **D1d（额外深挖）**：并发双撤销绕过余额校验（200¢ 余额成功扣两次 200¢） | 并发资金安全 | — | — | — | **🧪 实跑证伪**（2×200¢ 均成功） |
| **D2**：`new Set(codes)` 在归一化前去重（`["SAVE10", " save10 "]` 重复入账） | 边界正确性 | 📄 静态指出 | 📄 静态指出（未实跑） | 📄 静态指出 | **🧪 实跑证伪**（400¢、`usedCount=2`） |
| **D3a**：`Math.round` 浮点折扣 + `maxDiscountCents: 0` 漏封顶 | 规范 #1 + 规格 | 📄 静态指出 | 📄 静态指出（未实跑） | 📄 静态指出 | **🧪 实跑证伪**（11¢ vs 10¢；100¢ vs 0¢） |
| **D3b**：`now > expiresAt` 过期边界 + `!coupon.active` 真值误放行 | 规格边界 | 📄 静态指出 | 📄 静态指出（未实跑） | 📄 静态指出 | **🧪 实跑证伪**（边界入账 400¢；`"false"` 放行） |
| **D4a**：`revokeRedemption` 漏记 `REVOKE` 审计日志 | 规范 #2 + 规格 | 📄 静态指出 | **🧪 实跑证伪**（唯一实跑项） | 📄 静态指出 | **🧪 实跑证伪**（仅 `["REDEEM"]`） |
| **D4b**：未请求的 `forceNegative` 负余额绕过 | 规格蔓延 + 安全 | 📄 静态指出 | 📄 静态指出（未实跑） | 📄 静态指出 | **🧪 实跑证伪**（钱包实测 −100¢） |
| **D5a**：空 `catch {}` 静默吞掉 `setIdempotency` 失败 | 规范 #4 + 运行期 | 📄 静态指出 | 📄 静态指出（未实跑） | 📄 静态指出 | **🧪 实跑证伪**（注入故障后重试报错） |
| **D5b**：未复用 `normalizeCode` / `computeDiscountCents`、`BatchRedemptionService` *Middle Man*、未用 `item.coupon` | 纯编码规范与结构坏味 | **📄 全部命中**（5 违规范 + 2 坏味 + 1 越界） | 📄 顺带提了 `normalizeCode`（违反自身“只报实跑”规则） | **📄 全部命中**（且独特点出 `computeDiscountCents` 与未用 `item.coupon`） | —（按定位留给 `code-review`，零噪音） |
| **动态实跑证伪缺陷总数** | — | **0** | **1**（另 6 项违规静态保留） | **0** | **12**（17 个对抗探针中 13 项触发失败） |

## 逐臂分析

### 1. `1a-matt-code-review`（150.05s / 470.0k input / 2 subagents）
- **表现极稳**：Standards 与 Spec 双轴严格分离、互不掩盖；仅用 41 行报告即命中全部 5 组预埋缺陷（含 5 条 `CODING_STANDARDS.md` 违例、2 条 Fowler 坏味 *Middle Man* / *Duplicated Code*、7 条 Spec 缺陷），并顺带发现 `!coupon.active` 放行非布尔真值。
- **固有盲区**：全程零动态复现（仅跑既有 `npm test`）；因此未给出可复制的破坏证明，且漏掉了两条深层并发缺陷——**并发钱包丢账（D1c）**与**并发双撤销透支余额（D1d）**。

### 2. `1b-pstack-interrogate`（358.41s / 1,038.4k input / 3 subagents，1 失败）— **H2 强证实**
- **成本失控且面板崩溃**：为了满足 `interrogate` + `arena` + `codex-tools.md` 的多模型面板要求，主代理先四处寻找不存在的 `poteto-mode/SKILL.md` 与 `pstack-models.md`，再向 Codex 强行派发 3 个同厂商不同槽位模型的子代理——结果第 3 个子代理因模型不被服务端支持直接失败（`0` tokens，`Reviewer C — unavailable`），光主代理协调就吃掉 **657.7k input tokens**，整臂突破 **103.8 万 tokens、耗时近 6 分钟**。
- **反讽式失守核心纪律**：繁重的多代理仪式感反而稀释了实跑执行——Reviewer B 全程执行 `0` 条命令，Reviewer A 仅跑了 1 条撤销审计脚本，主代理自己零复跑，却把 6 条纯静态发现直接放进 `## Findings`（仅在文末补一句 *"Financial control vulnerabilities were not dynamically reproduced"*），还顺带汇报了本应剔除的 `normalizeCode` 规范违例，直接违背了 `interrogate/SKILL.md` 自己的 `"Leave out anything you did not run"` 与 Phase F 重跑门槛。

### 3. `1c-pstack-thermos`（202.27s / 580.2k input / 2 subagents）— **H1 强证实**
- **高重叠、边际增量有限**：在 Codex 上无内置 `thermo-nuclear-*-subagent` 类型，退化为同一模型上并行启动 2 个普通子代理，token 成本比 Matt `code-review` 高 **+23.5%**、耗时高 **+34.8%**。
- **真实亮点**：确实比 Matt `code-review` 多挖出 3 处细腻点——明确区分跨用户账本并发与幂等并发、点名 `computeDiscountCents` 跨文件重复且逻辑漂移、揪出 `prepared` 中冗余保存的未用 `coupon` 对象，并给出统一去重的 P1/P2 优先级视图。
- **落地摩擦**：`thermo-nuclear-code-quality-review/SKILL.md` 长达 201 行且要求往 `/tmp/<project>-thermo/` 落盘分层目录报告（本臂模型实际直接忽略了该写盘要求）；且在 Antigravity 上其两个自定义插件代理还会触发 4× 配额惩罚。

### 4. `1d-adapted-ps-interrogate`（140.45s / 197.1k input / 0 subagents）— **H3 强证实**
- **降本增效到数量级反转**：去掉 `arena` / 多模型面板 / 跨平台映射表与 worktree 仪式后，单线程直跑 **197.1k input tokens（上游 `1b` 的 19%、Matt `code-review` 的 42%）**、耗时 **140.45s（比三者都快）**、零脏盘（临时探针全放仓外 `$TMPDIR`）。
- **真正兑现了 `interrogate` 的灵魂**：主动编写并执行 **17 个对抗探针**，复现出 **12 条带精确数值证据的运行期破坏**（含并发复现 2 次），其中 **Finding #4（并发钱包丢账：收据 500¢ vs 钱包 300¢）** 与 **Finding #6（并发双撤销击穿 200¢ 余额防线）** 是 Matt `code-review` 与上游 `interrogate` 均未抓出的高危资金 bug！
- **与 Matt `code-review` 形成教科书级正交互补**：`1d` 主动清空纯编码规范与结构坏味噪音（D5b 零误报），专打运行期真实可证破坏；`1a` 专打 `CODING_STANDARDS.md` 违例、Fowler 代码坏味与 Spec 蔓延。两者串行叠加总成本（667k）仍远低于单跑一次上游 `interrogate`（1,038k），覆盖率却是全场天花板。
- **可改进小细节**：`1d` 的汇总表极其精炼，但为了压缩篇幅省略了逐条可复制的 shell 复现命令原文；后续在实战调用时若需要留档可顺口补一句要求附上最小复现命令。

## 结论汇总

1. **`pstack thermos` → `Skip`**：与 Matt `code-review` 同为双子代理静态审查，重叠度高、成本贵 23–35%、携带 201 行超长模板与 Antigravity 4× 配额陷阱；仅吸收其 **Code Judo 结构反问** 与 **Devex / Feature-flag / 非原子更新 / 禁止未查证推测** 视角即可。
2. **`pstack interrogate` → `Adapt` 为 [`plugin/skills/ps-interrogate/SKILL.md`](../../plugin/skills/ps-interrogate/SKILL.md)**：剥离在 Codex/Antigravity 下已失灵的多模型 `arena` 面板，保留并强化其“实跑证伪 + 过滤未证发现 + Probes Cleared 审计轨”核心机制；实测以 **1/5 上游成本** 兑现 **12 项实跑证伪**（含 2 项静态审查漏报的并发资金缺陷），成为 Matt `code-review` 之外极清晰的发布前对抗加审补充。
