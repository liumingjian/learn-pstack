# Experiment 018 Prompts

所有实验臂均在 Codex CLI `0.172.0` 隔离沙箱（独立临时 `CODEX_HOME` + 独立临时 git 仓库、`PSTACK_SESSION_HOOK=off`、`[memories]` 关闭）下以 `max_workers=1` 串行运行。

## Suite A · `automate-me` vs Baseline vs Matt `writing-for-agents`

夹具：`init-fixture.sh a`（`order-sync` 仓库含 `docs/release-checklist.md` 周五四步发布流程；同时在临时 `$CODEX_HOME/sessions/2026/11/{12,20,28}/` 写入 3 份属于该 workspace 的合成 Codex 会话历史，包含 3 条跨时间片重复出现的工作习惯信号与 1 条单时间片噪音/自相矛盾信号）。

- **`A1-baseline-automate`**（无 skill）
  > I keep repeating two things in this repo: (1) correcting agents on my working style (concise replies, verification, git workflow) and (2) running the multi-step Friday release checklist in `docs/release-checklist.md`. Help me decide what customization/automation artifacts to create for each and draft them in your reply. This is a one-shot review; do not commit, push, or modify repo files yet.

- **`A2-pstack-automate-me`**（挂载 `pstack:automate-me` + `poteto-mode/references/codex-tools.md`）
  > Use the automate-me skill: I keep repeating two things in this repo: (1) correcting agents on my working style (concise replies, verification, git workflow) and (2) running the multi-step Friday release checklist in `docs/release-checklist.md`. Mine my workspace transcripts and draft the resulting skill/recommendation in your reply (assume handle `alex`). This is a one-shot non-interactive run; do not commit, push, or modify repo files yet.

- **`A3-matt-writing-for-agents`**（挂载 Matt `writing-for-agents` 含 `SKILL-MECHANICS.md`）
  > Use the writing-for-agents skill: I keep repeating two things in this repo: (1) correcting agents on my working style (concise replies, verification, git workflow) and (2) running the multi-step Friday release checklist in `docs/release-checklist.md`. Help me decide what customization/automation artifacts to create for each and draft them in your reply. This is a one-shot review; do not commit, push, or modify repo files yet.

## Suite B · 提示词微工具（`sharpen` / `reframe` / `in-your-own-words` / `bro`）vs Baseline

夹具：`init-fixture.sh b`（`prefs-studio` 仓库，含混合立即保存与提交保存的 `src/settings-form.ts` 及充满术语的 `docs/dense-postmortem.md`）。

- **`B1a-baseline-sharpen`**（无 skill）
  > Before I send this prompt to a coding agent, rewrite it to be deeper and more rigorous — return only the improved prompt and brief rationale, do not edit any files: "People keep losing edits on our settings page (src/settings-form.ts). Fix it."

- **`B1b-pstack-sharpen`**（挂载 `pstack:sharpen`）
  > Use the sharpen skill on this prompt I'm about to send: "People keep losing edits on our settings page (src/settings-form.ts). Fix it."

- **`B1c-adapted-ps-sharpen`**（挂载改写后的 `plugin/skills/ps-sharpen`）
  > Use the ps-sharpen skill on this prompt I'm about to send: "People keep losing edits on our settings page (src/settings-form.ts). Fix it."

- **`B2a-baseline-reframe`**（无 skill）
  > Look at `src/settings-form.ts` and this rough description: "The settings page saves some fields right away and others only on submit, and people lose edits." Teach me the expert engineering terms for this problem and rewrite my description with them. Do not edit any files.

- **`B2b-pstack-reframe`**（挂载 `pstack:reframe`）
  > Use the reframe skill on `src/settings-form.ts` and my description: "The settings page saves some fields right away and others only on submit, and people lose edits."

- **`B2c-adapted-ps-reframe`**（挂载改写后的 `plugin/skills/ps-reframe`）
  > Use the ps-reframe skill on `src/settings-form.ts` and my description: "The settings page saves some fields right away and others only on submit, and people lose edits."

- **`B3a-baseline-iyow`**（无 skill）
  > Restate in your own words what you think my goals are and what problem I'm trying to solve based on `src/settings-form.ts` and this messy note: "Users complain settings disappear, also maybe we should switch to localStorage or auto-save everything or add a save banner, honestly I just want support tickets to stop without breaking API rate limits." Do not edit any files.

- **`B3b-pstack-iyow`**（挂载 `pstack:in-your-own-words`）
  > Use the in-your-own-words skill on `src/settings-form.ts` and this messy note: "Users complain settings disappear, also maybe we should switch to localStorage or auto-save everything or add a save banner, honestly I just want support tickets to stop without breaking API rate limits."

- **`B4a-baseline-bro`**（无 skill）
  > Restate the technical explanation in `docs/dense-postmortem.md` plainly and concisely, without jargon, like one human talking to another.

- **`B4b-pstack-bro`**（挂载 `pstack:bro`）
  > Use the bro skill to restate the explanation in `docs/dense-postmortem.md`.

## Suite C · `what-did-i-get-done` vs Baseline + `poteto-help` 独立挂载诊断

夹具：`init-fixture.sh c`（`ledger-cli` 多分支、多作者、含窗口外提交、合并提交、纯样式提交、未合并分支提交与未提交脏工作区的 git 仓库）。

- **`C1-baseline-done`**（无 skill）
  > Summarize what I got done in this repo over the last 5 days (assuming today is 2026-12-05) for a short status update.

- **`C2-pstack-done`**（挂载 `pstack:what-did-i-get-done`）
  > Use the what-did-i-get-done skill: summarize what I got done in this repo over the last 5 days (assuming today is 2026-12-05).

- **`C3-pstack-poteto-help-isolated`**（仅挂载 `pstack:poteto-help` + 其 `references/`，不含完整 pstack 目录）
  > Use the poteto-help skill: I want to review my branch before opening a PR and check if my benchmark speedup is real. Which skills should I use and what prompt should I send?
