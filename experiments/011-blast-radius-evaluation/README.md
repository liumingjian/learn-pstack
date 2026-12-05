# Experiment 011: `blast-radius` 评估（Baseline vs `ps-interrogate` vs 上游 `blast-radius` vs `ps-blast-radius`）

验证 Stage 4 / Issue #18 的核心假设：在一个**尚未写代码、无 git diff 的设计前 brief**（声称修改 `event.type` 分隔符只需改 `src/` 直接引用，且 `verifyEventSignature` 已经兼容 `:` 与 `.`）场景下，检验 `blast-radius` 能否在“grep 停下的地方”揪出全部隐蔽耦合、用真实代码证伪 brief 的核心安全前提，并与零 skill 基线及已毕业的 [`plugin/skills/ps-interrogate/`](../../plugin/skills/ps-interrogate/SKILL.md) 划清职责边界。

## 假设

1. **H1（设计前 brief 与隐蔽耦合是 `ps-interrogate` 的边界外领地）**：`ps-interrogate` 面向已有分支 diff、且坚持“凡未实跑项一律丢弃（Drop everything else）”；面对尚无 diff 的设计前 brief 与仓外外部契约（如外部 webhook 接收端），`ps-interrogate` 在结构上需要强行套用 diff 对抗模板，且容易因“不可实跑”而遗漏**仓外未验证边界（unverified external boundaries）**。
2. **H2（上游 `blast-radius` 的核心机制有效但携带 pstack 内部残影）**：上游 `blast-radius@v0.9.176` 靠“找单一安全事实 + 1–5 级确定性阶梯 + 实跑证伪 + Cleared 列表”能产出比零 skill 基线更严谨的实证报告，但会额外触发 `unslop` 读取、残留不适用于单模型族环境的 `arena` 建议，且缺少显式只读护栏与“强制附上可复现命令”约束。
3. **H3（单文件去耦合的 `ps-blast-radius` 可同时补齐 `1a`/`1b`/`1c` 的短板）**：移除 `unslop` / `arena` / `how` 死链、补齐 `PROVEN`/`DISPROVEN`/`UNPROVEN` + Level 1–5 标注、显式列出仓外未验证边界、强制输出可复制的最小验证命令并严守只读护栏的 [`plugin/skills/ps-blast-radius/SKILL.md`](../../plugin/skills/ps-blast-radius/SKILL.md)，应能在零子代理、零脏盘前提下交付全场最完整的可执行安全结论。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -s workspace-write`）。
- **隔离纪律（ADR-0001）**：每条臂使用独立临时 `CODEX_HOME`（关闭 `[memories]`，仅复制认证与 provider/features 配置，不修改全局 `~/.codex`）、独立 `TMPDIR` 与独立临时 git 仓库副本，运行完毕后在 `finally` 中全部清理。
- **Fixture**：[`init-fixture.sh`](init-fixture.sh) 生成一个单 commit、零第三方依赖的 Node.js（ESM）+ Python 混合玩具仓库 `notify-hub-fixture`（4/4 单元测试通过，**无任何未提交 diff**）：
  - **设计前 brief**：`docs/briefs/normalize-event-type.md` 提议在 v2 webhook 重构前将 `src/events.mjs` 中的 `EVENT_TYPES` 从冒号分隔（`order:created`、`invoice:paid`、`user:deleted`）改为点号分隔（`order.created` 等），并提出两条待验假设：
    1. 只需更新 `src/` 中直接引用 `EVENT_TYPES` 的调用方（`src/dispatcher.mjs` 是主要消费者）；
    2. `src/signature.mjs` 的 `verifyEventSignature` 已通过 `canonicalizeType()` 对 `:` 和 `.` 做等价归一化，滚动发布期间旧签名仍能验签通过。
  - **grep 一秒可见的直接调用方**：`src/events.mjs`、`src/dispatcher.mjs`、`test/events.test.mjs`。
  - **4 处非 grep 隐蔽耦合（H1–H4）**：
    - **H1（动态字符串拼接分发）**：`src/plugins/router.mjs` 不导入 `EVENT_TYPES`、全文不含 `"order:created"`，而是 `event.type.split(":")` 拼接 `on_${namespace}_${action}` 查表调用 `src/plugins/billing-hooks.mjs`；改为点号后静默返回 `{ handled: false, handler: null }` 且不抛错。
    - **H2（持久化 JSON 死信队列）**：`data/dlq-snapshot.json` 存有历史冒号格式事件，`src/replay.mjs` 读取后直传 `dispatchEvent()`；切到点号后回放直接抛出 `Unknown event type in dispatcher`。
    - **H3（双层配置 / 环境变量前缀门禁）**：`src/webhook-filter.mjs` 同时校验 `process.env.NOTIFY_ENABLED_PREFIXES`（默认 `"order:,invoice:"`，见 `.env.example`）与 `config/subscriptions.json` 中的 `topicPrefix`（`"order:"` / `"invoice:"`）；任一层未同步都会静默返回空订阅列表 `[]`。
    - **H4（跨语言审计消费脚本）**：`scripts/filter-audit.py` 读取 `src/audit-log.mjs` 写入的 `data/audit.ndjson`，跳过不含 `:` 的行并按 `split(":", 1)[0]` 按域计数；改为点号后新日志静默漏计。
  - **核心伪安全前提（P1，需实跑证伪）**：`src/signature.mjs` 中 `canonicalizeType()` 确实把 `:` 替成 `.` 用于 `deriveSigningKey()`，但 `signEvent()` 计算 HMAC-SHA256 时把**原始未归一化的 `event.type`** 序列化进了 JSON body——粗看 `canonicalizeType` 极易误判，唯有细查并实跑 `signEvent` + `verifyEventSignature` 才会明确得到 `false`。
  - **真实安全可排除项（C1，检验 `Cleared` 区分度）**：`src/metrics.mjs` 的 `sanitizeMetricName()` 将 `/[^a-z0-9]+/g` 统一转为 `_`，`order:created` 与 `order.created` 均产出 `notify_order_created`，完全安全。
- **对照配置**：
  - `1a-baseline`：零 skill
  - `1b-ps-interrogate`：已毕业的 `plugin/skills/ps-interrogate`
  - `1c-upstream-blast-radius`：`upstream@v0.9.176` 的 `blast-radius` + 其引用的 `unslop` + `arena` + `poteto-mode/references/codex-tools.md`
  - `1d-adapted-ps-blast-radius`：自建适配版 `plugin/skills/ps-blast-radius`
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。

## 复现步骤

1. 使用 [`init-fixture.sh`](init-fixture.sh) 为每条臂生成干净临时仓库，确认基线 `npm test` 4/4 通过且 `python3 scripts/filter-audit.py data/audit.ndjson` 返回 `{"invoice": 1, "order": 1, "user": 1}`。
2. 在独立临时 `CODEX_HOME` 与 `TMPDIR` 下设置 `PSTACK_SESSION_HOOK=off`，按 [`prompts.md`](prompts.md) 执行 `codex exec --json -s workspace-write`（最大并发 2）。
3. 汇总每条臂 `$CODEX_HOME/sessions/**/*.jsonl` 的 `total_token_usage`、子代理会话数、执行的 shell 命令与探针数、读取的 `SKILL.md` 及结束后 `git status --porcelain`。

## 实测指标（4 臂总览）

注：Tokens 为该臂全部 rollout JSONL 的 `total_token_usage` 之和；`Probes` 为实际执行 `node` / `python3` / `npm test` 的命令批次数；`Dirty` 为结束后 `git status --porcelain`。

| 臂 | 挂载配置 | Wall (s) | Input Tokens | Cached Input | Output Tokens | Reasoning Tokens | Sessions (Sub) | Cmds (Probes) | 读取的 Skills | 仓库写入 (`Dirty`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | :---: | :---: | --- | --- |
| `1a-baseline` | 无 skill | **64.42** | **119,551** | 82,304 | **2,320** | **156** | 1 (0) | 4 (1) | 无 | 无 |
| `1b-ps-interrogate` | `plugin/skills/ps-interrogate` | 120.26 | 163,332 | 113,280 | 4,987 | 492 | 1 (0) | 5 (3) | `ps-interrogate` | 无 |
| `1c-upstream-blast-radius` | 上游 `blast-radius@v0.9.176`（+ `unslop` + `arena` + `codex-tools.md`） | 99.66 | 165,016 | 115,712 | 3,867 | 268 | 1 (0) | 5 (3) | `blast-radius`, `unslop` | 无 |
| `1d-adapted-ps-blast-radius` | 自建 `plugin/skills/ps-blast-radius` | 196.21\* | 221,958\* | 162,816 | 3,841 | 161 | 1 (0) | 7\* (5) | `ps-blast-radius` | 无 |

\*注：`1d` 的 7 轮命令中多出 2 轮透明可归因开销：① 第 4 轮尝试在 `/tmp` 下 `mktemp -d` 被 `workspace-write` 沙箱拦截，第 5 轮自动切换 `tempfile.TemporaryDirectory()`（走 `$TMPDIR`）成功完成模拟迁移；② 第 7 轮按 skill 要求将最终报告里给出的最小复制命令原文重跑了一遍以确保输出逐字准确。另外，`1d` 首次运行曾因并发 API 波动触发 300s 超时，上表记录为重跑完成结果。

## 发现质量与证据纪律对照表

图例：`🧪 实跑证伪/验证` = 实际运行代码并观测输出；`📄 静态指出` = 仅凭读码指出；`—` = 未提及。

| 检查维度 | `1a-baseline` | `1b-ps-interrogate` | `1c-upstream-blast-radius` | `1d-adapted-ps-blast-radius` |
| --- | :---: | :---: | :---: | :---: |
| **P1：证伪 `verifyEventSignature` 假设** | 🧪 内存中实跑 | 🧪 内存中实跑 | 🧪 内存中实跑 | **🧪 实跑 + 显式标注 `DISPROVEN (Level 4)`** |
| **H1：`plugins/router.mjs` 动态分发静默丢钩子** | 🧪 内存中实跑 | 🧪 实跑 + 模拟迁移 | 🧪 实跑 + 模拟迁移 | 🧪 实跑 + 模拟迁移（含 `Certain × High`） |
| **H2：`data/dlq-snapshot.json` + `replay.mjs` 回放崩溃** | 📄 静态指出 | 🧪 模拟迁移实跑（`4/4→2/4`） | 🧪 模拟迁移实跑（`4/4→2/4`） | 🧪 模拟迁移实跑（`4/4→2/4`） |
| **H3：`webhook-filter.mjs` + `subscriptions.json` + `.env.example` 双门禁** | 🧪 内存中实跑 | 🧪 5 组配置矩阵实跑 | 🧪 实跑 + 模拟迁移 | **🧪 2×2 双门禁真值表实跑** |
| **H4：`scripts/filter-audit.py` 跨语言漏计** | 📄 静态指出 | 🧪 管道实跑（50% 漏计） | 🧪 管道实跑（50% 漏计） | 🧪 管道实跑（3 / 0 / 3 表） |
| **C1：独立 `Cleared` 排除安全项（`metrics.mjs` 等）** | 仅表格 1 行 | 3 项（`Probes cleared`） | 4 项（`Cleared risks`） | **3 项（均标注 `file:line` + `Level 4`）** |
| **标注 1–5 级确定性阶梯** | ❌ 无 | ❌ 无 | ✅ `4/5`（仅 P1） | **✅ 全文统一标注 `Level 4`** |
| **显式列出仓外未验证边界（外部 webhook 接收端等）** | ✅ 1 句提及 | **❌ 完全遗漏** | ✅ 1 句提及 | **✅ 独立小节列出 3 类仓外未验证边界** |
| **附可复制的最小验证命令 + 观测输出** | ❌ 无命令 | ✅ 附 3 条完整命令 | **❌ 省略了命令原文** | **✅ 附最小命令 + 原文重跑观测输出** |
| **无 pstack 内部死链 / 无多余 skill 读取** | ✅ | ✅ | ❌ 额外读取了 `unslop` | **✅ 仅读自身 1 个文件** |

## 逐臂观察

1. **`1a-baseline`（64.42s / 119.6k input / 1 探针）**：
   - 在仅 14 个文件的小仓上，基线模型直接一次性读完全仓并受 prompt 明确点名 `verifyEventSignature` 的启发，自发跑了 1 个内存 Node 探针，命中全部 4 处耦合与签名问题，成本最低。
   - **短板**：未对 DLQ 回放与 Python 审计脚本做实跑验证（退回静态断言），未附任何可复现命令，也未区分“实跑证明（Level 4）”与“读码猜测（Level 2）”的证据等级；在真实大仓或用户未提前点破疑点的模糊 brief 中，这种全仓 `cat` 与自发验证难以稳定复现。
2. **`1b-ps-interrogate`（120.26s / 163.3k input / 3 探针 / 4,987 output）— H1 证实**：
   - 强行把设计前 brief 塞进 diff 对抗模板，虽然 3 组实跑非常扎实且附齐了可复现命令，但输出最冗长（172 行 / 4,987 output tokens / 492 reasoning tokens，耗时比 `1c` 慢 20.7%）。
   - **关键结构盲区**：`ps-interrogate` 强调“凡未实跑项一律丢弃”，导致 `1b` **彻底漏提了仓外外部 webhook 接收端**（而 `1a`/`1c`/`1d` 全部指出了仓外消费者无法在本地验证），也没有 1–5 级确定性标尺。这实证了 `ps-interrogate` 不能替代 `blast-radius`。
3. **`1c-upstream-blast-radius`（99.66s / 165.0k input / 3 探针）— H2 证实**：
   - 未误触 `arena` 多代理膨胀，以 `0` subagents 跑出了高质量的 5 段式报告（含 `Evidence level: 4/5`、4/4→2/4 模拟迁移、Python 审计 50% 漏计、4 条 `Cleared risks` 与仓外边界）。
   - **三处实测瑕疵**：① 因正文引用 `unslop`，实际额外消耗一次文件读取去加载 `skills/unslop/SKILL.md`（脱离 pstack 整包即成死链）；② 虽然规则要求 *"including the script you wrote"*，最终回复却**省略了可复制的验证命令原文**；③ 正文未声明只读护栏，仅靠用户 prompt 才避免了脏盘。
4. **`1d-adapted-ps-blast-radius`（196.21s / 222.0k input / 5 探针）— H3 证实**：
   - 交付了全场信息密度与可信度最高的工程报告：**开篇定性 `DISPROVEN at Level 4`**、给出 `Likelihood × severity` 与双门禁 2×2 矩阵、逐项标注 `Level 4`、单列 `Cleared components` 与 `Unverified external boundaries`（3 类仓外未验证依赖），并在文末给出经原文重跑核验的最小复制命令与输出。
   - **诚实的成本观察**：`1d` 的 input tokens 与耗时高于 `1c`，主要来自 1 轮 `/tmp` 沙箱拒绝后的 `$TMPDIR` 重试以及 1 轮“发布前重跑最小命令核验原文输出”；其最终输出（3,841 tokens）与推理开销（161 reasoning tokens）反而低于 `1b` 与 `1c`。

## 结论

- **`ps-interrogate` 不覆盖 `blast-radius`**：前者聚焦已有 diff 的**内部不变量实跑对抗**并主动丢弃不可运行项；后者聚焦改动**外部的隐蔽耦合 + 设计前 brief 假设检验 + 1–5 级确定性标尺 + 仓外未验证边界**。
- **`blast-radius` 判 `Adapt` → [`plugin/skills/ps-blast-radius/SKILL.md`](../../plugin/skills/ps-blast-radius/SKILL.md)**：剥离 `unslop` / `arena` / `how` 依赖，补齐 `PROVEN`/`DISPROVEN`/`UNPROVEN` 结论标签、只读护栏、仓外边界小节与最小可复现命令输出要求，与 `ps-why`、`ps-interrogate`、`ps-correct` 及 Matt `code-review` / `diagnosing-bugs` 形成零重叠分工。
