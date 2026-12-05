# 4 · `arena`：多候选并行竞标与手工嫁接在单厂商运行时是否成立

- **Upstream Snapshot**：`v0.9.176`（`upstream/plugins/pstack/skills/arena/SKILL.md`，对照 `e36d113` / `v0.9.140`、`08e8285` / `#548`、`a2f7d91` / `v0.9.77` 历史，以及 `plugins/pstack/models.json`、`tools/forks.json`、`skills/poteto-mode/references/{codex-tools,agy-tools}.md`、`skills/{architect,interrogate,blast-radius}/SKILL.md`、`skills/poteto-mode/playbooks/{feature,eval}.md`）
- **Matt 对照基线**：`mattpocock-skills` `1.3.2`（`skills/engineering/codebase-design/{SKILL.md,DESIGN-IT-TWICE.md}`、`skills/engineering/prototype/SKILL.md`）
- **Issue**：#17
- **Reference Source**：Ch [25-1](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/2df1db)（`/architect` 与三并行技能分工）、Ch [25-2](https://zenn.dev/sc30gsw/books/7ff701b9811d04/viewer/2df1db-2)（`/arena` 角色、调用方与六阶段流程）；书中依据 Cursor pstack
- **实验**：[010-arena-evaluation](../experiments/010-arena-evaluation/README.md)（Codex CLI `0.172.0` 隔离沙箱 3 臂对照：无 skill 基线 vs Matt `codebase-design` / `DESIGN-IT-TWICE.md` vs 上游 `pstack:arena@v0.9.176`）
- **Verdict**：**`Skip`**（不收录进 `plugin/`；日常多方案探索保留 Matt `codebase-design`（`DESIGN-IT-TWICE.md`）+ `prototype` 为主框架，吸收 `arena` 独有的 4 条盲评与手工嫁接纪律）

## 一句话

`pstack arena` 的设计哲学是**“用跨模型多样性打破单次生成的路径依赖，再用跨家族盲评裁判选基底、按第一性原理手工嫁接落选精华”**——但在我们实际使用的**单厂商运行时（Codex / Antigravity）**上，其两大核心支柱（多模型家族面板与 Phase C 跨家族裁判）在平台层结构性不可用。实验 010 在“多租户缓存键与并发失效引擎”设计加实现任务上给出清晰实证：上游 `arena` 退化为 2 个同模型同 Prompt 候选，并因漏传 `fork_turns: "none"` 造成盲测上下文泄漏、跳过 git worktree 外溢复制到 `/tmp/arena-*`、跳过 Phase C 裁判；虽然确实完成了可验证的局部边缘细节嫁接，却烧掉 **713.4k input tokens（基线的 6.01×、Matt `DESIGN-IT-TWICE` 的 1.40×）**，总分（10.5/12）与 Matt `DESIGN-IT-TWICE` 打平（仅比 118.7k 的基线高 +1.0 分），且在接口深度上反输给用**正交约束提示词**探索出 3 套异构形状的 Matt `DESIGN-IT-TWICE`。因此判 **`Skip`**，仅将 `arena` 的盲评 rubric、第一性原理手工嫁接、收敛/剧烈分歧判据等 4 条高价值纪律沉淀为工程规范。

## 设计意图、六阶段机制与上游演化

### 1. 六阶段工作流解剖（`upstream/plugins/pstack/skills/arena/SKILL.md@v0.9.176`）

`arena` 解决的问题很明确：**“when one attempt at a non-trivial artifact would lock in the wrong shape”**（`SKILL.md:3`），典型场景包括缓存键格式、协议/状态机设计、架构骨架或存在多种合理形态的实现。与 `/swarm`（分片覆盖或竞速出报告）不同，`arena` 让所有候选做**同一道题**，最终交付**单一综合产物 + synthesis note**。

| 阶段 | 职责 | 关键纪律与依赖（`SKILL.md@v0.9.176`） |
| --- | --- | --- |
| **Phase A: Frame** | 框定契约与隔离环境 | ① 明确产出物；② 制定 3–6 条可打分 rubric，**只给主代理和裁判、严禁给候选**（L23）；③ 从 `pstack-models.md` 的 `arena runners` 行或 `#models` 选模型；④ 每候选独立输出目录（优先 git worktree，否则 `/tmp/arena-<slug>/candidate-<n>/`，L25，引用 `principle-separate-before-serializing-shared-state`） |
| **Phase B: Fan out** | 同轮并发派发 | 单条消息 `run_in_background: true` 并发 N 个候选；**所有候选收到完全相同的 Prompt**，附共享 grounding 路径、专属输出路径与“说明考虑并拒绝了哪些替代方案”的要求；允许 N-1 掉线继续（L29–L31） |
| **Phase C: Cross-judge** | 跨家族只读盲评 | 必须等所有 Phase B 候选写完后才派发 1 个只读裁判，从 `arena cross-judge pool` 选**与主代理不同模型族**的首个可用项；裁判按路径标签盲评各项 rubric 并推荐基底（L35） |
| **Phase D: Pick a base** | 逐项打分择基底 | 主代理通读全部候选并逐条按 rubric 打分，与裁判结果交叉校验（一致即确认，分歧则排查偏见或模糊 rubric）；优先选“未来维护者最易扩展且不破坏不变量”的基底，平手按 Laziness Protocol 选边界更干净 / API 更小者（L39–L41） |
| **Phase E: Graft** | 手工嫁接与收敛分歧规则 | 从每个落选者挑 1–2 处精华，按 `principle-redesign-from-first-principles` **手工重写融入基底单一心智模型**，禁止机械拼接（L45）；**全员收敛同形 = 强共识直接交付无需嫁接；剧烈分歧 = Phase A 欠约束，退回重框定重跑而非取折中平均**（L47） |
| **Phase F: Verify** | 实跑验证综合产物 | 按 `principle-prove-it-works` 验证最终产物；若验证暴露问题，要么 Phase A 有误重来，要么漏嫁接了某候选的处理（回到 Phase E），绝不打补丁掩盖（L51） |

### 2. 上游调用网络与近期演化（`v0.9.77` → `v0.9.176`）

- **在 pstack 中的角色定位**：`arena` 既是用户显式调用的独立 skill，也是整个体系的**多模型并发底座**：
  - `architect/SKILL.md:18`：大型或有争议设计交由 `arena` 跑多候选；
  - `poteto-mode/playbooks/feature.md:12`：实现存在多种合理形态（错误处理、抽象层、测试结构）时用 `arena` 委托编码；
  - `poteto-mode/playbooks/eval.md:20-21`：Eval 盲测直接复用 `arena` Phase B + Phase C；
  - `interrogate/SKILL.md:24-32`：复用 Phase A(3–4) + B + F，刻意跳过 C/D/E 保留全部实证发现；
  - `blast-radius/SKILL.md:37`：大范围改动时以 `arena` 方式询问多模型并合并风险。
- **近期关键演进与 `forks.json` 检查**：
  - `upstream/tools/forks.json@v0.9.176` **未对 `arena/SKILL.md` 登记独立 policy fork**，但移植版通过 `models.json` 生成机制与平台映射文档完成了深度改写：
    - `a2f7d91`（`v0.9.77`）：将默认 `panel` 扩展为 4 个同厂商 Claude 别名槽位（`opus`、`fable`、`sonnet`、`haiku`）；
    - `e36d113`（`v0.9.140`）：随全局瘦身将 Phase A step 3 与 Phase C 精简压缩，同时把 `architect` 默认必调 `arena` 改为条件触发；
    - `e66f85f`：接入 Antigravity（`agy-tools.md`）平台映射；
    - `08e8285`（`#548`）：针对 Codex `spawn_agent` 的 `model`/`reasoning_effort` 字段未必暴露的现实，在 `Reasoning effort` 节与 `codex-tools.md` 新增 schema 检查门控，并规定 Codex 上仅在裁判与暂定胜者确属不同模型族时才跑 Phase C。

## Book Claims 核对表（Ch 25-1 / Ch 25-2 vs `upstream@v0.9.176` 与 Experiment 010）

- **📖 Book Claim (ch. 25-1 / 25-2)**：`✅ confirmed` — `/arena` 让 N 个候选子代理独立解决同一问题，挑出最易扩展的基底后手工重写嫁接落选方案的精华，产出单一综合产物与 synthesis note，区别于 `/swarm` 的分片覆盖/竞速报表。证据：`upstream/plugins/pstack/skills/arena/SKILL.md@v0.9.176` (L3, L18–L55)。
- **📖 Book Claim (ch. 25-1 / 25-2)**：`✅ confirmed` — `/arena` 被 `/architect`、Feature Playbook 第 4 步、Eval Playbook、`/interrogate` 与 `/blast-radius` 共同复用，各自按需取用其子阶段（例如 `/interrogate` 跳过 C/D/E）。证据：`upstream/plugins/pstack/skills/{architect,interrogate,blast-radius}/SKILL.md@v0.9.176` 与 `poteto-mode/playbooks/{feature,eval}.md@v0.9.176`。
- **📖 Book Claim (ch. 25-2)**：`⚠️ differs in port` — 书称缺失模型表时 Phase B 默认并发 3 个跨厂商候选（Fable + Opus + Gemini），且 Phase C 裁判必须来自**不同供应商（vendor）**（Fable 与 Opus 属同一厂商，不能互审）。在 `pstack-claude@v0.9.176` 中：① `models.json` 默认 `arena runners` 与 `arena cross-judge pool` 均改为 **4 个同厂商别名槽位**（`opus`, `fable`, `sonnet`, `haiku`），不再含跨厂商模型；② Phase C 判定口径从“跨供应商（vendor）”放宽为“跨模型族（family）”（`arena/SKILL.md:24,35`）；③ 在 Codex / Antigravity 单厂商运行时必须跳过 Phase C（`codex-tools.md:104`、`agy-tools.md:79`）。
- **📖 Book Claim (ch. 25-2)**：`✅ confirmed`（实测在 Codex 沙箱发生执行退化） — 所有候选拿到相同 Prompt，3–6 条 rubric 只给主代理与裁判而不给候选，且各候选分得独立输出位置（优先 git worktree，否则 `/tmp/arena-<slug>/candidate-<n>/`）。规范见 `upstream/plugins/pstack/skills/arena/SKILL.md@v0.9.176` (L20–L29)；但 `experiments/010-arena-evaluation` 臂 `1c` 实测暴露两处工程退化：① Codex `workspace-write` 沙箱 `.git` 只读迫使其放弃 worktree 改为外溢复制 `/tmp/arena-*`；② 主代理遗漏 `codex-tools.md:46` 的 `fork_turns: "none"`，导致候选继承主上下文，破坏盲测隔离并放大子代理 token 2.5×。
- **📖 Book Claim (ch. 25-2)**：`✅ confirmed` — 全员收敛视为强共识直接采用无需嫁接；剧烈分歧说明题意欠约束需退回 Phase A 重框定，绝不取折中平均；嫁接必须手工融入同一心智模型。证据：`upstream/plugins/pstack/skills/arena/SKILL.md@v0.9.176` (L45–L47)。但 `experiments/010-arena-evaluation` 表明：在单模型同 Prompt 下，“收敛”往往不是跨视角共识，而是**同先验收敛**（架构与基线高度同构），削弱了 `arena` 的核心假设。
- **📖 Book Claim (ch. 25-2)**：`⚠️ differs in port` — 书称模型覆盖表位于 Cursor 的 `~/.cursor/rules/pstack-models.mdc`。在 `pstack-claude@v0.9.176` 中改为按 runtime 分发的 `pstack-models.md`（Codex 需粘贴入 `AGENTS.md` 或放在 `~/.codex/pstack-models.md`，Antigravity 位于系统受保护路径 `~/.gemini/config/pstack-models.md` 并靠 `SessionStart` hook 注入；`codex-tools.md:67`、`agy-tools.md:44`），与 ADR-0001 / ADR-0002（无全局模型表、无 Session Injection）天然相悖。

## Collision 分析与单厂商运行时约束

### 1. 与 Matt skills 及宿主内置能力的 Collision

| 维度 | `pstack arena` (`v0.9.176`) | Matt `codebase-design` (`DESIGN-IT-TWICE.md`) | Matt `prototype` (`1.3.2`) |
| --- | --- | --- | --- |
| **适用范围** | 任意“单次容易锁死错误形状”的非平凡产物（设计稿、代码、算法、协议等） | 深模块**接口与 seam 设计**的多方案探索 | 抛弃式验证：**逻辑/状态机**（单文件交互 HTML）或 **UI 变体**（单路由切换） |
| **多样性来源** | **跨模型家族/跨厂商 + 相同 Prompt**（在单厂商下失效） | **单厂商友好：3–4 条正交设计约束 Prompt**（极简接口 / 最大灵活 / 最常见调用方 / Ports & Adapters） | 显式要求多套截然不同的视觉变体或交互状态推演 |
| **子代理隔离与开销** | 每候选独立 worktree 或 `/tmp/arena-*` 完整写代码 + 可选只读裁判（实测 713k tokens，6.01× 基线） | 3–4 个只读全新上下文子代理（`fork_turns: "none"`），零文件拷贝（实测 508k tokens，4.28× 基线） | 单线程就地生成抛弃式原型，不写测试不打磨 |
| **收敛与综合方式** | 隐藏 rubric 逐项打分 + 跨家族裁判 + 第一性原理手工嫁接 + Phase F 实跑验证 | 逐一呈现、按 depth/locality/seam 对比、强观点推荐或提出 hybrid | 人工点击/切换验证后把结论折回正式代码、原型归档到抛弃分支 |
| **触发 Collision** | 描述含 *"when one attempt at a non-trivial artifact would lock in the wrong shape"*（移植版已移除 `disable-model-invocation`） | 与 `codebase-design`（隐式触发，*"your first idea is unlikely to be the best"*）及 `prototype` 在“探索多种方案避免锁死第一想法”上直接重叠 | 仅在 UI/状态机快速试错场景部分重叠 |

### 2. Codex 与 Antigravity 单厂商运行时的硬约束

1. **Codex CLI（实测验证）**：
   - 单供应商环境；当前 multi-agent V2 宿主 `spawn_agent` 不暴露 `model` 与 `reasoning_effort` 字段（实验 010 实证），导致 `arena` 连 `codex-tools.md:65` 退而求其次的“变动 reasoning effort 模拟多样性”都无法生效；
   - `codex-tools.md:104` 规定裁判与暂定胜者同家族或家族未知时必须跳过 Phase C；
   - `workspace-write` 沙箱将 `.git` 设为只读（`codex-tools.md:120`），阻断 `git worktree add`，迫使 `arena` 把项目复制到工作区外的 `/tmp/arena-*`，带来清理与越界隐患；
   - 在 ADR-0001 下不存在 `~/.codex/pstack-models.md`，每次触发都会白跑一次模型表探测。
2. **Antigravity (`agy`)**：
   - `agy-tools.md:42,48,79` 明确指出 `invoke_subagent` 的 `Model` 参数仅支持 `inherit`/`pro`/`flash`/`flash_lite` 四个同家族档位，**无法指定跨厂商或特定模型版本**，并明确禁止人为跨档位伪造多样性；
   - `agy-tools.md:79` 强制要求单家族下**跳过 Phase C 跨家族裁判**；
   - 若关闭 `SessionStart` hook（ADR-0002），受系统保护边界限制无法由代理读取 `~/.gemini/config/pstack-models.md`（`agy-tools.md:44`）；
   - 并行起 N 个 `self` 写代码子代理（配合 `Workspace: "share"` 或 `"branch"`）会成倍消耗配额与上下文，而缺乏跨模型信号支撑。

## Sandbox Experiment 摘要（Experiment 010）

完整夹具、Prompt、全量 JSONL 指标与独立探针结果见 [experiments/010-arena-evaluation/README.md](../experiments/010-arena-evaluation/README.md)。在多租户防碰撞缓存键、精确 tag/租户失效与 single-flight 独立取消引擎任务上（Codex CLI `0.172.0`，统一 `medium` 推理档位）：

| 实验臂 | Wall (s) | Input Tokens | 相对基线 | Sessions (Sub) | 架构形状多样性 | 真实嫁接 | Rubric 得分 (/12) | 关键差异 |
| --- | ---: | ---: | ---: | :---: | :---: | :---: | :---: | --- |
| `1a-baseline` | **181.16** | **118,729** | `1.00×` | 1 (0) | ❌（单次直出） | N/A | 9.5 | 一次写就完整实现 + 12/12 测试通过，热路径 O(1)，仅少 getter 防护与多余导出 |
| `1b-matt-design-it-twice` | 349.56 | 507,930 | `4.28×` | 4 (**3**, `fork_turns:"none"`) | **✅（3 套异构接口）** | 综合收敛 | **10.5** | 探索了极简请求 / 策略注册 / 租户句柄 3 种形状；产出**全场最深 3 方法公共接口、0 泄漏内部 helper**；小缺口是读取命中全表扫过期与未合并并发 tags |
| `1c-pstack-arena` | 314.75 | **713,382** | **`6.01×`** | 3 (**2**, 漏 `fork_turns:"none"`) | ❌（两路架构同构） | **✅（局部边缘项）** | **10.5** | 查找 `~/.codex/pstack-models.md` 失败、跳过 worktree 复制到 `/tmp/arena-*`、跳过 Phase C 裁判；真实嫁接了 descriptor 防 getter 触发与 `omitted` 区分，但子代理上下文膨胀 2.5× 且把有副作用的清理藏进 `get stats` getter |

**实验对判定的决定性启示**：
- **`arena` 的嫁接步骤本身不是空话**——`1c` 确实把 Candidate B 的无副作用 descriptor 编码与防御式 waiter 清理揉进了 Candidate A。
- **但在单厂商运行时，它的探索机制选错了发力点**：花 **6.01× 基线 token** 跑同 Prompt 同模型，换来的是“宏观同构 + 3 条微粒边缘补丁”；而 Matt `DESIGN-IT-TWICE` 花更少的 token（`4.28×`、0 临时目录污染、严格全新上下文）用**正交设计约束**换来了真正的架构级形状探索与全场最深的公共接口。
- 若要把 `arena` 改写成单厂商版 `ps-arena`，必须删掉模型面板与跨家族裁判、把“同 Prompt”替换成“正交约束提示词”——改完就与 Matt `DESIGN-IT-TWICE.md` 在核心机理与触发边界上高度撞车，无法像 `ps-interrogate` / `ps-why` / `ps-correct` 那样填补一个独立正交缺口。

## Verdict：**`Skip`**（吸收 4 条可迁移盲评与综合纪律）

不将 `arena` 收录进 `plugin/`（不建 `plugin/skills/ps-arena/`）。日常多方案探索与防路径依赖保持 Matt 主框架分工：
- **中等跨边界改动** → 单线程先画 2 套异构骨架（吸收自 Stage 3 `architect`）；
- **高代价接口/模块形状探索** → Matt `codebase-design` + `DESIGN-IT-TWICE.md`（靠正交约束在单厂商下制造真多样性）；
- **状态机手感或 UI 视觉多变体** → Matt `prototype`；
- **关键实现上线前找盲区** → `ps-interrogate`（单线程实跑对抗探针，性价比远高于多候选盲写）。

同时将 `pstack arena` 最具普适性的 **4 条评估与综合纪律**沉淀进个人工程知识库，直接强化 `DESIGN-IT-TWICE` 与任何人工/代理多方案对比实践：

1. **评分标准（Rubric）对候选盲化**：先定 3–6 条具体可打分准绳，但只留在评审者手里，**绝不放进候选 Prompt**，避免候选迎合清单而非诚实暴露架构权衡。
2. **第一性原理手工嫁接（Hand-graft, Never Paste）**：从落选方案只取 1–2 处真正高价值洞察，按基底的单一心智模型手工重写融合；绝不把两套范式拼成风格分裂的缝合怪。
3. **收敛与剧烈分歧的非对称处理**：正交或独立候选若自然收敛到同一核心不变量，视为强信号直接采用；若结果剧烈分歧且无法归入同一心智模型，说明**问题框定欠约束（Frame 失败）**——退回补齐约束重来，绝不取折中平均。
4. **并行对比的盲测隔离卫生**：凡在 Codex 上派发独立对比/评审子代理，必须显式传 `fork_turns: "none"`（或等效的全新上下文隔离），避免后派发子代理继承主上下文造成盲测泄漏与 2×+ 无效 token 膨胀。
