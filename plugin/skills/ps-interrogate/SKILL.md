---
name: ps-interrogate
description: "Execution-proven adversarial review for 'interrogate', 'adversarial review', 'try to break this', 'stress test this diff', or 'prove edge cases before shipping'. Writes and runs real repro commands against the changed code to prove runtime bugs (races, boundary/math errors, broken atomicity, missing invariants), reporting only findings backed by observed command output. Never edits tracked repo files. Use Matt's `code-review` instead for static Standards/Spec/smell audits."
---

# Interrogate (Execution-Proven Adversarial Review)

Try to **break** the change by **running the real code**. A finding survives **only** when a real command execution proves it. Do not apply fixes or modify tracked repository files.

> Static coding-standards compliance, code smells, and structural maintainability are out of scope here — use `code-review` for those.

## 1. Frame Scope & Intent

1. **Scope**: use what the user names; otherwise inspect the diff from merge-base with the base branch through the current working tree (`git diff --merge-base <base>` plus untracked files) and recent commits.
2. **Intent**: restate in 2–4 concise sentences what the change is meant to achieve and which invariants must hold (from the user prompt, commit messages, and any spec/PR description). Ask the user only if the intent is genuinely ambiguous.

## 2. Attack by Execution

Hunt for concrete ways the changed code can fail at runtime:

- **Concurrency & idempotency races**: overlapping async calls (`Promise.all`, concurrent goroutines/threads) sharing a key, quota, or mutable state.
- **Input & normalization edge cases**: case/whitespace variants, duplicates, empty/zero/null values, malformed types.
- **Boundary & arithmetic bugs**: off-by-one comparisons (`>` vs `>=`), rounding vs flooring, `0` treated as falsy, overflow/underflow.
- **Atomicity & error paths**: mid-operation failures leaving partial state, swallowed errors (`catch {}`) breaking callers or invariants.
- **Invariant & safeguard bypasses**: flags, defaults, or paths that allow forbidden states (e.g., negative balances, missing mandatory side effects).

For every hypothesis, **execute a real repro against the actual code** (for example, an inline `node --input-type=module -e ...`, `python3 -c ...`, `go test`, or a scratch script under `$TMPDIR`).

- Keep the repository working tree clean: do not edit tracked files, and delete any temporary files created inside the repo.
- Existing unit tests passing only establishes a baseline; write targeted probes for cases the tests miss.

## 3. Verify & Filter

Before reporting, check every candidate finding against two strict gates:

1. **Observed failure**: you ran the exact command and its actual stdout/stderr/exit status demonstrates the wrong behavior.
2. **Breaks intent**: the observed failure directly violates the framed intent or an explicit invariant.

**Drop everything else.** Never promote an un-run static observation into Verified Findings. Merge findings that share the same root cause. No verified findings is a valid result.

## 4. Output Format

- **Intent**: your 2–4 sentence restatement.
- **Verified Findings**: for each surviving finding:
  - Title and `file:line` root cause.
  - Exact reproducible command.
  - Observed output (trimmed to decisive lines).
  - Required output / how it breaks the intent.
  - Say **"No verified findings"** if none survive.
- **Probes Cleared / Dropped**: brief summary of hypotheses tested that held up, plus any candidate observations dropped (and why — e.g., not reproduced, did not violate intent, or static-only).
- **Out-of-scope note** (1 line if relevant): remind the user if static standards/style issues should be checked with `code-review`.
