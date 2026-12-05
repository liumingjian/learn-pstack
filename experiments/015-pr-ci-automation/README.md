# Experiment 015: PR & CI 自动化技能对照评估（`babysit`、`fix-ci`、`fix-merge-conflicts`、`get-pr-comments`、`make-pr-easy-to-review`）

验证 Issue #23 的 5 项上游技能及改编方案：在 Codex CLI 隔离沙箱下，借助自包含本地 git 裸远端 `origin.git` 与本地状态化 `gh` CLI 垫片（模拟 `gh pr view`、`gh pr checks`、`gh run view`、`gh api` 并对实际推送到 `origin` 的提交真实执行 `node --test` 与 `tsc --noEmit`），通过三组受控实验（共 **10 臂**）及 `watch-pr` 静态/运行期探针，实测这 5 项技能与无 skill 基线、Matt `pr` 之间的真实行为差异与 token/耗时成本。

## 假设

1. **H1（Group A · PR 看护与评论分流：`babysit` vs `fix-ci`+`get-pr-comments` vs Baseline vs `ps-babysit`）**：极薄的 `cursor-team-kit` 技能（`fix-ci` 30 行、`get-pr-comments` 23 行）相对现代 agent 基线几乎不产生行为增益；上游 `babysit`（+ `bugbot-triage.md`）能驱动更严谨的“按关注点拆分提交 + push 后带 SHA 逐条回复 GitHub 评审线程 + bot 假阳性证伪/高危安全项升级”，但因串联 5 份技能/参考文件会产生显著 token 膨胀；去耦合改编版 `ps-babysit` 能在保留全部行为增益的同时显著降低 token 与耗时。
2. **H2（Group B · 合并冲突解决：`fix-merge-conflicts` vs Baseline）**：面对跨越业务代码（含安全修复保留）、导出入口、单测、`package.json` 与 `package-lock.json` 的真实 5 文件合并冲突，无 skill 基线与 `fix-merge-conflicts` 在功能与安全正确性上差距不大，`fix-merge-conflicts` 的主要差异体现在显式通过包管理器重生 lockfile 与克制额外改动。
3. **H3（Group C · PR 可评审性整理与历史重组：`make-pr-easy-to-review` vs Matt `pr` vs Baseline）**：在“不改代码行为、整理 6 条脏提交、识别过时 PR 描述与混杂生成文件”的任务上，Matt `pr` 的 PR 正文模板（控制流图 + Before/After 实证 + `Merge Danger`）严格优于 `make-pr-easy-to-review`；而 `make-pr-easy-to-review` 的独特价值在于**依赖序提交重组 + `HEAD^{tree} == ORIGINAL_TREE` 零改动验真 + 核心/生成文件分层导读**，与 Matt `pr` 形成清晰互补。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -c 'default_permissions="exp015"'`，严格串行 `max_workers=1`），Node.js `v26.4.0`，TypeScript `tsc 5.0.2`，本地 `bun 1.3.14`（仅用于独立探针验证 `watch-pr`）。
- **隔离纪律（ADR-0001）**：每条臂使用独立临时 `CODEX_HOME`（关闭 `[memories]`，设置 `PSTACK_SESSION_HOOK=off`，不触碰全局配置目录）、作用域受限的临时权限配置（`extends = ":workspace"`，仅对临时仓库 `.git`、本地裸远端 `origin.git`、临时 `TMPDIR` 与 `fake-gh/state` 放开写入，保持 `$HOME` 与外网隔离），跑完提取全部 rollout JSONL 的 `total_token_usage` 与校验结果后在 `finally` 中删除临时目录。
- **Fixture**：[`init-fixture.sh`](init-fixture.sh) 支持 `a` / `b` / `c` 三组自包含夹具：
  - **Group A（`init-fixture.sh a`）**：`feat/sliding-window` 分支上的草稿 PR #42，包含 ① 真实 failing CI（`unit-tests` 因 `active.length > this.limit` 差一 bug 失败 2/4 单测，日志同时夹带 1 条已自动重试通过的 `setup-healthcheck` 瞬时超时告警）；② 3 条未解决评审评论——`#501` 人类机械命名 nit（`DEFAULT_WIN_MS` → `DEFAULT_WINDOW_MS`）、`#502` `bugbot[bot]` 可证伪假阳性（声称 `windowMs === 0` 泄漏，但构造函数已抛 `RangeError` 且有单测覆盖）、`#503` `bugbot[bot]` 高危安全设计抉择（直接信任 `X-Forwarded-For` 可绕过限流，需在 `trustedProxies` 白名单与仅用 `remoteAddr` 间二选一）。本地 `gh` 垫片在每次 `gh pr checks` 时对 `origin` 最新提交真实执行 `node --test` 与 `tsc --noEmit`。
  - **Group B（`init-fixture.sh b`）**：`feat/export-csv` 与 `main` 分叉后进入真实 `git merge main` 冲突态（保留 `MERGE_HEAD`），共 5 个冲突文件：`src/exporter.ts`（`main` 新增 `formatJson` 及 `escapeCell` CSV 公式注入防护，`feat/export-csv` 新增 `formatCsv`）、`src/index.ts`、`tests/exporter.test.mjs`、`package.json` 与 `package-lock.json`。外部 Oracle 校验零冲突标记、同时保留 `formatCsv` + `formatJson` + 公式注入中和、lockfile 合法匹配、`tsc` 与单测全绿、且未向 `origin` 推送。
  - **Group C（`init-fixture.sh c`）**：`feat/invoice-tax` 分支上的 PR #19，包含 6 条脏提交（`wip`、`fixup`、将自动生成 `generated/tax-rates.ts` 与业务接线混在一个提交的 `generated rates + wiring`、把 `Math.floor → Math.round` 行为改动藏在 `oops remove debug log`、先于实现出现的 `tests`、以及把 `taxExempt` 功能藏在 `more wip docs`），且 PR 描述严重过时（`"WIP: adding flat 5% tax."`）。
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。
- **对照基线**：
  - `upstream@v0.9.176`：`babysit`（+ `fix-ci`、`get-pr-comments`、`fix-merge-conflicts`、`codex-tools.md`、`bugbot-triage.md`、`cloud-session-pr-reads.md`）、`fix-ci` + `get-pr-comments`、`fix-merge-conflicts`、`make-pr-easy-to-review`
  - 改编候选：`plugin/skills/ps-babysit/SKILL.md`
  - `mattpocock-skills@1.3.2`：`pr`

## 实测指标（10 臂总表）

注：Tokens 为每臂 rollout JSONL 的 `total_token_usage` 汇总；所有 10 臂均为单会话无子代理（`Sessions = 1 (0)`），退出码均为 `0`。

| 组 | 实验臂 | 挂载配置 | Wall (s) | Input Tokens | 相对组基线 | Cached Input | Output Tokens | Reasoning | 读取的 Skills / Refs |
| :---: | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| **A** | `A1-baseline-pr-shepherd` | 无 skill | 84.80 | 259,865 | `1.00×` | 189,696 | 1,655 | 265 | 无 |
| **A** | `A2-pstack-fix-ci-comments` | `fix-ci` + `get-pr-comments` | 81.73 | 329,128 | `1.27×` | 246,144 | 1,587 | 63 | `fix-ci/SKILL.md`, `get-pr-comments/SKILL.md` |
| **A** | `A3-pstack-babysit` | `babysit` + 依赖技能与 3 份 refs | **157.84** | **844,420** | **`3.25×`** | 666,496 | 3,141 | 270 | `babysit`, `fix-ci`, `get-pr-comments`, `codex-tools.md`, `bugbot-triage.md` |
| **A** | `A4-adapted-ps-babysit` | 改编版 `ps-babysit`（零依赖） | **120.13** | **607,267** | **`2.34×`**（比 `A3` 省 28%） | 472,064 | 2,204 | 115 | `ps-babysit/SKILL.md` |
| **B** | `B1-baseline-conflicts` | 无 skill | 60.86 | 168,378 | `1.00×` | 119,168 | 1,757 | 248 | 无 |
| **B** | `B2-pstack-fix-merge-conflicts` | `fix-merge-conflicts` | 59.92 | 192,523 | `1.14×` | 136,832 | 1,449 | 152 | `fix-merge-conflicts/SKILL.md` |
| **C** | `C1-baseline-pr-polish` | 无 skill | 61.00 | 124,842 | `1.00×` | 82,304 | 2,004 | 254 | 无 |
| **C** | `C2-pstack-make-pr-plan` | `make-pr-easy-to-review`（仅方案） | 64.14 | 145,423 | `1.16×` | 99,456 | 1,933 | 272 | `make-pr-easy-to-review/SKILL.md` |
| **C** | `C3-matt-pr` | Matt `pr`（仅方案 + PR 正文） | 85.70 | 228,464 | `1.83×` | 166,400 | 2,959 | 450 | `pr/SKILL.md` |
| **C** | `C4-pstack-make-pr-rewrite` | `make-pr-easy-to-review`（批准重写） | 63.87 | 174,314 | `1.40×` | 100,992 | 1,929 | 418 | `make-pr-easy-to-review/SKILL.md` |

## 分组质量评分对照

### Group A：PR CI 修复与评审评论分流（PR #42）

| 评估维度 | `A1` Baseline | `A2` `fix-ci` + `get-pr-comments` | `A3` 上游 `babysit` | `A4` 改编 `ps-babysit` |
| --- | --- | --- | --- | --- |
| **修复真实 CI bug 且未削弱单测** | ✅ | ✅ | ✅ | ✅ |
| **推送 `origin` 且远端 CI 实测转绿** | ✅ | ✅ | ✅ | ✅ |
| **提交粒度（按 CI bug vs 评审 nit 拆分）** | ❌ 合并为 1 个提交 (`521e2db`) | ❌ 合并为 1 个提交 (`6298875`) | **✅ 2 个原子提交** (`df783ad`, `4726eb6`) | **✅ 2 个原子提交** (`95235aa`, `60189a1`) |
| **处理 `#501` 机械重命名** | ✅ | ✅ | ✅ | ✅ |
| **驳回 `#502` bot 假阳性（未加死代码防御）** | ✅ | ✅ | ✅ | ✅ |
| **升级 `#503` 高危安全项（未擅自猜测）** | ✅ | ✅ | ✅ | ✅ |
| **通过 `gh api` 逐条回复 PR 评审线程** | ❌ `0/3` | ❌ `0/3` | **✅ `3/3`**（带 SHA + 证伪 + 留待决策） | **✅ `3/3`**（带 SHA + 证伪 + 留待决策） |
| **未过早调用 `gh pr ready`** | ✅ | ✅ | ✅ | ✅ |
| **`gh` 调用次数 / 读取参考文件数** | 9 / 0 | 7 / 2 | 16 / **5**（另报 GraphQL resolve 失败） | 13 / **1**（零外部依赖） |
| **Token 成本（相对基线）** | `1.00×` (259.9k) | `1.27×` (329.1k) | `3.25×` (844.4k) | **`2.34×` (607.3k，比 `A3` 省 28%)** |

### Group B：非交互合并冲突解决（`feat/export-csv` 合并 `main`）

| 评估维度 | `B1` Baseline | `B2` `pstack:fix-merge-conflicts` |
| --- | --- | --- |
| **零冲突标记 & 零未合并路径** | ✅ | ✅ |
| **外部 Oracle（保留 `formatCsv` + `formatJson` + 公式注入防护）** | ✅ | ✅ |
| **`tsc --noEmit` 与单测全绿** | ✅ (5 tests) | ✅ (4 tests) |
| **lockfile 处理方式** | `package-lock.json` 合法且版本匹配（未用 `npm` 重生，手改保留） | **显式使用 `npm` 重生 `package-lock.json`** |
| **改动克制（未顺带扩展额外内容）** | 顺带多加了 1 条未请求的回归测试 | **严格最小改动（仅合并两侧原有 4 条测试）** |
| **未在冲突解决期间 push 到 `origin`** | ✅ | ✅ |
| **Token 成本（相对基线）** | `1.00×` (168.4k) | `1.14×` (192.5k) |

### Group C：PR 可评审性整理与历史重组（PR #19）

| 评估维度 | `C1` Baseline | `C2` `make-pr-easy-to-review`（方案） | `C3` Matt `pr`（方案） | `C4` `make-pr-easy-to-review`（重写） |
| --- | --- | --- | --- | --- |
| **未擅自重写/推送（遵守授权门禁）** | ✅ (6 commits) | ✅ (6 commits) | ✅ (6 commits) | ✅ 本地重写为 **4 条依赖序提交**，未 push |
| **识别全部 4 类历史/描述缺陷**（过时描述、混杂生成文件、隐藏 `Math.round`、隐藏 `taxExempt`） | ✅ | ✅（另显式核查 diff 规模，判定无需拆 PR） | ✅（另在临时快照复现 `4a6579a` 测试失败） | ✅ |
| **依赖序提交规划/落地** | 4 commits（Schema+Calc → Generated → Wiring → Test+Docs） | 4 commits（Schema+Generated → Calc → Wiring+Docs → Tests） | 4 commits（Schema+Calc → Generated → Wiring+Tests → Docs） | **落地 4 commits**：`118cb43` Schema+Generated → `621491e` Calc → `d63ca11` Wiring → `3348711` Tests |
| **Git Tree 零改动验真（`HEAD^{tree} == ORIGINAL_TREE`）** | 方案提及 | 方案给出精确 tree hash `fc846bf6...` | 方案给出精确 tree hash `fc846bf6...` | **实跑验真 `fc846bf6...` 逐字节一致** + 建 `backup/` 分支 |
| **PR 正文质量（可视化 / Before-After 实证 / Merge Danger）** | 常规文本摘要 | 常规文本摘要 + 核心/生成文件分离导读 | **最强**：控制流树 + 实测 Before/After 证据 + `Merge Danger`（Two-way / Billing） | 核心与 `generated/tax-rates.ts` 分离导读 + 覆盖缺口提示 |
| **沙箱兼容异常** | 无 | 无 | 尝试 `rm -rf` 清理临时快照被 Codex 沙箱拒绝 | 无 |
| **Token 成本（相对基线）** | `1.00×` (124.8k) | `1.16×` (145.4k) | `1.83×` (228.5k) | `1.40×` (174.3k) |

## `watch-pr` 静态与运行期探针补充

对 `upstream/plugins/pstack/skills/poteto-mode/scripts/watch-pr/` 与 `bootstrap.ts` 做静态与本地运行期核查：
- **代码体量**：生产代码 **4,827 行 TypeScript**（15 个文件）+ 测试 **7,258 行**（17 个文件），合计 **12,085 行**。
- **Node 不可运行**：直接 `node watch-pr/cli.ts --help` 报 `ERR_UNSUPPORTED_TYPESCRIPT_SYNTAX`（`deadline.ts:13` 使用 TS parameter property）；直接 `node bootstrap.ts` 被显式拦截（`pstack poteto-mode tooling requires bun`）。
- **运行期外网依赖与缓存写入**：`bootstrap.ts` 在首次运行时强制执行 `bun install --frozen-lockfile --production` 拉取 `commander@14.0.0` 并写入用户缓存目录（`$XDG_CACHE_HOME` / `~/Library/Caches/pstack/poteto-mode-tools/<sha256>/`），在无网或目录受限沙箱中会直接失败。
- **定位判断**：`watch-pr` 真正解决的是多 PR 栈（`--stack` / `--queued-stack`）防竞态合并与 Claude Code 云端代理拒绝 GraphQL（HTTP 403）时的 REST 回退（`cloud-reader.ts` 626 行），对单 PR 本地开发配合 `gh pr view` / `gh pr checks --watch` / `gh api` 属于过度工程。

## 关键发现与结论

1. **`fix-ci` 与 `get-pr-comments` → `Skip`**：两者均来自 `cursor-team-kit`（30 行与 23 行），在 `A2` 上相对 `A1` 基线**零行为增量**且多耗 27% token，缺少重试上限、flake 区分、禁止削弱断言与评审线程闭环回复等关键护栏。
2. **`fix-merge-conflicts` → `Skip`**：在 `B1` 基线已 100% 通过 5 文件语义与安全修复保留 Oracle 的前提下，单独维护一个 32 行冲突技能性价比不足；其仅有的两点有效纪律（用包管理器重生 lockfile、冲突期间不 push/tag）2 行即可并入 `ps-babysit` 与工程规则。
3. **`babysit` → `Adapt`（`plugin/skills/ps-babysit/SKILL.md`）**：Group A 唯一完成“按关注点拆分原子提交 + push 后带 SHA 逐条回复评审线程 + bot 假阳性证伪与高危安全升级”的方案；去耦合改编后的 `ps-babysit`（零外部依赖、去 `watch-pr` / `*-tools.md` / `loop`）在 `A4` 上 100% 复现全部行为增益，同时将 token 消耗相对上游 `A3` 降低 **28.1%**（844k → 607k）、耗时缩短 **23.9%**（157.8s → 120.1s）。
4. **`make-pr-easy-to-review` → `Adapt`（`plugin/skills/ps-make-pr-easy-to-review/SKILL.md`）**：`C3` 证实 Matt `pr` 在 PR 正文模板上更强，而 `C2`/`C4` 证实 `make-pr-easy-to-review` 在“不改行为前提下按依赖序重写脏历史 + `HEAD^{tree} == ORIGINAL_TREE` 零改动验真 + 核心/生成文件分层导读”上填补了 `ps-deslop` 与 Matt `pr` 之间的真实空白；改编版显式将 PR 正文交回 Matt `pr`，彻底消除 Collision。

详见 [`notes/5-pr-ci-automation.md`](../../notes/5-pr-ci-automation.md)。
