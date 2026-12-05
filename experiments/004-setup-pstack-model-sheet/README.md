# 004 · `setup-pstack` Model Sheet 解析、优先级、多 Harness Hook 与 Codex Effort 辅助脚本

- **Upstream Snapshot**：`v0.9.176`
- **Issue**：#3
- **Harness**：不启动 agent，直接执行上游脚本：
  - `upstream/plugins/pstack/skills/setup-pstack/scripts/read-sheet.sh`
  - `upstream/plugins/pstack/skills/setup-pstack/scripts/check-sheet.sh`（调用 `sheet.awk` + `check-sheet.awk`）
  - `upstream/plugins/pstack/hooks/session-start.sh`（调用 `agy-context.awk` 等）
  - `upstream/plugins/pstack/skills/poteto-mode/scripts/codex-session-effort.mjs`

## 假设

1. `read-sheet.sh` 能统一解码 UTF-8 BOM + CRLF 与 UTF-16LE（Windows PowerShell 5.1 输出），并拦截双 CR / NUL 字节走私；`check-sheet.sh` 强制要求 12 个角色齐全、panel 至少跨 2 个 vendor（除非显式写 `panel vendors: any`），且只认 `models.json` 中的 5 个 effort 等级与无下划线模型 ID。
2. 项目级 `.claude/pstack-models.md` 整表覆盖用户级 sheet 的行为**仅在 Claude Code（与 Pi）生效**；Codex 会完全忽略项目级 `.claude/pstack-models.md`，且其 `SessionStart` hook 只注入 routing mandate、**不注入任何角色模型行**（这正是 Codex `setup-pstack` Step 7 必须把模型行粘贴进 `~/.codex/AGENTS.md` 的原因）。
3. Antigravity（`agy`）的 `SessionStart` hook 在系统保护边界外读取 sheet，只按白名单重建合法角色行（并剥离 effort 后缀），不会把 sheet 中的任意文本或非法模型名泄露进注入上下文。
4. Codex 上 `default effort: session` 依赖 `codex-session-effort.mjs` 读取当前活跃 turn 的 `turn_context.effort`，在 turn 已结束、缺少 `CODEX_THREAD_ID` 或出现多份 rollout 歧义时严格 fail-closed，绝不猜测。

## 搭建与复现

`run-experiment.sh` 全程在 `mktemp -d` 创建的临时目录内构造假仓库、假 `CLAUDE_CONFIG_DIR` / `CODEX_HOME` / `HOME` 及最小 JSONL rollout，不读取也不修改任何真实用户全局配置，退出时通过 `trap` 清理临时目录。

复现方法：

```bash
bash experiments/004-setup-pstack-model-sheet/run-experiment.sh | tee experiments/004-setup-pstack-model-sheet/results.txt
```

## 观察（见 [results.txt](results.txt)，31/31 PASS）

### Part A：`read-sheet.sh` 与 `check-sheet.sh`（12 项）

| 用例 | 条件 | 实测结果 |
| --- | --- | --- |
| A1 | 标准 12 角色、多 vendor、含 `@medium/@xhigh/@max` 与 `inherit-parent`/`auto` | `sheet ok`（exit 0） |
| A2 / A2b | UTF-8 BOM + CRLF，含 `session hook: off` | `sheet ok`，且精确命中 `session hook: off` |
| A3 / A3b | UTF-16LE + BOM（`ff fe`）+ CRLF，含 `session hook: off` | `iconv` 正常解码，`sheet ok` 且精确命中 `session hook: off` |
| A4 | 损坏的 UTF-16LE（`ff fe` 后奇数字节） | `sheet invalid: cannot decode ...`（exit 1） |
| A5 | 双 CR（`session hook: off\r\r\n`）与 NUL 走私（`session hook: o\0ff`） | 均被替换为 `\001`，不会误命中 `session hook: off` |
| A6 | 仅写 2 个角色（模拟只采纳 `arena` 的局部 sheet） | `sheet invalid: missing role ...`（exit 1）— 证明校验器强耦合 12 角色全集 |
| A7a / A7b | panel 角色全部为 `claude-*`（单 vendor） | 无标记时 exit 1（`from one vendor (claude)`）；追加 `panel vendors: any` 后 `sheet ok`（exit 0） |
| A8 | 在角色上写 `gpt-5.4 @ultra`（`ultra` 存在于 `codex-session-effort.mjs`，但不在 `models.json`） | exit 1（`not a model ID`）— `sheet.awk` 只剥离 `models.json` 印出的 5 个等级 |
| A9 | 在角色上写 Antigravity 合法档位 `flash_lite`（含下划线） | exit 1（`not a model ID`）— 正则 `^[a-z0-9][a-z0-9.-]*$` 拒收下划线 |

### Part B：`session-start.sh` 查找优先级与多 Harness 隔离（15 项）

| 用例 | 条件 | 实测结果 |
| --- | --- | --- |
| B1 / B2 | Claude Code：从仓库子目录运行，用户级与项目级 `.claude/pstack-models.md` 开关相反 | 项目级整表覆盖用户级（`git rev-parse --show-toplevel` 自动定位仓库根） |
| B3 | Claude Code：项目级 `on` + 环境变量 `PSTACK_SESSION_HOOK=off` | 环境变量覆盖项目级，stdout 为空 |
| B4a / B4b | Codex：项目级 `.claude/pstack-models.md` 为 `off`，用户级 `$CODEX_HOME/pstack-models.md` 为 `on` 且含完整角色行 | Codex **忽略**项目级 sheet 仍注入 mandate，且输出中**不含任何角色行**（无 `bug-fix:`） |
| B5 | Codex：用户级 sheet 含 `session hook: off` | stdout 为空 |
| B6a – B6e | Antigravity：sheet 混入 `flash_lite`、`pro @xhigh`、非法模型名 `opus`/`evil-injection-model; rm -rf /` 与 prompt injection 文本 | JSON `injectSteps` 仅保留白名单重建后的 `feature, refactoring: flash_lite` 与 `bug-fix: pro`（剥离 `@xhigh`）；ignored 列表只报印出的角色名 `perf-issue` 等，**不回显**恶意模型名与注入文本 |
| B7 | Antigravity：`session hook: off` | 输出合法空 JSON `{}`（而非空串） |
| B8 | Antigravity：损坏的 UTF-16LE sheet | fail-open，仍注入 routing mandate 且不崩溃 |
| B9 | Codex：sheet 同时含 `session hook: off`（在前）与 `session hook: on`（在后） | **依然关闭** — `session-start.sh` 用全文件 `grep -qx 'session hook: off'`，而非 `sheet.awk` 的末行覆盖 |
| B10 | Codex：sheet 写 `session hook: off `（末尾多一个空格） | **保持开启** — `grep -qx` 不做 trim，与角色行调用 `sheet_trim()` 的行为不一致 |

### Part C：`codex-session-effort.mjs` 活体 Turn 解析（4 项）

| 用例 | 条件 | 实测结果 |
| --- | --- | --- |
| C1 | 活跃 turn（`task_started` + `turn_context.effort = "xhigh"`，无 `task_complete`） | `{"effort":"xhigh"}`（exit 0） |
| C2 | 追加 `task_complete`（已完成 turn） | `{"effort":null,...}`（exit 1，拒绝复用过期 effort） |
| C3 | 未设置 `CODEX_THREAD_ID` | `{"effort":null,...}`（exit 1，拒绝从 `config.toml` 猜测） |
| C4 | 存在两份同 thread ID 的 rollout（模拟 `thread/revert` 且无 sqlite 索引） | `{"effort":null,...}`（exit 1，遇歧义直接失败） |

## 结论

- 全部 4 条假设均获证实。
- 额外暴露出 3 个极易踩坑的实现细节：
  1. **`session hook:` 解析与角色行不一致**（B9、B10）：角色行是"去空白 + 末行覆盖"，但 `session hook: off` 是全文件精确匹配 `grep -qx`——文件里残留一行旧的 `session hook: off` 会盖过末尾新写的 `on`，而多打一个尾随空格又会让 `off` 静默失效。
  2. **effort 词表在仓库内不完全一致**（A8）：`codex-session-effort.mjs` 接受 8 个等级（含 `none`/`minimal`/`ultra`），但 `models.json` 与 `sheet.awk` 只认 5 个（`low`/`medium`/`high`/`xhigh`/`max`）。
  3. **Codex 没有项目级 sheet 且不注入角色行**（B4a/B4b）：把模型行塞进全局 `~/.codex/AGENTS.md` 是迫不得已的变通，对共享软链全局规则文件的多 harness 环境有直接污染风险。
