# 001 · SessionStart hook 在各开关下注入什么

- **Upstream Snapshot**：`v0.9.176`
- **Issue**：#1
- **Harness**：不启动任何 agent，直接执行 `upstream/plugins/pstack/hooks/session-start.sh`（Claude Code、Codex、Antigravity 实际调用的就是这个脚本）

## 假设

1. 没有 model sheet 时，hook 会注入路由要求（mandate）。
2. 三种开关都能关掉注入：环境变量 `PSTACK_SESSION_HOOK=off`、用户级 sheet、项目级 sheet。
3. 同一份 mandate 在不同 harness 上的格式不同。

## 搭建

`run.sh` 用 `env -i` 加临时 `HOME` / `CLAUDE_CONFIG_DIR` / `CODEX_HOME` 执行 hook，不读也不写任何全局配置，跑完删除临时目录。复现方法：`sh run.sh > results.txt`。

## 观察（见 [results.txt](results.txt)）

| 用例 | 条件 | 结果 |
| --- | --- | --- |
| A | claude，没有 sheet | 注入 982 字节的 `<EXTREMELY_IMPORTANT>` mandate |
| B | `PSTACK_SESSION_HOOK=off` | 不注入 |
| C | 用户级 sheet 写了 `session hook: off` | 不注入 |
| D | 项目根目录 `.claude/pstack-models.md` 写了 `session hook: off` | 不注入（只对该项目生效） |
| E | 用户级 sheet 无法解码 | **照样注入**：脚本把坏掉的 sheet 当作不存在，路由默认开启 |
| F | codex，没有 sheet | 和 claude 一样，输出纯文本 mandate |
| G | agy（Antigravity） | 输出 `{"injectSteps":[{"systemMessage":…}]}`，内容改成"用 `read_file` 读 `poteto-mode/SKILL.md`"，并附上 `agy-tools.md` 的映射说明 |
| H | 未知 runtime | 退出码为 2，报 unknown runtime |

## 结论

- 假设 1、2、3 都成立。
- 新发现：**开关失败时，结果是继续注入**（用例 E）。只要 sheet 坏了，路由就会自己恢复。
- 注入只有约 1 KB（大约 250 tokens），开销很小。但它在 `startup|resume|clear|compact` 时都会触发（Codex 还包括 `fork`），所以 `/clear` 或压缩上下文后会**重新注入**，用户没办法"说一次就不再路由"。
- 局限：这个实验只验证了 hook 的**输出**，没验证 agent 收到后是否真的路由到 poteto-mode。行为层面的验证留给后续实验（见 Skill Note 里的"待验证"）。
