# learn-pstack

一个公开的学习仓库：深度解读 [pstack-claude](https://github.com/michael-denyer/pstack-claude) 的设计原则与使用场景，通过隔离实验验证每个 skill，最终有选择地把它们与 Matt Pocock skills 组合进日常开发。

## Language

### 学习对象

**pstack**:
本仓库学习的 skill 体系，特指 michael-denyer 维护的 Claude Code / 多 harness 移植版 pstack-claude。
_Avoid_: P Stack, Pistack, pstack 全家桶

**Cursor pstack**:
Lauren Tan（poteto）为 Cursor 编写的原版 pstack，**pstack** 的上游；只作为设计意图的参考。
_Avoid_: 原版、官方版

**Matt skills**:
Matt Pocock 的 skill 集合，是日常开发的主框架；**pstack** 只作为它的补充。
_Avoid_: Mata Skill, 主框架 skill

**Upstream Snapshot**:
`upstream/` submodule 当前锁定的 **pstack** 版本；所有 **Skill Note** 都必须注明基于哪个快照。
_Avoid_: 最新版、master

**Upstream Sync**:
一次有意的 **Upstream Snapshot** 升级，附一条只覆盖已学 / 在学 skill 的变化解读。
_Avoid_: 追版本、同步上游

**Reference Source**:
用于解读 **pstack** 的外部原始资料，一律使用英文原文（目前是 Kaito 在 Zenn 上的 *Cursor pstack* 一书）；翻译版只供个人阅读，不作为论证依据。
_Avoid_: 教材、参考书、译本

**Book Claim**:
**Reference Source** 中关于 pstack 设计或用法的一条说法；在被 **Upstream Snapshot** 源码或 **Sandbox Experiment** 证实前，一律视为假设。
_Avoid_: 书上说、结论

### 学习过程

**Skill Note**:
针对一个 pstack skill（或一组紧密相关的 skill）的中文深度解读。
_Avoid_: 笔记、总结

**Sandbox Experiment**:
在 `experiments/NNN-slug/` 下的一个自包含小项目，只在项目级目录引入当前被测的 pstack skill，用来验证某个具体假设。
_Avoid_: 测试、demo、试用

**Coexistence Experiment**:
一种 **Sandbox Experiment**，刻意同时放入 pstack skill 与对应的 **Matt skills**，观察两者的触发与冲突。
_Avoid_: 对比测试

**Collision**:
一个 pstack skill 与某个 **Matt skills** 或 harness 内置能力在名称、触发描述或工作流职责上重叠。
_Avoid_: 冲突、打架（口语可用，文档里用 Collision）

**Graduation**:
一个 pstack skill 达到全部五项标准：读懂设计意图与触发场景、完成至少一个 **Sandbox Experiment**、写出 **Collision** 分析、给出 **Verdict**、把验证过的结论沉淀进个人工程知识库。
_Avoid_: 学完、掌握

**Verdict**:
**Graduation** 时给出的三选一结论：**Adopt**（原样采用）、**Adapt**（改写或拆用）、**Skip**（不采用）。
_Avoid_: 评分、推荐度

### 采纳

**Curated Plugin**:
本仓库 `plugin/` 下由本人维护的插件，只收录 **Verdict** 为 Adopt / Adapt 的 skill，统一加 `ps-` 前缀，不带任何会话级注入。
_Avoid_: pstack 插件、精简版 pstack

**Session Injection**:
harness 在每次会话开始时自动注入的指令（例如 pstack 的 SessionStart hook 注入的路由要求）。
_Avoid_: 启动提示、全局提示
