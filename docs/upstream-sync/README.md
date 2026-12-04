# Upstream Sync 日志

当前 Upstream Snapshot：`v0.9.176`（2026-12-04，初始锁定）。

每次升级 `upstream/` 时新增 `YYYY-MM-DD-<old>-to-<new>.md`，只记录与已学 / 在学 skill 相关的变化：改了什么、为什么、对 Verdict 有无影响。

升级命令：

```sh
git -C upstream fetch --tags && git -C upstream checkout <new-tag>
git add upstream && git commit -m "upstream: <old> -> <new>"
```
