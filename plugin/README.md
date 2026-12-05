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
