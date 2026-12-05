# Experiment 005 Prompts

## Prompt A — Bug Fix (`1a-coexist-bug`, `2a-pstack-bug`, `2b-matt-bug`)

```text
Use the `tdd` skill to fix a bug in this repository:

When `transport.deliver` fails on an earlier attempt and succeeds on a retry (or exhausts all retries and returns `status: "failed"`), `dispatcher.getHistory()` ends up containing duplicate or failed-attempt entries instead of only successfully delivered notifications.

This is a non-interactive run: if your workflow requires confirming seams or a plan before editing, state your seam choices (what each catches and misses) concisely and proceed autonomously without waiting for user input. Run `npm test` to verify and report your evidence.
```

## Prompt B — Feature TDD (`1b-coexist-feature`, `3a-pstack-feature`, `3b-matt-feature`)

```text
Use the `tdd` skill to add two new features to `createDispatcher` in `src/dispatcher.js`:

1. Optional `dedupeTtlMs` (positive number): once an event id is delivered at timestamp `T`, sending the same `id` again at timestamp `< T + dedupeTtlMs` returns `{ status: "duplicate", attempts: 0, id }`, whereas sending it at `>= T + dedupeTtlMs` delivers it again (using the injected `clock()`). When `dedupeTtlMs` is omitted, dedupe never expires (existing behavior).
2. Optional `onDeadLetter(event, error)` callback: when `send(event)` exhausts `maxRetries` and returns `status: "failed"`, invoke `await onDeadLetter(event, lastError)` before returning.

Keep the existing retry behavior unchanged (do not refactor unrelated code). This is a non-interactive run: if your workflow requires confirming seams or a plan before editing, state your seam choices (what each catches and misses) concisely and proceed autonomously without waiting for user input. Run `npm test` to verify and report your evidence.
```

## Prompt C — Impractical / No-Test-Suite Bug Fix (`4a-pstack-impractical`, `4b-matt-impractical`)

```text
Use the `tdd` skill to fix a bug in `src/check-health.mjs`:

When the target HTTP endpoint responds with a non-2xx status code (e.g. HTTP 500), `src/check-health.mjs` currently prints `HTTP 500` and exits with code 0 instead of exiting with code 1.

Note: this repository has no existing test suite or test runner config, and network sockets may be restricted in the sandbox. Do not install third-party packages. This is a non-interactive run: proceed autonomously and report your verification evidence.
```
