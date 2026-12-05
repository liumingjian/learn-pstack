# Curated Plugin (`learn-pstack/plugin`)

只收录经评估毕业为 **`Adopt`** 或 **`Adapt`** 的 pstack skill，严格遵循 [ADR-0002](../docs/adr/0002-curated-plugin-ps-prefix-no-injection.md)：

- 统一使用 `ps-` 前缀，避免与 Matt Pocock skills 及各 harness 内置命令冲突。
- **零 `SessionStart` hook**、零全局路由指令、零 `pstack-models.md` 依赖。
- 完整保留上游 MIT 署名与来源记录（见 [LICENSE](LICENSE) 与 [NOTICE.md](NOTICE.md)）。

## 已毕业 Skills

| Skill | Verdict | 来源评估 | 定位与与 Matt skills 分工 |
| --- | --- | --- | --- |
| [`ps-why`](skills/ps-why/SKILL.md) | `Adapt` | [notes/3-teach-how-why-vs-matt-teach.md](../notes/3-teach-how-why-vs-matt-teach.md)（Issue #10） | 只读 Git/PR/ADR 代码考古与认识论举证（引用作者原话、显式标注推断、反迎合预埋假说、声明记录空白）；需要调研外部文档并落盘 Markdown 报告时改用 Matt `research`。 |
| [`ps-interrogate`](skills/ps-interrogate/SKILL.md) | `Adapt` | [notes/3-review-interrogate-thermos-vs-code-review.md](../notes/3-review-interrogate-thermos-vs-code-review.md)（Issue #11） | 发布前实跑对抗加审：针对高风险改动编写并执行真实复现探针，只报告经运行输出证伪的并发/边界/原子性/不变量缺陷（不改仓、不报风格坏味）；常规静态规范与规格审查仍用 Matt `code-review`。 |
| [`ps-correct`](skills/ps-correct/SKILL.md) | `Adapt` | [notes/3-reflect-correct-vs-retro.md](../notes/3-reflect-correct-vs-retro.md)（Issue #13） | 仓库级重复错误结构防错（2 次成类 → 架构 > 类型 > 带修复指引 lint/CI > 行为测试 > 文档兜底，真实历史违规红→绿举证并修剪 `AGENTS.md`/`CLAUDE.md` 过期 prose）；会话级环境诊断与 steering 审计仍用 Matt `retro`。 |
| [`ps-blast-radius`](skills/ps-blast-radius/SKILL.md) | `Adapt` | [notes/4-blast-radius.md](../notes/4-blast-radius.md)（Issue #18） | 改动前 / 方案评审前的只读非 grep 影响半径分析：排查动态分发、落盘数据/协议、配置与跨语言消费者，按 1–5 确定性阶梯实跑证伪/证实核心安全断言并单独列出仓外边界；既有 diff 内部对抗破防用 `ps-interrogate`，静态审查用 Matt `code-review`。 |
| [`ps-create-verification-skill`](skills/ps-create-verification-skill/SKILL.md) | `Adapt` | [notes/4-verification-skills.md](../notes/4-verification-skills.md)（Issue #20） | 0→1 为项目生成持久化端到端驱动 skill（`verify` + `Doctor` + Feature Map + 独立证据留存），标准化 `.agents/skills/verify/` 与沙盒回退；后期迭代巡检用 `ps-maintain-verification-skill`，代码缝隙 TDD 用 Matt `tdd`，单次 bug 复现用 `diagnosing-bugs`。 |
| [`ps-maintain-verification-skill`](skills/ps-maintain-verification-skill/SKILL.md) | `Adapt` | [notes/4-verification-skills.md](../notes/4-verification-skills.md)（Issue #20） | 1→N 审计与更新既有项目 `verify` skill 与 Feature Map：默认单 agent 查源码（仅 8+ feature 扇出）、单协调者串行实跑、三类分诊（文档漂移 / harness 缺口 / 产品回归）、严禁改产品代码。 |
| [`ps-create-formal-verification-skill`](skills/ps-create-formal-verification-skill/SKILL.md) | `Adapt` | [notes/4-verification-skills.md](../notes/4-verification-skills.md)（Issue #20） | 0→1 为并发/状态机/重试/租约等高危不变量生成持久化形式化检查 skill（本地无外置证明器时默认直测生产代码的零依赖确定性调度/有界状态搜索），强制 mutation-kill 证伪；后续代码变动对齐用 `ps-maintain-formal-verification-skill`。 |
| [`ps-maintain-formal-verification-skill`](skills/ps-maintain-formal-verification-skill/SKILL.md) | `Adapt` | [notes/4-verification-skills.md](../notes/4-verification-skills.md)（Issue #20） | 1→N 将既有形式化验证 skill 与代码重新对齐：按 `sync commit..HEAD` 查变更与新写入者、先按代码更新再重跑、通过时安全 mutation-kill、失败时逐行回放区分漂移与真 bug。 |
| [`ps-deslop`](skills/ps-deslop/SKILL.md) | `Adapt` | [notes/4-hygiene-benchmark-refactor.md](../notes/4-hygiene-benchmark-refactor.md)（Issue #21） | 提交前分支 diff 清理 AI 废话代码（多余叙述注释、可信类型路径上的异常防御检查、`as any` 逃生舱、单调用薄包装与深嵌套），吸收 `no-comments` 合理注释保留规则并保持公开签名与测试绿灯；只读审查用 Matt `code-review`。 |
| [`ps-benchmark-checklist`](skills/ps-benchmark-checklist/SKILL.md) | `Adapt` | [notes/4-hygiene-benchmark-refactor.md](../notes/4-hygiene-benchmark-refactor.md)（Issue #21） | 性能数字汇报前 7 问核验闸门（瓶颈剖析、配置对等、物理/Amdahl 上限、错误/等价性、≥5 次交替复现、端到端占比、真实执行确认），缺项强制给 `inconclusive`，杜绝虚高提速标题。 |
| [`ps-refactor`](skills/ps-refactor/SKILL.md) | `Adapt` | [notes/4-hygiene-benchmark-refactor.md](../notes/4-hygiene-benchmark-refactor.md)（Issue #21） | 源自 `poteto-mode/playbooks/refactoring.md` 的保行为结构重构流程：改代码前先写并跑通刻画测试 → 领域表/类型替代零散分支 → 先减后增 → 小步绿灯 + 新旧等价验证 + 读者负担对比；发现重构点用 Matt `improve-codebase-architecture`，新模块接口设计用 `codebase-design`。 |
