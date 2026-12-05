# 3 · 重叠对照：pstack `tdd` ↔ Matt `tdd`（及 `diagnosing-bugs`）

- **Upstream Snapshot**：`v0.9.176`（`upstream/plugins/pstack/skills/tdd/SKILL.md`，另有 `tools/forks.json:327` policy fork 与 `tools/generate.mjs:194,625-642` frontmatter 改造）
- **Matt 对照基线**：`mattpocock-skills` `1.3.2`（`skills/engineering/tdd/{SKILL.md,tests.md,mocking.md,agents/openai.yaml}` 与 `skills/engineering/diagnosing-bugs/SKILL.md`）
- **Issue**：#9
- **Reference Source**：Ch [35](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/32928b)（书中依据 Cursor pstack `0.15.51`）
- **实验**：[005-tdd-comparison](../experiments/005-tdd-comparison/README.md)（Codex CLI `0.172.0` 隔离沙箱 4 组 8 臂：双插件同名碰撞 + Bug Fix 1v1 + Feature 1v1 + 无测试框架边界 1v1）
- **Verdict**：**`Skip`**（不以 `ps-tdd` 收录进 `learn-pstack/plugin/`；保留 Matt `tdd` + `diagnosing-bugs` 作为唯一测试与排障主线，仅将 2 条高信号纪律沉淀进个人工程知识库）

## 一句话

虽然两者都叫 `tdd`，但其实是**错位同名**：Matt `tdd` 是覆盖新功能与修 bug 的**全场景 TDD 方法论**（pre-agreed seams、vertical slicing、anti-patterns、system-boundary mocking、重构留到 review），而 pstack `tdd` 的标题直接叫 **`# TDD Bug Fix`**——它只是一个 41 行的**单点 bug 回归测试微流程**，甚至不包含书里提到的“先红后绿 git commit 顺序”（该规则住在 `poteto-mode/playbooks/bug-fix.md`）。经实测，`pstack-claude` 剥离了原版 `disable-model-invocation: true` 后与 Matt `tdd` 同装会导致 Codex 双向混读（新功能场景多耗 2.14× input tokens）；**因此直接 `Skip` skill 本身，只吸收其 `0.9.21` fork 强化的「红灯失败内容举证」与「反坏测试/反弱化断言」两条轻量习惯。**

## 设计意图与触发场景

pstack `tdd` 的定位非常窄，用作者自己的话说：

> "When fixing a bug with a clear, cheap test path, make the broken behavior executable before changing production code. The goal is a focused regression test that fails before the fix and passes after it."
> — `upstream/plugins/pstack/skills/tdd/SKILL.md@v0.9.176`

它核心解决两个在 AI 修 bug 时的常见失效模式：

1. **假红灯 / 事后补测试**：agent 修完 bug 再补一个永远通过的测试，或者先写了测试但因为拼错函数名/缺 fixture 报错就误以为“复现了 bug”。
2. **为了流程硬写烂测试**：为了满足“必须写测试”的口号，在一个缺乏测试基础设施的小修里堆满脆弱 mock、强绑内部实现或大改无关 fixture。因此它明确提出 *"Prefer no new test over a bad test"*，允许并鼓励在成本过高时降级为最接近的可执行检查（脚本、手复命令、浏览器自动化、日志断言）。

**触发边界（与原版书的分叉点）**：

- **原版 Cursor pstack（Ch 35）**：带 `disable-model-invocation: true`，模型永不自动触发，只由用户显式 `/tdd` 或 `/poteto-mode` 在 `bug-fix` playbook Step 5 拉起。
- **`pstack-claude` 移植版（`v0.9.8` 起）**：`upstream/tools/generate.mjs:194,625-642` **强制剥离了所有公开 skill 的 `disable-model-invocation: true`**（检测到即报错），且 Codex `allow_implicit_invocation: false` 仅写给 `principle-*` 叶子 skill（`generate.mjs:94,962`）。因此 `pstack/skills/tdd/SKILL.md` 在 Claude Code / Codex / Antigravity 中均变为**模型可隐式触发的公开 skill**，完全依赖 `description` 自我约束：
  > `"Use only when the user explicitly asks for TDD, a failing test, or a regression test, OR when the bug has an obvious cheap local test target. Skip when the test path is unclear, expensive, integration-heavy, or not requested."`

## 实现机制（`upstream@v0.9.176`）

`upstream/plugins/pstack/skills/tdd/SKILL.md@v0.9.176` 全文仅 41 行，无附属脚本与参考文档，包含 4 段结构：

1. **Workflow（6 步单点回归闭环）**：
   1. **Understand the bug**：厘清预期行为、当前行为、受影响路径与最小可观测复现。
   2. **Choose the narrowest executable check**：优先复用该路径已有单测/组件/集成测试；若无显而易见的廉价路径，**不要为了走流程从零搭框架**。
   3. **Write the failing test first**：只加最小聚焦测试，编码预期行为而非镜像当前实现。
   4. **Run the new test before fixing**（**`pstack-claude` `0.9.21` 独立 policy fork**，`upstream/tools/forks.json:327-332`）：确认测试因预期原因失败，且**必须引用失败内容而非断言代码行**——区分三类同样印红的情况：
      - 抛异常（exception）；
      - 空结果对比字面量（empty result against a literal）；
      - **预期的行为不匹配（predicted mismatch）**——只有最后一种证明测试真的在测这个 bug。
   5. **Fix the bug**：做满足预期行为的最小生产改动，保持周边契约不变。
   6. **Rerun the regression test**：确认转绿。
2. **If a Failing Test Is Impractical**：降级为最接近的可执行检查（脚本、手复命令、浏览器自动化、快照比对、日志断言或聚焦集成检查）；明确定义 5 类 **bad test**（主要测 mock、编码当前实现细节、依赖时序/无关全局状态、小修搭重基建、证明完就想删掉的测试）。
3. **Guardrails（5 条护栏）**：
   - 不为迁就错误实现而改测试；
   - 除非预期行为确实变化且理由清晰，否则**不弱化既有断言**；
   - 保持聚焦，避免大范围 fixture 扰动或无关覆盖率扩张；
   - Flaky bug 尽量做成确定性测试并记录锁定的信号；
   - 发现更大一类同类问题时，先落单点回归路径，再考虑 sibling coverage。
4. **Final Response（显式举证契约）**：
   - 点名修前失败测试/检查并**引用修前失败输出（trimmed to the diff）**；
   - 点名修后通过测试及周边验证；
   - 若无法展示修前失败，必须说明原因并写明替代回归检查。

### 关于「先红后绿提交（failing repro commit before fix commit）」的源码核查

这是阅读 Ch 35 时极易产生的误解：**`tdd/SKILL.md` 本身一字未提 git staging 或 commit 顺序**。该规则实际分散在另外两个文件里：

- `upstream/plugins/pstack/skills/poteto-mode/playbooks/bug-fix.md@v0.9.176` 第 13–14 行：
  > *"Stage the commits so the failing repro lands before the fix in git history. See the **tdd** skill for the failing-test-first cadence when the bug has a cheap local test path... This is the canonical **sequence-verifiable-units** principle skill, the failing test first and the fix on top."*
- `upstream/plugins/pstack/skills/principle-sequence-verifiable-units/SKILL.md@v0.9.176` 第 13 行：
  > *"Deliver in the order that proves the work: the failing test first, then the fix... Each commit lands on its own."*

因此，脱离 `poteto-mode` 单独使用 `pstack/skills/tdd` 时（如实验 005 的 `2a-pstack-bug`），agent 不会自动拆出“先红 commit、后绿 commit”。

## Book Claims 核对表（Ch 35 vs `upstream@v0.9.176`）

| Book Claim（Ch 35，基于 Cursor pstack `0.15.51`） | `upstream@v0.9.176` 实证状态 | 证据与差异说明 |
| --- | --- | --- |
| `/tdd` 只处理 bug fix 回归测试，不指导新功能 test-first 设计 | **一致** | `skills/tdd/SKILL.md:6` 标题即为 `# TDD Bug Fix`；实验 005 `3a` 印证其套用到新功能时表头仍称 `Before fix / After fix`。 |
| `/tdd` 配置了 `disable-model-invocation: true`，模型绝不根据对话自动触发 | **已分叉（移植版已移除）** | `tools/generate.mjs:194,625-642` 在 `v0.9.8` 主动删除了所有公开 skill 的该字段；实验 005 `1a`/`1b` 实证其在 Codex 中会与 Matt `tdd` 竞争并被自动同读。 |
| 6 步流程 + 强调“因正确原因失败”（区分拼写错与 bug 本身） | **上游一致 + 移植版增强** | `pstack-claude` 自 `v0.9.21` 新增 policy fork（`forks.json:327`），进一步硬化为“引用失败输出内容而非断言行，区分异常 / 空值 / 预期不匹配，并在 Final Response 中 trimmed to the diff”。 |
| 当写测试需要重基建/脆弱 mock/生产专有状态时，不强加新测试，降级为最接近的可执行检查 | **一致** | `skills/tdd/SKILL.md:10,21-25` 完整保留 *"Prefer no new test over a bad test"*。 |
| `bug-fix` Playbook Step 5 要求先提交失败复现 commit，再提交修复 commit，并在有廉价测试时指向 `/tdd` | **一致（但归属不在 `tdd` 内）** | 确在 `poteto-mode/playbooks/bug-fix.md:13-14` 与 `principle-sequence-verifiable-units` 中；`tdd/SKILL.md` 自身无任何 git commit 规则。 |
| Guardrails 禁止弱化既有断言（如 `toBe(1)` → `toBeGreaterThanOrEqual(1)`） | **一致** | `skills/tdd/SKILL.md:29-30`。 |

## 与 Matt skills 的 Collision 与逐维对比

### 1. 同名碰撞（Name & Trigger Collision）

- **直接同名**：Matt `tdd`（`name: tdd`）与 pstack `tdd`（`name: tdd`）完全冲突。
- **Codex 实测表现**（实验 005 `1a` / `1b`）：Codex 会加上插件前缀并列展示 `mattpocock-skills:tdd` 与 `pstack:tdd`，但因为 `pstack-claude` 移除了 `disable-model-invocation: true` 且两者 description 均命中 `TDD` / `failing test` / `fix bugs`，当用户使用裸名 `Use the tdd skill` 时，**无论修 bug 还是开发新功能，模型都会首轮同时读取两家 `SKILL.md`**（新功能场景 input tokens 从 204k 膨胀至 437k，**2.14×**）。
- **Antigravity 风险更严重**：Antigravity 的技能注册直接以目录/frontmatter 裸名 `name` 暴露，没有 `plugin:skill` 双前缀消歧，若同时安装会产生直接覆盖或不可控阴影。
- **ADR-0002 验证**：本实验再次证明不能整包共装，必须坚持「同名默认归 Matt；只有经评估具备独立增量价值的才以 `ps-` 前缀改名收录」。

### 2. 方法论与盲区对照（pstack `tdd` ↔ Matt `tdd` + Matt `diagnosing-bugs`）

因为 pstack `tdd` 本质上是“Bug Fix 回归测试协议”，公平对照必须把 **Matt `tdd`** 与 **Matt `diagnosing-bugs`**（特别是 Phase 1/2/5）放在一起看：

| 维度 | pstack `tdd`（41 行） | Matt `tdd`（174 行，含 `tests.md`/`mocking.md`） | Matt `diagnosing-bugs`（138 行，修 bug 主线） |
| --- | --- | --- | --- |
| **适用范围** | 仅 Bug Fix 单点回归 | 新功能开发 + Bug Fix 通用 TDD | 疑难 bug & 性能回归全诊断闭环 |
| **领域词汇 / 架构对齐** | 无 | 开局查 `GLOSSARY.md`、ADR，边界不明查 `codebase-design` | 开局查 `GLOSSARY.md`、ADR |
| **测试边界（Seam）协商** | 无（agent 自行挑最窄既有测试） | **Pre-agreed seams**：写测试前向人确认 seam 及“能捕什么/会漏什么” | Phase 5 强调 **correct seam**；无合适 seam 则将其作为架构问题报告 |
| **开发循环切片** | 单点 1 次红→绿（多用例时易批量写完） | **Vertical slices / tracer bullets**，明确反 horizontal slicing | 最小化复现 → 单点回归 → 重跑原始未最小化反馈环 |
| **反模式覆盖** | 坏测试清单（mock 重、绑实现、时序/全局状态）+ **不弱化既有断言** | **Implementation-coupled**、**Tautological**（公式自证）、**Horizontal slicing** + 正反代码示例 | 禁止无红灯闭环就猜根因；禁止未标记的 debug log |
| **Mock 边界设计** | 仅警示“不要主要测 mock” | 专章 `mocking.md`：仅系统边界 mock、DI、SDK-style 接口优于泛化 fetcher | Phase 1 给出 10 级反馈环阶梯（test → curl → CLI → browser → replay → harness → fuzz → bisect → diff → HITL） |
| **测试不可行时的降级** | **强项**：*"Prefer no new test over a bad test"* → 降级为脚本/手复/日志/浏览器 | 未讨论“放弃写测试”（默认调用即确定要做 TDD） | **更完整**：Phase 1 10 级阶梯 + Phase 5 允许不写假安全测试并记录 seam 缺失 |
| **重构时机** | 未提及 | **明确剥离**：*Refactoring is not part of the loop*（留到 `code-review`） | Phase 6 专注清理 `[DEBUG-...]` 与一次性原型 |
| **红灯证据与终态汇报** | **强项（`0.9.21` fork）**：区分异常/空值/预期不匹配，强制 `Final Response` 引用 trimmed-to-diff 失败内容 | 仅写 *Red before green*，无汇报格式契约（实验 `2b`/`3b` 均只泛泛称“failed before fix”） | Phase 1/2 要求展示脱敏命令与 exact symptom，但无 diff-quote 硬格式 |
| **Git 提交顺序** | 不在 `tdd` 内（依赖 `bug-fix.md`） | 未强制双 commit | Phase 6 要求把正确根因假设写入 commit/PR message |

## Sandbox / Coexistence Experiment 摘要

完整搭建、prompt、8 臂指标与 diff 分析见 [experiments/005-tdd-comparison/README.md](../experiments/005-tdd-comparison/README.md)。核心实证结论：

1. **碰撞代价可量化**：关闭 hook 后，双插件共存下裸名调用 `tdd` 在 Bug Fix（266k vs 165k/220k）与 Feature（437k vs 204k，**2.14×**）上都触发了两家 `SKILL.md` 同读。
2. **修复等价但习惯不同**：同一 `notify-dispatcher` 重试重复记账 bug 上，`2a-pstack-bug` 与 `2b-matt-bug` 产出了**逐字节相同**的生产修复代码；`2b` 严格执行 vertical slicing，`2a` 产出了更具体的红灯断言差异汇报，且两者均未自动拆“先红后绿双 commit”。
3. **新功能场景 Matt 全面占优**：`3b-matt-feature` 以更少命令与 token（204k / 7 cmds vs 222k / 8 cmds）完成更完整的 6 个测试；`3a-pstack-feature` 出现明显的 `Before fix / After fix` 话术错位。
4. **无测试框架边界（`4a` vs `4b`）**：面对无既有测试框架且沙箱禁网的 `check-health.mjs`，Matt `mocking.md` 引导 `4b` 直接在 `fetch` 系统边界用 Node 原生 `--import` + `node:test` 落地进程级测试（140k / 5 cmds / 56.8s），比先撞 `EPERM` 再改方案的 `4a`（183k / 7 cmds / 65.1s）更干脆。
5. **暴露 Matt `tdd` 的真实短板**：在 `2b` 与 `3b` 中，Matt `tdd` 都没有在最终回复里引用具体的红灯失败输出，且在非交互运行里跳过了输出 seam 权衡说明——说明它缺少一条像 pstack `tdd` `## Final Response` 一样硬的终态证据约定。

## Verdict：`Skip`

- **判定理由**：
  1. Matt `tdd` + Matt `diagnosing-bugs` 在功能覆盖（新功能 + bug 修复）、工程深度（pre-agreed seams、vertical slicing、tautological/implementation-coupled 反模式、system-boundary mocking、10 级 feedback loop）上已经压倒性覆盖 41 行的 pstack `tdd`。
  2. 单独以 `ps-tdd` 收录一个“仅限 bug fix 的精简版 TDD”，不仅增加日常选型摩擦（修 bug 时在 `tdd`、`diagnosing-bugs`、`ps-tdd` 之间三选一），还会丢失 `bug-fix.md` 里的先红后绿 commit 编排。
  3. pstack `tdd` 相对 Matt 生态的真实净增量极其精炼，直接沉淀进个人工程知识库（并在需要严格回归证据时用一句 prompt 激活）即可，无需维护独立 skill。
- **沉淀进个人工程知识库（`pstack-adoption.md`）的 2 条可复用纪律**：
  1. **红灯失败内容举证（源自 `pstack-claude` `0.9.21` fork）**：用 Matt `tdd` 修 bug 或加功能时，要求汇报修前失败输出的关键 diff/实际 vs 预期值，确认不是拼写异常或空值误报（呼应 `principle-prove-it-works`：*"Red is a colour, not a measurement"*）。
  2. **反坏测试与反弱化断言护栏**：小 bug 找不到干净 seam 时坚持 *"Prefer no new test over a bad test"*（转用 Matt `diagnosing-bugs` Phase 1 的可执行反馈环），且绝不通过放宽既有断言来让测试变绿；当 PR 需要审阅者直观看到复现时，可按 `bug-fix.md` + `principle-sequence-verifiable-units` 显式拆分「红灯复现 commit → 修复 commit」。
