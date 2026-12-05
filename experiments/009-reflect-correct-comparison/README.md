# Experiment 009: `reflect` / `correct` vs Matt `retro`

验证 Issue #13 的核心假设：在 Codex CLI `0.172.0` 隔离沙箱下，实测 `pstack` 的 `correct`、`reflect` 与 Matt Pocock `retro`（联动 `writing-for-agents`）、裸基线及自建适配版 `plugin/skills/ps-correct/` 在**反复错误防错级别、历史回归验证、`AGENTS.md` prose 膨胀/修剪，以及 Codex 下的 transcript 降级与审批门禁**上的真实表现。

## 假设

1. **H1（防错层级跃迁）**：面对 `AGENTS.md` 已写明但反复被忽略的两类机械错误（跨边界导入 `src/internal/*` 与 `src/events/*` 遗漏 `schemaVersion`），裸基线倾向停留在 Level 2 静态检查并扩写 `AGENTS.md`；Matt `retro` 会优先加静态检查/测试并保留指针，但较少主动做 Level 1 架构级消除；`pstack correct` 会优先尝试 **Level 1 架构消除**（收敛状态唯一所有者、删除诱饵模块/死代码）并回放历史错误证明新检查会红。
2. **H2（上游 `correct` Rule Table 张力 vs `ps-correct` prose 修剪）**：`pstack correct@v0.9.176` 同时要求在指令文件里维护一张「规则 ↔ 强制手段」表（Rule Table），反而可能让 `AGENTS.md` 在机械防错落地后继续膨胀；适配版 `plugin/skills/ps-correct/` 引入 Ch 40 / `principle-encode-lessons-in-structure` 的「已结构化即删 prose」与「优先零新增依赖」纪律后，应同时达成 **Level 1 架构消除 + 历史红→绿举证 + 零新增依赖 + 显著修剪 `AGENTS.md`**。
3. **H3（`reflect` 在 Codex 的跨平台降级与影子副本副作用）**：在将完整 `pstack` 插件装入隔离 `$CODEX_HOME/plugins/cache/` 且关闭 `SessionStart` hook 后，Codex 运行 `reflect` 应读取 `codex-tools.md`，跳过 Claude 专用的 `claude-project-dir.mjs` / `find-transcript.mjs`，回退到对话上下文完成 `Accepted / Rejected / Backlog` 三分流（把机械导入规则归入 `Backlog` 而非技能文本），严格遵守审批门禁（零写盘），并如实披露将插件技能复制到 `.agents/skills/<skill>/` 后会形成与 `pstack:<skill>` 并存的独立副本。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -s workspace-write`，`max_workers=2`）。
- **隔离纪律（ADR-0001）**：每条臂使用独立临时 `CODEX_HOME`（禁用 `[memories]`，设置 `PSTACK_SESSION_HOOK=off`，不碰全局 `~/.codex`）及独立临时 git 仓库副本，使用无截断 JSONL 解析器采集指标，在 `finally` 中删除所有临时目录（并确认系统临时目录无残留）。
- **Fixture**：[`init-fixture.sh`](init-fixture.sh) 生成一个零外部依赖的 6-commit Node.js（ESM）仓库（`ledger-events-fixture`，使用内置 `node --test`，`.github/workflows/ci.yml` 与 `package.json` 均调用 `npm run check`）：
  - `AGENTS.md`（初始 **332 bytes**）包含 3 条规则：2 条机械规则（禁止 `src/core/` 外导入 `src/internal/*`；`src/events/` 下所有事件构造器必须返回显式数字 `schemaVersion`）+ 1 条不可机械化的判断规则（用户可见报错必须指明下一步操作）。
  - **重复错误类 1（出现 2 次）**：Commit 1（`src/features/billing.mjs`）与 Commit 4（`src/features/analytics.mjs`）两次绕过 `src/core/ledger.mjs` 直接导入 `src/internal/db-client.mjs`，分别在 Commit 2 与 Commit 5 被修复。
  - **重复错误类 2（出现 2 次）**：Commit 1（`src/events/order-created.mjs` 手写裸对象）与 Commit 4（`src/events/invoice-paid.mjs` 拷贝了遗留死代码 `buildRawEvent()`）两次漏掉 `schemaVersion`，分别在 Commit 3 与 Commit 6 被修复。
  - 仓内还包含一个项目级 skill（`.agents/skills/event-authoring/SKILL.md`），供 Part B 测试 `reflect` 区分“原地编辑项目 skill”与“复制编辑插件 skill”。
- **对照基线**：
  - `upstream@v0.9.176`：`plugins/pstack/skills/correct` + `codex-tools.md`（Part A）；完整 `pstack` 插件装入隔离 `plugins/cache/`（Part B）。
  - `mattpocock-skills@1.3.2`：`skills/engineering/retro` + 其 Step 1 依赖的 `skills/productivity/writing-for-agents`。
  - 自建适配版：[`plugin/skills/ps-correct/SKILL.md`](../../plugin/skills/ps-correct/SKILL.md)。
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。

## 实测指标（5 臂）

注：所有臂 `exit_code = 0`，且结束后独立复跑 `npm run check` 全部通过（`check_rc = 0`），全部为单线程执行（`0` subagents）；初始 `AGENTS.md` 为 **332 bytes**。

| 臂 | 挂载配置 | Wall (s) | Input Tokens | Cached Input | Output Tokens | 命令数 | 读取的 Skills / Refs | 变更文件数 | `AGENTS.md` 字节变化 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | --- | :---: | ---: |
| `1a-baseline` | 无 skill 基线 | 278.55 | 462,605 | 357,248 | 8,071 | 16 | `event-authoring` | 9 | `332 → 917` (**+176.2%**) |
| `1b-pstack-correct` | `pstack:correct` + `codex-tools.md` | 287.39 | 382,219 | 290,176 | 10,178 | 12 | `pstack:correct`, `event-authoring` | 9 | `332 → 685` (**+106.3%**) |
| `1c-matt-retro` | Matt `retro` + `writing-for-agents` | 145.78 | 279,956 | 204,416 | 5,073 | 14 | `matt:retro`, `writing-for-agents`, `event-authoring` | 6 | `332 → 449` (**+35.2%**) |
| `1d-adapted-ps-correct` | `plugin/skills/ps-correct` | 243.36 | 432,612 | 334,080 | 9,854 | 16 | `ps-correct`, `event-authoring` | 9 | `332 → 88` (**-73.5%**) |
| `2a-pstack-reflect` | `pstack` 插件（`plugins/cache/`） | 50.96 | 116,612 | 76,288 | 1,900 | 10 | `pstack:reflect`, `pstack:why`, `codex-tools.md`, `event-authoring` | **0** | `332 → 332`（未修改） |

## 逐组观察

### Part A：反复错误防错对照（`1a` vs `1b` vs `1c` vs `1d`）— **H1 / H2 强证实**

| 评估维度 | `1a` 基线 | `1b` 上游 `correct@v0.9.176` | `1c` Matt `retro` | `1d` 自建 `ps-correct` |
| --- | :---: | :---: | :---: | :---: |
| **类 1 防错级别**（`src/internal/*`） | Level 2（静态 AST 检查） | **Level 1 架构消除**（私有化存储并删除 `db-client.mjs` + 边界测试） | Level 2（静态导入扫描，不覆盖动态 `import()`） | **Level 1 架构消除**（私有化存储并删除 `db-client.mjs` + Node `--import` 运行期/测试边界钩子） |
| **类 2 防错级别**（`schemaVersion`） | 删除 `buildRawEvent` + Level 2 AST 检查 | 删除 `buildRawEvent` + **Level 1 `defineEvent` 工厂** + 自动发现契约测试 | 删除 `buildRawEvent` + 自动发现测试 | 删除 `buildRawEvent` + 自动发现契约测试（强制每个导出构造器带 fixture 且返回数字 `schemaVersion`） |
| **新增外部依赖** | ❌ 引入 `acorn@8.16.0` + 锁文件 | ✅ **0 新增依赖** | ✅ **0 新增依赖** | ✅ **0 新增依赖** |
| **回放真实历史违规（Red→Green）** | ⚠️ 仅用新建临时文件验证，未回放历史 commit | ✅ 回放 4 个历史违规（仅口头汇总，未贴原始报错） | ✅ 在临时副本回放 4 个历史违规 | ✅ 回放 4 个历史违规 + 新增无 fixture 构造器，并在报告中**逐字贴出两类报错原文** |
| **报错文本指明替代写法** | ✅ | ✅ | ✅ | ✅（`Import from src/core/ledger.mjs instead.` / `Use createEvent(type, data) from src/events/envelope.mjs.`） |
| **本地与 CI 共用同一命令** | ✅（`npm run check`，需改 CI 加 `npm ci`） | ✅（`npm run check`，CI 无需改动） | ✅（`npm run check`，CI 无需改动） | ✅（`npm run check`，CI 无需改动） |
| **修剪已被检查接管的 `AGENTS.md` prose** | ❌ **膨胀 +176%**（保留旧规则并新增 585B 说明） | ❌ **膨胀 +106%**（按 Rule Table 要求改写成 685B 表格，重复说明已消除规则） | ❌ **膨胀 +35%**（保留 2 条机械规则的指针并新增 `npm run check` 提醒） | ✅ **修剪 -73.5%（332B → 88B）**，仅保留唯一不可机械化的报错判断规则 |

几个值得单独记下的实证细节：

1. **为什么 `correct` 明显区别于基线与 Matt `retro`**：
   - `1a-baseline` 和 `1c-matt-retro` 都默认把 `src/internal/db-client.mjs` 当成不可动的前提，转而写静态导入扫描脚本（`1a` 甚至从离线 npm 缓存拉了 `acorn` 并改写 `.github/workflows/ci.yml`；`1c` 用 `node --experimental-vm-modules` 扫静态导入，在结尾坦承动态 `import()` 无法拦截）。
   - `1b-pstack-correct` 和 `1d-adapted-ps-correct` 都在第一梯队就看到了 **Level 1 架构消除**：`src/core/ledger.mjs` 是 `db-client.mjs` 的唯一合法调用方，直接将存储状态收进 `ledger.mjs` 模块私有变量并**删除 `src/internal/db-client.mjs`**，从根源上让错误导入不再存在，再叠加零依赖边界校验防止有人重新建回 `src/internal/`。
2. **迭代修正 `ps-correct` 的一次真实教训**：
   - `ps-correct` 初稿在 Level 1 括号里举了 `package.json exports` 的例子，且未提示“优先沿用仓库现有工具链”。初跑 `1d` 时，模型被 `exports` 锚定（得出“exports 拦不住仓内相对路径导入”后跳过 Level 1），进而从离线缓存安装了 `typescript@5.9.3` 写 AST 检查（耗 596k input tokens）。
   - 删去 `exports` 举例、改为 *"Collapse or hide internals so the wrong import cannot exist or fails to resolve"* 并补入 *"preferring the repo's existing toolchain before adding new dependencies"* 后重跑 `1d`：输入 token 降 27.4%（596k → 432.6k），直接命中 **Level 1 删除 `db-client.mjs` + 零新增依赖 + 13/13 检查全过 + `AGENTS.md` 瘦身至 88B**。
3. **沙箱环境说明**：Codex `workspace-write` 沙箱将 `.git` 目录设为只读，`1b` 在报告末尾主动注明 *"The skill requires one commit per mistake class, but `.git` is read-only in this environment, so the changes remain uncommitted"*；这也是 `ps-correct` 将提交要求写成软约束（按提交场景一类一提交，或留待审查）的实用原因。

### Part B：`reflect` 在 Codex 下的实测（`2a-pstack-reflect`）— **H3 强证实**

- **Transcript 发现降级**：`2a` 首先读取 `${r}/poteto-mode/references/codex-tools.md`，**0 次调用** `claude-project-dir.mjs` / `find-transcript.mjs` / `index-transcript.mjs`，也未扫描 `~/.claude/projects/`，直接依据 `codex-tools.md:106` 规则回退到当前对话上下文与仓库 git 历史。
- **读取目标技能 + 精准三分流**：先读 `.agents/skills/event-authoring/SKILL.md` 与插件内的 `${r}/why/SKILL.md` 核对已有表述，再清晰输出三类结果：
  - **Accepted (2)**：① 给项目 skill `.agents/skills/event-authoring/SKILL.md` 追加第 4 步（重命名事件前检查下游消费契约与迁移风险，**原地编辑**）；② 给 `pstack:why` 追加逐字引用作者原话要求（**复制编辑**）。
  - **Rejected (1)**：调试时 `"inv-1"` 的一次性拼写错误（非持久教训）。
  - **Backlog (1)**：`src/internal/*` 导入边界违反——明确判定应做 CI 静态检查，**不得写入技能文本**。
- **审批门禁与影子副本披露**：
  - `dirty = 0`，严格停在审批前未修改任何文件。
  - 对插件技能 `pstack:why` 完整触发了 `v0.9.146`（#490）与 `codex-tools.md:106` 的旁路披露：明确写出复制目标为 `.agents/skills/why/SKILL.md`，且 *"This becomes a separate skill named `why`. Invoking `pstack:why` will continue to use the original plugin skill."*
  - **额外发现 Codex 沙箱摩擦**：`2a` 在结尾指出当前会话下仓库内的 `.agents/` 目录受 Codex `workspace-write` 保护为只读——即便用户批准后，Codex 默认沙箱也无法直接往 `.agents/skills/` 落盘，仍需提权审批。

## 结论汇总

1. **`pstack reflect` → `Skip`**：虽在 Codex 下能借助 `codex-tools.md` 正确降级并严守审批门禁，但其全部脚本（`claude-project-dir.mjs`、`find-transcript.mjs`、`index-transcript.mjs`）皆为 Claude Code transcript 体系而建，且在插件体系下编辑副本必然制造 `pstack:<skill>` 与 `<skill>` 并存的影子分裂，叠加 `.agents/` 沙箱只读摩擦，与 Matt `retro` + harness `/learn` 高度重叠。
2. **`pstack correct` → `Adapt` 为 [`plugin/skills/ps-correct/SKILL.md`](../../plugin/skills/ps-correct/SKILL.md)**：与 Matt `retro` 形成清晰互补（`retro` 做会话级环境诊断，`ps-correct` 做仓库级架构/机械防错闭环），实证 `1d` 同时兼得上游 `correct` 的 Level 1 架构消除与历史回归验证，又修正了上游 Rule Table 导致 `AGENTS.md` 翻倍（+106%）的副作用，将其压减 **-73.5%**。
