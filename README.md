# learn-pstack

深度解读并学习 [pstack-claude](https://github.com/michael-denyer/pstack-claude)（Lauren Tan 的 Cursor pstack 的多 harness 移植版）的公开学习仓库。

**目标**：在弄清 pstack 的整体设计、实现机制与使用场景之后，再有选择地把其中的 skill 引入日常开发，与 [Matt Pocock skills](https://github.com/mattpocock/skills) 优势互补——而不是一次性引入全家桶、让两套 skill 互相干扰。

日常环境：Claude Code、Antigravity、Codex。

## 原则

1. **先理解，再使用。** 没读懂设计意图和触发场景的 skill，不进日常项目。
2. **隔离实验。** 学习期 pstack 不装到任何全局位置，只在 `experiments/` 的沙盒里引入被测 skill（[ADR-0001](docs/adr/0001-no-global-install-sandbox-only.md)）。
3. **Matt skills 是主框架，pstack 是补充。** 采纳走自建 Curated Plugin，统一 `ps-` 前缀，不带会话注入（[ADR-0002](docs/adr/0002-curated-plugin-ps-prefix-no-injection.md)）。
4. **可追溯。** 解读都基于 `upstream/` 锁定的版本，按需同步（[ADR-0003](docs/adr/0003-upstream-submodule-on-demand-sync.md)）。

术语见 [GLOSSARY.md](GLOSSARY.md)。

## 资料与知识流向

```
Reference Source（英文原文：Zenn 书 + upstream 源码，未验证）
   → 本仓库：Book Claim → Sandbox Experiment → Verdict
   → 个人工程知识库：只收验证过的结论（毕业一个，沉淀一页）
```

主要 Reference Source：Kaito, [*Cursor pstack*](https://zenn.dev/sc30gsw/books/7ff701b9811d04)（Zenn，英文）。注意它讲的是 Cursor 原版，书中说法需对照 `upstream/` 核实。本仓库只做章节引用与转述，不转载原文。

## Graduation（毕业标准）

一个 skill 必须满足全部五项才算毕业：

- [ ] 读懂设计意图与触发场景（Skill Note）
- [ ] 至少一个 Sandbox Experiment
- [ ] 与 Matt skills / harness 内置能力的 Collision 分析
- [ ] Verdict：Adopt / Adapt / Skip
- [ ] 把验证过的结论沉淀进个人工程知识库（一页 wiki，来源指回本仓库的笔记与实验）

进度用 [GitHub Issues](https://github.com/liumingjian/learn-pstack/issues) 跟踪，一个 skill（组）一个 issue。

## 学习路线

| 阶段 | 内容 | 方式 |
| --- | --- | --- |
| ① 系统层 | SessionStart hook、`poteto-mode` 路由、`setup-pstack` 与 model sheet | 读源码 + 实验：看它如何接管会话 |
| ② 原则 | 24 个 `principle-*` | 只读，提炼设计哲学 |
| ③ 与 Matt 重叠 | `tdd`、`teach`、`interrogate`/`thermos` ↔ `code-review`、`architect` ↔ `codebase-design`、`reflect`/`correct` ↔ `retro` … | Coexistence Experiment，逐对比较 |
| ④ pstack 独有 | `arena`、`blast-radius`、`correct`、verification 系列 … | Sandbox Experiment |
| ⑤ 长尾 | 其余 skill | 按需 |

## 目录

```
GLOSSARY.md          术语
docs/adr/            关键决策
docs/agents/         给 agent 的约定（issue tracker、标签、领域文档）
docs/upstream-sync/  上游同步日志
notes/               Skill Note，按学习阶段编号
experiments/         NNN-slug/ 沙盒实验
plugin/              Curated Plugin（毕业产物）
upstream/            pstack-claude submodule（锁定版本）
```

首次 clone：`git clone --recurse-submodules https://github.com/liumingjian/learn-pstack`。

## 致谢与许可

pstack 版权归 Lauren Tan 与 Michael Denyer（MIT）。本仓库的笔记与实验以 MIT 发布；`plugin/` 中收录的 skill 保留原始署名与 NOTICE。
