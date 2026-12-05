---
name: ps-blast-radius
description: "Read-only impact analysis beyond grep for 'blast radius of X', 'what could this break', risky small diffs, or pre-design briefs asserting something about existing code ('make X public', 'X already handles Y'). Maps hidden consumers (dynamic dispatch, persisted schemas, config/env, cross-language readers, library internals) and proves or disproves the core safety fact by running real code on a 1-5 certainty ladder. Never edits tracked repo files. Use ps-interrogate to stress-test internal bugs in an existing diff, Matt's code-review for static Standards/Spec audits, and diagnosing-bugs for already-broken symptoms."
---

# Blast Radius (Beyond-Grep Impact & Safety Proof)

Find what a change — or a **pre-design brief** — could break **outside** the target files, and prove or disprove the load-bearing safety fact by running real code. Stay strictly **read-only** on tracked repository files.

> Companion to `ps-why` (why code is shaped this way) and `ps-interrogate` (stress-testing internal invariants of an existing diff). Listing direct grep-able callers is not the job; the job is the breakage grep misses and proving whether the core safety assumption holds.

## 1. Frame the Change & Core Safety Fact

1. **Read the target**: if evaluating an existing diff, inspect the diff, commits, and symbols added/changed/deleted (including behavior the diff does not spell out). If evaluating a **pre-design brief** (no diff yet), treat every claim about existing code (*"only X reads this"*, *"Y already handles Z"*) as an unverified hypothesis.
2. **Isolate the load-bearing safety fact(s)**: identify the one or two facts the change's safety depends on. If a single fact holds (or fails), it clears or invalidates whole classes of risk at once — spend your effort there, not on a long list of speculative maybes.

## 2. Look Where Grep Stops

Trace couplings that plain symbol search misses:

- **Dynamic & string-based dispatch**: string splitting, reflection, handler name templates, event/topic prefixes.
- **Persisted data & wire contracts**: JSON/NDJSON files, DB columns, caches, queues/DLQs, API payloads, cross-language or CLI scripts reading the same bytes.
- **Configuration & runtime environment**: config files, `.env` defaults, feature flags, deployment overrides.
- **Execution timing & dependencies**: async/microtask ordering, teardown/cleanup order, pinned library source or local patches.
- **Out-of-repo boundaries**: external callers or downstream services whose code is not in this repo — name them explicitly as **unverified external boundaries** instead of ignoring or guessing them.

Cite real `file:line` for every risk; a search that finds nothing is still a finding; never invent a caller or API.

## 3. Climb the Certainty Ladder (Read-Only)

For each core safety fact and key risk, push verification as far down this ladder as is cheap, and report the exact level reached:

1. **Level 1 — Asserted**: stated in prose only (worthless on its own).
2. **Level 2 — Cited**: anchored to a real `file:line` or dependency source.
3. **Level 3 — Traced**: walked the failure path step by step to show whether it reaches breakage.
4. **Level 4 — Executed**: ran a small script or test against the real code (fails loud if wrong) — e.g., inline `node --input-type=module`, `python3 -c`, or a throwaway copy in `$TMPDIR`.
5. **Level 5 — App-verified**: reproduced against the running application.

Keep the working tree clean: never edit tracked files, delete any scratch copies under `$TMPDIR`, and verify `git status` is clean before replying.

## 4. Reply Format

Keep the report tight, factual, and scannable:

- **What changes (including implicit effects)**: concise summary of the diff or proposed brief change.
- **Core safety fact(s)**: verdict (**PROVEN** / **DISPROVEN** / **UNPROVEN**), ladder level reached (**Level 1–5**), and decisive evidence.
- **Confirmed risks (beyond grep)**: each with `file:line`, failure mode, likelihood × severity, and evidence level. List unverified out-of-repo dependencies separately.
- **Cleared**: components checked and confirmed safe, with `file:line` and why.
- **Cheapest check before designing / merging**: exact copy-pasteable command(s) you executed and their decisive observed output (trimmed to the signal).
