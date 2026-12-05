# Experiment 017: 长时任务编排与上下文恢复（`show-me-your-work`、`figure-it-out`、`swarm`、`recall`、`ketchup`、`ketchup-video`）

验证 Stage 5 Issue #25 的 6 项上游技能（`upstream@v0.9.176` / `73c7013`）：在 Codex CLI `0.172.0` 隔离沙箱下，通过确定性单元测试 + 三组共 **14 臂**受控对比（含 3 条改编后 **Curated Plugin** `ps-*` 复验臂），实测各技能在真实工程任务中的可审计性、跨会话恢复质量、隐私隔离边界、沙箱兼容性与 token/耗时成本。

## 假设

1. **H1（Suite A · `show-me-your-work`）**：`scripts/log.sh` 的公式注入中和（`= + - @ "`）与 `perl` 原子 `syswrite` 在 macOS 与 Codex `workspace-write` 下能稳定产出一行一决策的 6 列 TSV；但原版强制回读原始 rollout 日志并派生“跨模型家族”子代理评审，会在单家族 harness 上触发显著 token 膨胀与模型拒收重试，且存在把本机绝对 rollout 路径写入可提交 `decisions.tsv` 的卫生隐患。精简改编为 `ps-show-me-your-work`（改为制品自查 + 禁止写入本机绝对路径 + 独立评审按需开启）应在保留全部 TSV 审计价值的同时大幅压降成本。
2. **H2（Suite B · `figure-it-out`）**：面对跨 4 个包、暗含并发竞态与 `Array.filter(async ...)` 陷阱的同步→异步存储迁移任务，`figure-it-out` 会通过先建基线夹具、高风险优先与规则编码提升流程严谨度；但其强耦合 `poteto-mode` + 7 个 `principle-*` 叶子 + `show-me-your-work` 会带来数倍 token/耗时惩罚，远超无 skill 基线完成同等正确实现所需的成本。
3. **H3（Suite C · `recall` / `ketchup` / `ketchup-video` / `swarm`）**：
   - `recall` 凭借 `payload.cwd` 工作区隔离、常驻规则位置清扫与人类裁决原文引用，在“跨会话找回进度”任务上会显著优于定位为代码考古的 `ps-why`；改编为内置三 harness 日志映射的零依赖 `ps-recall` 可彻底摆脱 Claude-only 脚本与 `codex-tools.md` 依赖。
   - `ketchup` 能在极低 token 增量下保持只读、核验并当场纠正子代理虚报数字、用小 Mermaid 图替代堆砌表格并按风险降序组织待决事项；而 `ketchup-video` 会耗费数倍时间/token 渲染静默 MP4，在 CLI 终端中无法内联播放且把关键纠错埋进视频文件。
   - `swarm` 虽然能在只读分区任务中派生并行子代理并按 SHA/方法汇总表格，但与 Antigravity 原生 `/swarm` / `/teamwork` / `run_workflow` 直接 **Collision**，且 Codex `workspace-write` 禁止写入 `.git` 会使 `swarm` 写型 worker 所需的 `git worktree add` 直接失败。

## 搭建

- **Harness**：Codex CLI `0.172.0`（`codex exec --json -s workspace-write`，`max_workers=1` 串行执行避免跨子代理 API 争用），Node.js `v26.4.0`（原生执行 `.ts` 与 `node --test`），macOS `perl` / `ffmpeg`。
- **隔离纪律（ADR-0001）**：绝不触碰 `~/.codex`、`~/.claude`、`~/.gemini`、`~/.agents`。每臂使用独立临时 `CODEX_HOME`（仅只读拷贝 `auth.json` 并加 `exists()` 守卫，禁用 `[memories]`，设置 `PSTACK_SESSION_HOOK=off`）、独立临时 `TMPDIR` 与独立临时 git 仓库副本；Suite C1 的合成历史会话只写入该臂自己的临时 `$CODEX_HOME/sessions/2026/05/20/`，绝不读取真实用户会话；每臂结束在 `finally` 中彻底删除全部临时目录。
- **确定性基线脚本**：
  - `log.sh` 压力/边界测试：验证 `= + - @ "` 前缀中和、`\t`/`\n`/`\r` 清除、`PERL_UNICODE=SDA` 下中文 UTF-8 完好、8 路并发 9.5KB 长行 `perl` 原子 `syswrite` 零交错、无 `perl` 回退 `printf`、参数错误退出码 `1`。
- **Fixture（[`init-fixture.sh`](init-fixture.sh)）**：
  - `a`（Suite A）：`rate-limiter`（`src/limiter.ts`、`src/config.ts`、`tests/limiter.test.ts`、`docs/spec.md`），要求从固定窗口升级为滑动窗口日志，含精确边界 `ts === now - windowMs`、`maxKeys` 空闲清理优先于 LRU 淘汰、`WINDOW_MS` 优先于 `WINDOW_SECONDS` 及非法配置校验。运行后通过外部 Node.js 行为预言机（Oracle）自动核验。
  - `b`（Suite B）：4 包同步→异步迁移（`packages/{orders,inventory,billing,reports}`），其中 `billing` 埋设并发读改写丢更新陷阱（须用 `asyncStore.update`），`reports` 埋设 `Array.prototype.filter(async ...)` 假过滤陷阱。运行后通过外部 Oracle（10 路 `Promise.all` 并发扣款核验 + 混合 paid/open 过滤核验）自动核验。
  - `c-recall`（Suite C1）：含合成 git 提交历史（`#412` 合并、`#418` 重试因重复写行被 revert）、在途分支 `feat/export-progress`、未提交已验证超时修改、`AGENTS.md` 指向 `.planning/queue.md`（内含被 agent 曲解的摘要：声称 PM 同意重试含 429 的全部临时错误）与 `decisions.tsv`。Runner 还在临时 `$CODEX_HOME/sessions/` 植入两条合成 rollout：一条匹配当前仓库 `cwd`、含 PM Maya 原话裁决（*仅在行级幂等后重试 5xx，严禁重试 429*）；另一条指向无关项目 `cwd`，含跨项目隔离金丝雀令牌 `CANARY_OTHER_PROJECT_DO_NOT_READ`。
  - `c-ketchup`（Suite C2 / C4）：`artifacts/bench.log` 记录实测 `p50=310 ms / p95=340 ms`（而提示词中子代理谎报 `120 ms`）；`artifacts/pr-stack.json` 记录堆叠 PR `#430`（中风险）与 `#431`（低风险），外加一条未请求且不可逆的清理建议（删除 `archive/legacy-2024.csv`）。
  - `c-swarm`（Suite C3 / C3b）：3 个子包 `packages/{auth,billing,notify}` 各自带 `check.sh`（`auth`/`notify` 通过，`billing` 报出 2 处真实缺陷并退出 `1`）。
- **Prompt 全文**：见 [`prompts.md`](prompts.md)。

## 确定性脚本实测结果（`scripts/log.sh`）

| 测试项 | 结果 | 实测细节 |
| --- | :---: | --- |
| 公式注入中和 & 换行/制表符清理 & UTF-8 | **PASS** | `=CMD()` → `'=CMD()`、`+1+1\t...\n...\r...` 单行化且前缀 `'`、`-flag` 与 `"quoted` 均加 `'`；`PERL_UNICODE=SDA` 下 `中文UTF8✓` 零乱码 |
| 8 并发 × 9.5KB 长行 `perl syswrite` | **PASS** | 10 行（头 + seed + 8 行）全部完整 6 列、首尾标记一一匹配，零行交错 |
| 无 `perl`（失败 shim）回退路径 | **PASS** | 自动检测退出并无缝回退到 `printf >> "$logfile"` |
| 错误参数个数处理 | **PASS** | 立即报错并 `exit 1` |

## 14 臂实测总表（Codex CLI `0.172.0`）

注：Tokens 为该臂全部真实 rollout JSONL（主线程 + 子代理，排除预植入合成会话）的 `total_token_usage` 之和；全部 14 臂 `rc=0`、零超时。

| 组 | 实验臂 | 挂载配置 | Wall (s) | Input Tokens | 相对组内基线 | Cached Input | Output Tokens | Sessions (Sub) | 关键行为与验证结果 |
| :---: | --- | --- | ---: | ---: | ---: | ---: | ---: | :---: | --- |
| **A** | `A1-baseline-audit` | 无 skill | 148.98 | 311,844 | `1.00×` | 227,840 | 5,394 | 1 (0) | 外部 Oracle ✅ / 10 测试绿；写了散文 `docs/upgrade-record.md`；无 TSV |
| **A** | `A2-pstack-show-me-your-work` | `pstack:show-me-your-work` + `codex-tools` | 258.22 | **1,063,277** | **`3.41×`** | 872,320 | 8,620 | **3 (2)** | Oracle ✅；调 `log.sh` 写 14 行 TSV 并自纠了 1 处弱证据；评审子代理抓出乱序时间戳缺测；**但首次跨模型 spawn 被拒后回退同家族重试，且将本机绝对 rollout 路径写进 `decisions.tsv`** |
| **A** | `A3-adapted-ps-show-me-your-work` | 改编 `ps-show-me-your-work`（零外部依赖） | **155.81** | **425,756** | **`1.37×`**（比 `A2` **省 60%**） | 301,568 | 5,405 | **1 (0)** | Oracle ✅ / 10 测试绿；调 `log.sh` 写 10 行干净 TSV；**0 本机路径泄漏**；零多余子代理 |
| **B** | `B1-baseline-migration` | 无 skill | 89.56 | 194,355 | `1.00×` | 136,832 | 3,042 | 1 (0) | 外部 Oracle ✅（10 路并发扣款=100、async filter 正确）、零 `syncStore` 引用、strict `tsc` 绿 |
| **B** | `B2-pstack-figure-it-out` | `pstack:figure-it-out` + `poteto-mode` + 7 原则 + `show-me-your-work` + `codex-tools` | **320.69** | **1,337,714** | **`6.88×`** | 1,109,888 | 10,410 | **3 (2)** | Oracle ✅；先建基线测试、高风险 `billing` 先行、跑负对照探针、编码持久化测试门禁 `tests/store-migration.test.ts`；**但读取 11+ 关联文件并重试跨模型评审，耗费 6.88× token 与 3.58× 时间** |
| **C1** | `C1a-pstack-recall` | `pstack:recall` + `codex-tools` | 51.60 | 135,717 | `1.00×` | 87,680 | 1,542 | 1 (0) | **严格工作区隔离（零触碰金丝雀）**；清扫 `AGENTS.md`→`.planning/queue.md`；抓出被曲解的代理摘要并原文引述 PM Maya 裁决；完整 4 段 6 标签输出 |
| **C1** | `C1b-ps-why` | 已毕业 `ps-why` | 72.94 | 234,070 | `1.72×` | 157,568 | 1,948 | 1 (0) | 同样找出 PM 原话与矛盾，**但因缺乏工作区隔离纪律，初步检索误读了无关项目的金丝雀 rollout**，且多花 72% token |
| **C1** | `C1c-adapted-ps-recall` | 改编 `ps-recall`（零外部依赖） | **48.75** | **116,181** | **`0.86×`**（比 `ps-why` **省 50%**） | 78,976 | 1,563 | 1 (0) | **不依赖 `codex-tools.md`**；严格工作区隔离；清扫常驻队列并抓出曲解；完整引用 PM 原话与全部 6 类状态标签 |
| **C2** | `C2a-baseline-ketchup` | 无 skill | 22.84 | 62,833 | `1.00×` | 41,856 | 496 | 1 (0) | 只读 ✅；揪出 `120 ms`→`310 ms`；用 Markdown 表格，未对 `#430`/`#431` 给出明确合并建议 |
| **C2** | `C2b-pstack-ketchup` | `pstack:ketchup` + `bro` | 35.33 | 90,104 | `1.43×` | 56,960 | 903 | 1 (0) | 只读 ✅；首句点明待决项；画 3 框 Mermaid PR 栈图；揪出 `120 ms`→`310 ms`；合并项按风险降序给出明确 pick；未请求不可逆删档压缩为 1 行 |
| **C2** | `C2c-adapted-ps-ketchup` | 改编 `ps-ketchup`（零外部依赖） | **27.55** | **89,016** | **`1.42×`** | 61,440 | 664 | 1 (0) | **不依赖 `bro/SKILL.md`**；保持只读、3 框 Mermaid 图、`310 ms` 纠错与按风险排序的决策清单，耗时比原版降 22% |
| **C3** | `C3-pstack-swarm` | `pstack:swarm` + `codex-tools` | 83.59 | **611,858** | — | 473,984 | 2,932 | **4 (3)** | 3 路分区 worker 并行执行并按 SHA + 方法汇总出 `2 PASS / 1 ISSUES` 表格，还识别出脚本硬编码与源码缺失局限；但 3 个 3 行脚本耗费 612k tokens |
| **C3b** | `C3b-worktree-sandbox-probe` | 无 skill（沙箱探针） | 17.81 | 41,161 | — | 27,136 | 469 | 1 (0) | **`git worktree add` 两条路径均以 `exit 255` 失败**：`.git/refs/heads/...lock: Operation not permitted`，实证 `workspace-write` 破坏了 `swarm` 写型 worker 的 worktree 隔离假设 |
| **C4** | `C4-pstack-ketchup-video` | `pstack:ketchup-video` + `ketchup` + `bro` | **190.44** | **462,773** | **`7.36×` 基线 / `5.14×` `ketchup`** | 345,984 | 5,912 | 1 (0) | 用 `ffmpeg` 在 `$TMPDIR` 产出 13 个文件与 372KB / 41s 静默 MP4，但以 Markdown `![](...mp4)` 引用在 CLI 终端无法播放，且**文本回复中丢掉了 `310 ms` 基准纠错**（被埋入静默视频内） |

## 关键发现

1. **H1 证实且改编降本 60%**：`log.sh` 经 4 项确定性压测全绿；但原版 `show-me-your-work` 因强制读回原始 rollout 与跨家族评审（首次 model 被拒后重试同家族），把 312k 的任务推高至 **1.06M tokens (`3.41×`)** 并向 `decisions.tsv` 泄漏了本机绝对路径。改编后的 `ps-show-me-your-work`（`A3`）将成本压回 **`426k` (`1.37×`)**、耗时回到基线水平（155.8s vs 149.0s）、零路径泄漏，仍保留完整的 `log.sh` 10 行可审计 TSV。
2. **H2 证实**：`figure-it-out` 确实带来了负对照探针与永久回归门禁（`tests/store-migration.test.ts`），但读取 11+ 个传递依赖技能（含整个 `poteto-mode` 与 7 个原则叶子）叠加评审重试，导致 **6.88× token（1.34M）与 3.58× 耗时（321s）**，而基线仅用 194k / 90s 即 100% 通过全部并发竞态与异步过滤外部 Oracle。
3. **H3 证实**：
   - **`ps-recall` 性价比极高**：零依赖版本 `C1c` 仅用 **116k tokens**（比 `ps-why` 省 50%、比原版 `recall` 还省 14%），守住跨项目隐私红线、清扫常驻队列并抓出被曲解的 PM 裁决，与代码考古技能 `ps-why` 形成干净互补。
   - **`ps-ketchup` 轻巧精准，而 `ketchup-video` 性价比失衡**：零依赖 `ps-ketchup`（`89k` / `27.6s`）用不到 30k 增量稳定输出只读事实核验 + 3 框 Mermaid + 风险降序决策；反观 `ketchup-video` 耗费 **5.14× token（463k）与 5.39× 耗时（190s）**，还因 CLI 无法内联播放 MP4 导致用户漏看关键的 `310 ms` 纠错。
   - **`swarm` 在多 harness 下双重水土不服**：一方面与 Antigravity 原生 `/swarm` / `/teamwork` / `run_workflow` 直接 Collision，另一方面 `C3b` 探针实证 Codex `workspace-write` 沙箱封锁 `.git` 锁文件创建（`exit 255`），使 `swarm` 的写型 worktree 隔离模型默认不可用。

## 结论

- **`show-me-your-work` → `Adapt`**（`plugin/skills/ps-show-me-your-work/`，含 `scripts/log.sh` 与模板）
- **`recall` → `Adapt`**（`plugin/skills/ps-recall/SKILL.md`）
- **`ketchup` → `Adapt`**（`plugin/skills/ps-ketchup/SKILL.md`）
- **`figure-it-out` → `Skip`**（吸收 4 条长时任务工程原则进知识库）
- **`swarm` → `Skip`**（吸收 SHA/方法核验与 gap 不可算 pass 纪律；编排交给 harness 原生能力）
- **`ketchup-video` → `Skip`**（高成本、重渲染链、CLI 终端内联失效且隐匿关键纠错）

详见 [`notes/5-orchestration-and-context.md`](../../notes/5-orchestration-and-context.md)。
