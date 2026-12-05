---
name: ps-recall
description: "Reconstruct recent working context across past workspace chats, live git/PR state, and project standing records ('recall my work on X', 'catch me up on X', 'where did I leave off', 'what have I been working on'). Strictly read-only. Use `ps-why` for code archaeology ('why does X work this way') and `ps-ketchup` for changes inside the current chat since your last message."
---

# Recall (Cross-Session Working Context)

Before starting or resuming work, rebuild where things stand across recent chats, live repository state, and shared project records, then hand back a tight brief and concrete next move. Stay strictly **read-only** — do not modify files or branches.

## 1. Lock Scope First

Pin three bounds before searching and state them in your brief:
- **Window**: Concrete date range (default: last 7 days). Never silently narrow "all" to "recent N".
- **Topic**: Named feature, bug, subsystem, or file (if given).
- **Workspace**: Active repository/workspace only. **Never read transcripts belonging to other projects** unless the user explicitly asks.

If the user already supplied a complete current-state capsule (paths, branch, change), use it and skip mining.

## 2. Search Workspace Chat History (Harness-Aware)

Read only the active runtime's transcript store for **this workspace**:
- **Claude Code**: `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects/<encoded-cwd>/<uuid>.jsonl` (non-alphanumeric characters in `cwd` become `-`). Never glob across all projects.
- **Codex CLI**: `${CODEX_HOME:-~/.codex}/sessions/YYYY/MM/DD/*.jsonl` (and `archived_sessions/`). Inspect each file's initial `session_meta` record and **keep only rollouts whose `payload.cwd` matches this workspace or one of its worktrees**. Chat messages are `response_item` records with `payload.type == "message"` (skip `developer` records).
- **Antigravity**: `<appDataDir>/brain/<conversation-id>/.system_generated/logs/transcript.jsonl` for conversations belonging to this workspace.

Search discipline:
- Order candidates by modification time (`ls -t`), never by UUID name.
- Skip the current conversation and obvious test/eval noise.
- Grep the topic first, then read only matching regions.
- For 1–2 matching chats, read directly. For larger corpora, fan out parallel read-only subagents so raw transcripts stay out of the main context; each returns per-chat topic, goal, decisions, open threads, corrections, and artifacts citing the chat ID.
- If local transcripts are unavailable on this host, say so explicitly and continue with Step 3.

## 3. Sweep the Shared Record & Verify Live State

Whenever the request names a feature, file, subsystem, or bug (skip only for pure activity recall like "what did I do this week"):
- **Source control & tracker**: Check live `git log`, `git branch`, `git status`, `git diff`, and `gh pr list` / `gh issue list` (when a remote is configured) to verify whether surfaced threads were merged, reverted, or left uncommitted.
- **Standing-rule locations**: Check `AGENTS.md` / `CLAUDE.md` and sweep every recorded queue, planning tree, memory directory, or decision log they name (e.g. `.planning/`, `decisions.tsv`, `docs/`) before reporting anything as never recorded.
- **Connected tools**: Check available issue/error/doc tools if configured; skip unavailable integrations and report them as unavailable. Null results are findings.

## 4. Human-Ruling Epistemics

When a human decision or ruling defines scope:
- Find and quote the speaker's original attributable wording with a source pointer (chat ID, PR comment, doc path) rather than relying on a paraphrase.
- Label agent summaries or interpretations explicitly as summaries. If a project note or agent summary contradicts an attributable human ruling, call out the contradiction plainly.
- Repeated copies of one paraphrase count as one chain, not independent confirmation. If the original is unavailable, state that the scope remains uncertain.

## 5. Output Contract

Keep the brief scannable, on-topic, and plain-spoken (cut detail before cutting threads; sanitize private paths/tokens before any public output):

- **Capsule**: At most 5 bullets — what this work is and where it stands overall.
- **Threads**: One line per work unit, prefixed with **exact status tag**:
  - `[merged #N]` | `[open PR #N]` | `[in flight <branch>]` | `[verified, uncommitted]` | `[reverted #N]` | `[planned, not started]`
- **Problems**: At most 5 recurring issues, including symptoms and any reverted fix + root cause so the next attempt starts where the last failed.
- **Next move**: The single most useful concrete next action.
- **Sources & gaps**: Cite chat IDs and record pointers; state which sources were checked or unavailable (e.g. no git remote).
