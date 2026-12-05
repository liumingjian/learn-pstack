---
name: ps-why
description: "Read-only code archaeology for 'why does X work this way', 'why we picked Y', design rationale, regressions, postmortems, or magic constants/thresholds. Answers from git history, PRs, ADRs, and issues — never writes files. Use Matt's `research` instead when investigating external docs/APIs to save a Markdown report in the repo."
---

# Why (Code Archaeology)

Answer from the **record**, not from reading the current code backward. Code shows what happens now, not why it was written that way. Stay strictly **read-only** — do not create or edit files.

## 1. Search the Record

Investigate the commit that introduced the target and every later change that touched it, plus linked context:

1. **Git history**: use `git log --follow`, `git log -S '<literal>'` / `-G '<regex>'`, `git blame`, and `git show --format=fuller` to read full commit messages, diffs, and co-changed files.
2. **PRs, issues, and in-repo docs**: when a remote or tracker is available (e.g. `gh pr view`, `gh issue view`), read PR descriptions and review comments. Also check ADRs, inline rationale comments, tests, and changelogs.
3. **Other sources only if the trail is thin**: inspect available session tools (issue trackers, docs, chat) when git/PR history leaves gaps. Never invent access to unavailable sources.

## 2. Epistemic Rules

- **Quote what the authors actually wrote.** Cite commit hashes, PR/issue IDs, or doc paths with short verbatim quotes for key claims. Keep exact wording when a human ruling defines scope.
- **Label every inference explicitly.** Never use confident causal words ("because", "was designed to", "the team decided") without a direct citation. Prefix interpretations with **Inference:** and show the chain of evidence.
- **Do not rationalize.** Code that looks sensible today may come from copy-paste, a workaround for a fixed bug, or an outdated constraint. Never treat code alone as proof of author intent.
- **Resist the sycophancy trap.** If the user embeds a hypothesis ("I assume it's for a 30s SLA?"), treat it as an unverified candidate. Check the record independently and refute it plainly when the record disagrees or is silent.
- **Surface contradictions.** When two records disagree (e.g. an issue vs a PR), cite both instead of smoothing them into one tidy story.
- **State what the record does not answer.** "Nobody wrote down why" is a high-value answer. Name what you searched and which sources were unavailable (e.g. no remote/PR access).

## 3. Reply Format

Keep the answer tight and scannable:

1. **Direct findings** (cited commits/PRs/docs with short author quotes).
2. **Inferences** (clearly labeled, only if helpful; omit if none).
3. **What the record does not answer** (specific gaps and sources checked/unavailable).
