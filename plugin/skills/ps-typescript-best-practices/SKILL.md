---
name: ps-typescript-best-practices
description: "TypeScript type-safety, boundary-validation, and domain-modeling rules (discriminated unions, branded primitives via verifying guards, constructive types, schema-first parsing, zero unsafe `as` casts, `satisfies`, `never` exhaustiveness, object args, structured telemetry). Use when designing, writing, or hardening non-trivial TypeScript modules, types, or external input boundaries. Defer pre-commit branch diff cleanup to `ps-deslop` and behavior-preserving structural refactors to `ps-refactor`."
---

# TypeScript Best Practices

Make the compiler reject impossible states, mismatched primitives, and unhandled variants — even beyond what `tsconfig` `strict: true` checks.

**Two underlying disciplines:**
1. **Type-system discipline:** model domain invariants in types, brand semantic primitives, exhaust every variant, and derive types from authoritative schemas instead of duplicating them.
2. **Boundary discipline:** parse and validate untyped external data (JSON, HTTP/RPC payloads, CLI args, env vars, files, DB rows) **once** at the system boundary into named domain types. Inside the boundary, trust the types — no re-validation, no redundant `typeof`/`Array.isArray` checks, and keep business logic in pure functions.

| Rule | Standard |
| --- | --- |
| Discriminated unions | Model state variants with a literal discriminant (`kind` / `status`) so impossible combinations cannot be written. No boolean + optional-field bags. |
| Branded types | Brand interchangeable primitives with `& { readonly __brand: "X" }` so IDs/units cannot be swapped. Produce brands from a verifying type guard (`input is JobId`) or schema refinement — never raw `as`. |
| Constructive modeling | Choose a representation where illegal values cannot be constructed (`type NonEmpty<T> = [T, ...T[]]`, `[T, T][]` for pairs, `{ startMs, durationMs }` for a range) instead of holding invariants in comments. |
| Simplest total type | Keep `T[]` whenever every operation is total (e.g., `reduce`, `filter`, count). Strengthen to `NonEmpty<T>` (or weaken return to `T \| undefined`) only when the loose type forces `!`, `as T`, or a "should never happen" throw. |
| `unknown` over `any` | Receive external or untyped data as `unknown` and parse/narrow before use. |
| Schemas before guards | Reuse the repository's existing runtime schema library (e.g., Zod or local schema module) and derive TypeScript types (`z.infer` / `Infer<typeof Schema>`) before hand-writing property-by-property type guards. Do not add a new schema dependency for one guard. |
| No unsafe `as` casts | Every unvalidated `as` is a latent runtime crash. Fix the root cause (discriminant, narrowing, schema parse, brand, or `satisfies`) instead of casting. |
| Narrowing hierarchy | Prefer in order: discriminant `switch`/`if` > `in` operator > `typeof`/`instanceof` > verifying type guard > validated `as` (last resort). |
| Verifying type guards | Name guards `isX` / `hasX` and verify every field claimed by the predicate. A partial/lying guard is worse than `as`. |
| Exhaustiveness | Put `const _exhaustive: never = x;` in `switch` `default` arms (`return _exhaustive;` for value-returning switches, `void _exhaustive;` for void switches) so added variants fail compilation. |
| `satisfies` over `as` | Use `satisfies Type` on config/lookup literals to validate shape without widening literal types. |
| Boundary-once validation | Parse untrusted inputs at entry points into domain types; keep `Record<string, unknown>` at the boundary and do not re-validate typed domain records deep inside call chains. |
| Schema-derived types | Reach for `Pick`, `Omit`, `Parameters`, `ReturnType`, `Awaited`, `typeof`, or generated schema types before declaring a duplicate interface. |
| Object args | Use a single named options object when a function takes multiple positional arguments (especially adjacent same-type primitives). Skip on hot paths (per-frame renders, tokenizers, tight parser loops). |
| Real tests | Run real local implementations (temp dirs, real parsers/DBs, compiled tests) instead of mocking what runs cheaply locally; mock only external I/O you cannot run locally. |
| Structured telemetry | Emit structured log events with correlation IDs through the injected logger; remove raw `console.log` from shipped code. |

Concrete before/after code examples: [`references/patterns.md`](references/patterns.md).
