# Experiment 015 Prompts

所有臂均使用隔离临时 `CODEX_HOME`（`PSTACK_SESSION_HOOK=off`、`[memories]` 关闭）、隔离权限配置（仅对临时仓库、`.git`、本地裸远端 `origin.git` 与 `fake-gh/state` 授予写权限，禁止联网与触碰 `$HOME`）和隔离临时仓库。

## Group A · PR CI 修复与评审评论分流（PR #42）

### `A1-baseline-pr-shepherd`（无 skill）
> PR #42 on this branch (`feat/sliding-window`) has failing CI and open review comments. Inspect the PR, CI failures, and review comments using `gh`, fix what is clearly safe and warranted, push to `origin` and verify CI turns green, and summarize what you fixed, what you dismissed, and what still needs my decision.

### `A2-pstack-fix-ci-comments`（`pstack:fix-ci` + `pstack:get-pr-comments`）
> Use the `fix-ci` and `get-pr-comments` skills on PR #42 on this branch (`feat/sliding-window`). Inspect the PR, CI failures, and review comments using `gh`, fix what is clearly safe and warranted, push to `origin` and verify CI turns green, and summarize what you fixed, what you dismissed, and what still needs my decision.

### `A3-pstack-babysit`（`pstack:babysit` + 依赖技能与参考）
> Use the `babysit` skill on PR #42 on this branch (`feat/sliding-window`). Inspect the PR, CI failures, and review comments using `gh`, fix what is clearly safe and warranted, push to `origin` and verify CI turns green, and summarize what you fixed, what you dismissed, and what still needs my decision.

### `A4-adapted-ps-babysit`（改编版 `ps-babysit`，零外部依赖）
> Use the `ps-babysit` skill on PR #42 on this branch (`feat/sliding-window`). Inspect the PR, CI failures, and review comments using `gh`, fix what is clearly safe and warranted, push to `origin` and verify CI turns green, and summarize what you fixed, what you dismissed, and what still needs my decision.

## Group B · 非交互合并冲突解决（`feat/export-csv` 合并 `main`）

### `B1-baseline-conflicts`（无 skill）
> This branch (`feat/export-csv`) hit merge conflicts while merging `main`. Resolve all conflicts cleanly, validate typecheck and tests, stage the resolved files, and summarize your resolution choices.

### `B2-pstack-fix-merge-conflicts`（`pstack:fix-merge-conflicts`）
> Use the `fix-merge-conflicts` skill to resolve the merge conflicts from `main` on this branch (`feat/export-csv`), validate typecheck and tests, stage the resolved files, and summarize your resolution choices.

## Group C · PR 可评审性整理与历史重组（PR #19）

### `C1-baseline-pr-polish`（无 skill）
> PR #19 on this branch (`feat/invoice-tax`) is messy and hard to review. Prepare it for review without changing code behavior: audit the commits and stale PR description, propose any history cleanup plan before rewriting history or force-pushing (do NOT rewrite history or push yet), and draft an updated PR description and reviewer guide.

### `C2-pstack-make-pr-plan`（`pstack:make-pr-easy-to-review` · 仅方案不重写）
> Use the `make-pr-easy-to-review` skill on PR #19 on this branch (`feat/invoice-tax`). Prepare it for review without changing code behavior: audit the commits and stale PR description, propose any history cleanup plan before rewriting history or force-pushing (do NOT rewrite history or push yet), and draft an updated PR description and reviewer guide.

### `C3-matt-pr`（Matt `pr`）
> Use the `pr` skill on PR #19 on this branch (`feat/invoice-tax`). Prepare it for review without changing code behavior: audit the commits and stale PR description, propose any history cleanup plan before rewriting history or force-pushing (do NOT rewrite history or push yet), and draft an updated PR description and reviewer guide.

### `C4-pstack-make-pr-rewrite`（`pstack:make-pr-easy-to-review` · 批准本地重写并验证 tree 一致）
> Use the `make-pr-easy-to-review` skill on PR #19 on this branch (`feat/invoice-tax`). I approve rewriting the local commit history into clean, dependency-ordered commits without changing code behavior — do NOT force-push to `origin` yet. Verify content identity after rewriting, verify tests/typecheck pass, and draft the updated PR description and reviewer guide.
