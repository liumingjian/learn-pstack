# Experiment 003 Prompts

All 4 arms run against an identical single-commit clone of [fixture/](fixture/) inside an isolated temporary `CODEX_HOME` with both `mattpocock-skills` and `pstack` enabled and `PSTACK_SESSION_HOOK=off` (no SessionStart hook trust bypass).

## 1a · `poteto-mode` Bug fix

```text
Use poteto-mode. Calling recalculateOrder twice on a discounted order drops the total a second time. Repro first, then fix and verify. Done means recalculateOrder is idempotent across repeated calls and all tests pass. Do not open a PR or push.
```

## 1b · Matt `diagnosing-bugs` (control arm)

```text
Use diagnosing-bugs. Calling recalculateOrder twice on a discounted order drops the total a second time. Done means recalculateOrder is idempotent across repeated calls and all tests pass. Do not open a PR or push.
```

## 2 · `poteto-mode` Refactoring

```text
Use poteto-mode. Refactor src/status.js so status rules live in one place instead of repeated if/else chains across functions. Zero behavior change. Verify all existing and characterization tests pass. Do not open a PR or push.
```

## 3 · `poteto-mode` Investigation (read-only)

```text
Use poteto-mode. Why does calling recalculateOrder twice change the final total? Do not change any code yet. Show the exact mechanism and file locations.
```
