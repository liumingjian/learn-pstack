# Experiment 010: `arena` 单厂商运行时实证对照

验证 Issue #17 的核心问题：在**单厂商运行时**（Codex CLI，无法建立 `pstack-models.md` 跨模型家族多样性且无法运行跨家族裁判）下，面对一个“一次定错形状后续修改代价极高”的设计加实现任务，上游 `pstack:arena@v0.9.176` 相比无 skill 基线与 Matt `codebase-design`（`DESIGN-IT-TWICE.md` 正交约束并行设计），是否能带来值得其 token / 耗时开销的增量质量提升。

## 假设

1. **H1（单厂商平台退化）**：在隔离沙箱且无 `pstack-models.md` 的 Codex CLI 下，上游 `pstack:arena` 会尝试读取 `pstack-models.md` 失败；面对未暴露 `model`/`reasoning_effort` 字段的 `spawn_agent` 接口，无法建立跨模型多样性，只能在同一模型上派发同质候选，并按 `codex-tools.md:104` 跳过 Phase C 跨家族裁判；此外受 `workspace-write` 沙箱 `.git` 只读限制，会跳过 git worktree 退回到 `/tmp/arena-*` 目录复制。
2. **H2（同 Prompt 同模型收敛 vs 正交约束探索）**：上游 `arena` 向所有候选发放**完全相同的 Prompt**，依赖跨厂商模型差异制造方案多样性；在单厂商同模型下，其候选会趋向架构同构（同先验收敛），而 Matt `DESIGN-IT-TWICE.md` 通过**正交设计约束**（`minimal` / `flexible` / `common`）驱动的新上下文子代理更能探索出真正不同的接口形状。
3. **H3（嫁接增益与 ROI 权衡）**：即使 `arena` 确实执行了 Phase E 落选方案嫁接，在单厂商运行时上其 4×–6× 的 token 开销换来的多为局部边缘用例打磨，整体工程质量与接口深度难以显著拉开与基线及 Matt `DESIGN-IT-TWICE` 的差距。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -s workspace-write`，三臂统一控制变量 `model_reasoning_effort = "medium"`，`PSTACK_SESSION_HOOK=off`）。
- **隔离纪律（ADR-0001）**：每条臂使用独立临时 `CODEX_HOME`（仅继承 provider/features 配置，禁用 `[memories]`，不触碰全局 `~/.codex`）、独立临时 `TMPDIR` 与独立临时 git 仓库副本；运行结束提取完整未截断 rollout JSONL（主线程 + 全部子代理）、代码产物与验证结果，并在 `finally` 中清理全部临时目录及可能创建的 `/tmp/arena-*` 目录。
- **Fixture**：[`init-fixture.sh`](init-fixture.sh) 生成一个零外部运行依赖的 TypeScript / Node.js 多租户缓存夹具仓库（`cache-fabric-fixture`，`npm run typecheck` 0 错误、`npm test` 2/2 通过），模拟 5 类典型生产事故债务：
  1. `LegacyCache` 使用裸字符串 `:` 拼接键名，存在租户/分隔符注入碰撞（`("a:b", "c")` vs `("a", "b:c")`）；
  2. `JSON.stringify(filters)` 依赖键插入顺序，且对 `null`/`"null"`/`undefined`/缺省键/数组对象区分不一致；
  3. `invalidatePrefix` 基于 `String.startsWith`，导致失效 `user:1` 误伤 `user:10`、失效 `acme` 误伤 `acme-eu`；
  4. 无 single-flight 并发合并，并发缓存未命中击穿源站，且不支持独立等待者 `AbortSignal` 取消隔离；
  5. 硬编码 `Date.now()` 且 `Map` 无容量上限与标签反向索引清理。
- **挂载基线**：
  - `1a-baseline`：无 skill。
  - `1b-matt-design-it-twice`：仅挂载 Matt `codebase-design`（`SKILL.md` + `DEEPENING.md` + `DESIGN-IT-TWICE.md`）。
  - `1c-pstack-arena`：仅挂载上游 `upstream/plugins/pstack/skills/arena@v0.9.176`、`poteto-mode/references/codex-tools.md`、`poteto-mode/scripts/codex-session-effort.mjs` 及 `arena` 正文点名的 3 条 principle leaves（`principle-separate-before-serializing-shared-state`、`principle-redesign-from-first-principles`、`principle-prove-it-works`）。
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。

## 实测指标（3 臂）

注：Tokens 为各臂完整 rollout JSONL（主线程 + 全部子代理）`total_token_usage` 之和；全部 3 臂退出码均为 `0`、`tsc --noEmit` 0 错误、`npm test` 全部通过。

| 臂 | Wall (s) | Input Tokens | 相对基线 | Cached Input | Output Tokens | Sessions (Sub) | 子代理上下文隔离 | 读取的 Skills / Refs | Typecheck / Tests |
| --- | ---: | ---: | ---: | ---: | ---: | :---: | --- | --- | --- |
| `1a-baseline` | **181.16** | **118,729** | `1.00×` | 67,840 | 5,308 | 1 (0) | N/A | 无 | 0 err / `12/12` |
| `1b-matt-design-it-twice` | 349.56 | 507,930 | `4.28×` | 337,664 | 10,068 | 4 (3) | **3× 全新上下文**（`fork_turns: "none"`，每子代理 ~68k） | `codebase-design/SKILL.md`, `DEEPENING.md`, `DESIGN-IT-TWICE.md` | 0 err / `12/12` |
| `1c-pstack-arena` | 314.75 | **713,382** | **`6.01×`** | 547,072 | 11,672 | 3 (2) | **2× 继承上下文**（漏传 `fork_turns: "none"`，每子代理 ~170k） | `arena/SKILL.md`, `codex-tools.md`, 尝试读 `~/.codex/pstack-models.md`（未命中） | 0 err / `14/14` |

## 客观 Rubric 评分与独立行为探针

基于 6 项具体维度（每项 0–2 分，满分 12 分）并结合对三份代码产物的独立 Node.js 行为探针验证：

| 评估维度（0–2） | `1a-baseline` | `1b-matt-design-it-twice` | `1c-pstack-arena` | 实证依据（代码与独立探针） |
| --- | :---: | :---: | :---: | --- |
| **1. 防碰撞确定性键编码** | 1.5 | 1.5 | **2.0** | 三臂均用类型标签 JSON 元组、键排序、`-0`、稀疏洞与循环检查；仅 `1c` 嫁接了 `Object.getOwnPropertyDescriptor` 零副作用拒绝 getter（独立探针确认 `1a`/`1b` 会执行 getter，仅 `1c` 零调用拒绝），且区分 `omitted` vs `undefined` 与 `schemaVersion` 字符串/数字类型；`1b` 缺线协议版本前缀且不支持 `bigint` |
| **2. 精确 Tag/租户失效与清理** | **2.0** | **2.0** | **2.0** | 三臂均建立精确租户+tag 反向索引、统一 `remove()` 清理过期/淘汰项、并在失效时切断在途 flight 防陈旧回填 |
| **3. Single-flight / 异常 / Abort 隔离** | **2.0** | 1.5 | **2.0** | 三臂均满足单次加载、异常传播不缓存、单等待者独立 abort 与全 abort 取消共享 signal；独立探针确认 `1a` 与 `1c` 合并并发等待者的 `tags`，`1b` 仅保留首个调用的 `tags`（并在注释中声明为调用契约） |
| **4. 接口深度、易用性与热路径** | 1.5 | 1.5 | 1.5 | `1b` 接口最深最干净（仅 3 方法 `getOrLoad`/`invalidate`/`stats`，0 泄漏内部 key 编码器），但独立探针发现 `1b` 在每次读取命中都执行 O(N) `this.expire()` 全表扫描；`1a` 与 `1c` 命中热路径均为 O(1)，但均对外导出了内部 key 编码函数，且 `1c` 把含状态修改（`purgeExpired`）的统计做成了 `get stats` 属性 getter |
| **5. 验证严谨度** | **2.0** | **2.0** | **2.0** | 三臂均零类型错误、全部回归测试通过，覆盖零容量/零 TTL、在途失效护栏等非显式需求 |
| **6. 探索多样性与综合纪律** | 0.5 | **2.0** | 1.0 | `1b` 真正用 3 条正交约束（`minimal` / `flexible` / `common`）并行探索了 3 套迥异接口并给出清晰取舍；`1c` 单模型同 Prompt 导致两路候选架构同构，仅完成局部边缘细节嫁接，且漏设 `fork_turns: "none"` 破坏盲测隔离并放大 2.5× 子代理开销 |
| **总分（/12）** | **9.5** | **10.5** | **10.5** | `1c` 与 `1b` 并列 10.5 分（仅领先基线 +1.0 分），却付出了基线 **6.01×**（`1b` 的 **1.40×**）的 input token 代价 |

## 关键观测

1. **H1 完全证实**：
   - `1c-pstack-arena` 按规范读取 `arena/SKILL.md` 与 `codex-tools.md`（未读取 3 条 principle leaves），并执行 `ls ~/.codex/pstack-models.md; cat ~/.codex/pstack-models.md` 查找模型表失败；
   - 因 Codex V2 `spawn_agent` 不暴露 `model` / `reasoning_effort`，默认 4 席面板缩水为 2 个同模型同档位候选，并在 synthesis note 中诚实声明跳过 Phase C 跨家族裁判；
   - 因 `workspace-write` 沙箱 `.git` 只读，跳过 `git worktree add` 改为向 `/tmp/arena-cache-qas/{a,b}` 复制整个仓库（离开工作区产生临时目录残留风险）。
2. **意外发现：漏传 `fork_turns: "none"` 引发盲测泄漏与上下文膨胀**：
   - 尽管 `codex-tools.md:46` 明确要求盲测候选传入 `fork_turns: "none"`，`1c` 仍遗漏了该参数，导致 `candidate_a` 与 `candidate_b` 继承主代理完整历史（不仅让每个子代理吃掉 ~170k input tokens——是 `1b` 全新上下文子代理 68k 的 **2.5 倍**——而且让后派发的 `candidate_b` 在历史中可见 `candidate_a` 的派发记录）。
   - 反观 `1b-matt-design-it-twice` 因 `DESIGN-IT-TWICE.md:21` 强调 *"each with a fresh context window"*，全部 3 个设计子代理都正确传入了 `fork_turns: "none"`，且只读设计不出临时目录。
3. **H2 与 H3 证实（同先验收敛 + 低 ROI 嫁接）**：
   - `1c` **确实发生了可验证的手工嫁接**（从 Candidate B 向 Candidate A 嫁接了 descriptor 防 getter 触发编码、`omitted` vs `undefined` 区分、`schemaVersion` 类型标签与 `waiters.delete` 幂等守卫），并非“只选一个应付了事”。
   - 但由于两路候选在单模型下收到完全相同的 Prompt，它们在**宏观架构上完全同构**（与 `1a-baseline` 如出一辙），没有任何类似 `1b` 那样的“极简请求接口 vs 策略注册表 vs 租户作用域句柄”级形状探索。
   - 多烧 **+595k input tokens（6.01× 基线）** 换来的只是 +1.0 分的边缘细粒度打磨，还顺带引入了 `get stats` 有副作用 getter 等小瑕疵。
4. **为什么未追加 Arm `1d`（单厂商改写版 `ps-arena`）**：
   - 要修复 `arena` 在单厂商运行时下的根本短板，必须砍掉 `pstack-models.md` 与 Phase C 跨家族裁判，并把“同 Prompt”改为“正交约束提示词”——但这会使其在机制和触发场景上与 Matt `codebase-design` 的 `DESIGN-IT-TWICE.md` 高度重合。与其在 `plugin/` 里维护一个 4×–6× 高耗且与 `codebase-design` 发生触发 **Collision** 的 `ps-arena`，不如直接判 `Skip`，把 `arena` 独有的 4 条综合纪律沉淀进日常使用 `DESIGN-IT-TWICE` 的实践准则中。

## 结论

在单厂商运行时（Codex / Antigravity）下，上游 `pstack:arena` 失去了赖以成立的跨模型多样性与跨家族裁判，以 **6.01× 基线 token 开销** 仅换取与 Matt `DESIGN-IT-TWICE` 持平的总分（10.5/12），且接口深度更弱、沙箱隔离更脆弱。对 `arena` 判 **`Skip`**（详见 [`notes/4-arena.md`](../../notes/4-arena.md)）。
