---
name: ps-ketchup
description: "Read-only catch-up on what changed in this chat since your last message, in plain words with small visuals, plus every call waiting on you so you can decide from the reply alone. Use `ps-recall` to rebuild context across past chats and branches."
---

# Ketchup (In-Chat Catch-Up & Pending Decisions)

Catch the user up on what changed in **this chat** since the last message they wrote before invoking this skill, and lay out every decision waiting on them so they can decide from your reply alone. Ignore notifications and subagent results when locating the user's last message. Assume the user remembers their last message and nothing after it.

## Voice

Write in plain words and short sentences, like one teammate catching up another:
- Say what changed for the user, not how you implemented it. Say "the tests pass", not "CI is green".
- Omit commit hashes, file paths, shell commands, build numbers, and test counts unless the user needs one to act.
- Call each PR, branch, or agent by a name the user recognizes, not an internal label you invented.
- If a fact needs context to make sense, include the context or leave the fact out.

## 1. Gather & Verify (Strictly Read-Only)

Keep this turn **read-only**: do not edit code, start apps/jobs, commit, or post anything. Make visuals only from facts already on hand.

1. Collect your own work since the user's last message, reports from subagents, and messages from anyone else in the chat.
2. Check the live state of each PR, CI run, branch, or subagent the chat touched.
3. **Verify every number you plan to report** against the actual log, test output, or artifact it came from. If a reported number contradicts the source artifact, correct it and state the correction explicitly.
4. Identify every **action item** — a decision or step only the user can take (product choice, approval, irreversible action, or access you lack), including open calls raised before their last message:
   - Work you can still do yourself is **not** an action item. Never invent calls to pad the reply.
   - An unasked step the work does not need is **not** an action item unless it is irreversible and waiting on the user — give it one line and no visual.
   - For each item collect: link/ID (omit if absent), what changes for users, evidence behind your pick, risk, and your pick. Write `unknown` for any needed fact you do not know.

## 2. Visuals

A visual is a picture: an inline screenshot, video, Mermaid diagram, or chart rendered from real data. A Markdown table is **not** a visual.
- Draw a visual only when seeing beats sentences: how a design connects, a PR stack/dependency chain with state, before/after of a fix, or options side by side. Never draw a status list, action-item list, or disconnected boxes.
- Keep diagrams glanceable: **at most 6 boxes, at most 8 words per box**, plain labels (not `"Tests: pass"`). Put longer explanations in text.
- Embed screenshots/videos inline for visible changes (if none exist yet, mark the summary line `"No screenshot yet"` and describe what changed on screen). Never invent numbers or draw uncaptured screens. Never repeat the same fact across text and visuals.

## 3. Reply Structure

Spend words on the decisions, not the backstory. Keep "what happened" under ~100 words (excluding visuals), and omit work that changed nothing for the user. Never drop or compress action items to meet a word target — the reply alone must be sufficient to decide.

1. **Opening line**: One short sentence naming what waits on the user, or stating nothing waits. (If nothing happened and nothing waits, say so and stop.)
2. **What happened** (visuals first):
   - Inline visuals / small Mermaid diagram (if helpful).
   - One short plain-spoken bullet per thing the user asked for: what came of it and whether it is done, still running, failed, or not checked (write as speech: `"Search was slow from a missing index"`, not `"Search review: done"`). Name bugs found and fixed along the way. Never mark an item done while it still waits on the user, and do not repeat what action items say.
   - At most 3 short lines for new facts or corrected numbers that change what the user knows or must do.
   - One line naming any remaining work you can continue yourself (omit if none).
3. **Waiting on you (action items)**:
   - State the call (`merge`, `approve`, `pick`) and your explicit pick (including any prerequisite step or irreversible consequence). Always include the PR/issue/item number or link.
   - **Single item**: one bullet with call, pick, user impact, evidence, and risk (even when low, e.g. *"Low risk: only the timeout constant changes."*). Mention waiting cost only if beyond simple delay (e.g. deadline or data loss).
   - **Shared call across items**: state the call and pick once, then one bullet per item **ordered riskiest first** (note an item's pick only where it differs).
   - **Choice between options**: list every option weighed with its gain and cost (plus current state if any); costs serve as the risk.
   - **Unasked irreversible step**: one line, explicit pick, no visual.
