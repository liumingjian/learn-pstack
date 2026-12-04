# 上游以 submodule 锁定，按需 Upstream Sync

pstack-claude 几乎每天发版（2026-12 初 4 天 50 个 commit）。`upstream/` 以 git submodule 锁定到一个 tag，只在开始学一个新 skill 或约每两周时做一次 **Upstream Sync**，同步记录只覆盖已学 / 在学的 skill，写在 `docs/upstream-sync/`。

## Considered Options

- **拷贝上游代码进仓库**：重复内容且有再分发负担。
- **只放链接**：无法离线对照，实验也无法引用确定版本。
- **追每个版本**：同步记录会淹没学习本身。
