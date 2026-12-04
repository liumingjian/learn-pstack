# 采纳走自建 Curated Plugin：ps- 前缀、无 Session Injection

永远不整包安装 pstack。毕业为 Adopt / Adapt 的 skill 复制（保留 MIT 署名与 NOTICE）到本仓库 `plugin/`，统一改名为 `ps-<name>`，且插件不带任何 SessionStart hook 或全局路由指令——pstack 能力只能被显式调用或由 skill description 触发。

与 **Matt skills** 完全同名的（如 `tdd`、`teach`）默认用 Matt 的；pstack 版本只有 Adapt 后才以 `ps-tdd` 等名称共存，并在 description 中写清"何时用它而不是 Matt 的版本"。`swarm` 以 `ps-swarm` 收录，避开 Antigravity 内置 `/swarm`。

## Considered Options

- **整包安装 + 关闭 hook**（`setup-pstack` 里 `session hook: off`）：68 个 skill 的 description 仍会全部参与触发，Collision 无法控制。
- **保留原名、依赖插件命名空间**（`pstack:tdd`）：裸名仍然歧义，各 harness 的命名空间行为也不一致。
