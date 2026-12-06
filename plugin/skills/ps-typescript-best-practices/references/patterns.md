# TypeScript Patterns

Concise code examples for each rule in `SKILL.md`.

## Discriminated unions

```ts
// Don't: boolean + optionals allow contradictory states (loading + error)
type JobState = { running: boolean; completed: boolean; error?: string };

// Do: only valid states exist
type JobState =
  | { kind: "running"; startedAtMs: number }
  | { kind: "completed"; startedAtMs: number; output: JobOutput }
  | { kind: "failed"; startedAtMs: number; error: string };
```

Pick one discriminant key (`kind` or `status`) and stay consistent within a module.

## Branded types

```ts
type JobId = string & { readonly __brand: "JobId" };

function isJobId(input: unknown): input is JobId {
  return typeof input === "string" && /\S/.test(input);
}

function parseJobId(input: unknown): JobId {
  if (!isJobId(input)) throw new Error(`Invalid job id: ${String(input)}`);
  return input; // already narrowed to JobId; no `as`
}
```

Use `readonly __brand: "X"` consistently. Brand primitives when two values share a primitive type and could be swapped; do not brand every number by reflex.

## Constructive modeling & simplest total type

```ts
type NonEmpty<T> = [T, ...T[]];
const isNonEmpty = <T>(arr: T[]): arr is NonEmpty<T> => arr.length > 0;

// Keep plain T[] when every operation is total
const sum = (xs: number[]): number => xs.reduce((a, b) => a + b, 0);

// Strengthen input (or return T | undefined) instead of smuggling partiality with `!`
function pickPrimary(targets: Readonly<NonEmpty<string>>): string {
  return targets[0];
}

// Constructive time window: negative range is unrepresentable (derive endMs when needed)
type RetryWindow = { startMs: number; durationMs: number };
```

## `unknown`, schemas before guards, and no unsafe `as`

```ts
// Don't: `any`, `as`, or a lying guard that checks only one field
const bad = JSON.parse(raw) as User;
function lyingIsUser(x: unknown): x is User {
  return typeof x === "object" && x !== null && "id" in x;
}

// Do: parse `unknown` through the repository's schema library and infer the type
const UserSchema = z.object({ id: z.string().uuid(), role: z.enum(["admin", "member"]) });
type User = z.infer<typeof UserSchema>;

function parseUser(raw: unknown): User {
  return UserSchema.parse(raw); // use safeParse when failure is an expected branch
}
```

When the type is authored first, annotate the schema (`const userSchema: z.ZodType<User> = ...`) so the compiler rejects a schema that validates less than the type.

When removing an existing `as`:
- Missing discriminant → add a discriminant and make it a discriminated union.
- Wide source (`Record<string, unknown>`) → narrow or parse at the boundary.
- Config literal widened by `as` → switch to `satisfies`.
- Truly distinct semantic primitive → brand via a verifying type guard.

## Narrowing hierarchy & verifying guards

Prefer in order: discriminant `switch`/`if` → `in` operator → `typeof`/`instanceof` → verifying guard (`isX`/`hasX`) → validated `as`.

```ts
function isCircle(s: Shape): s is Extract<Shape, { kind: "circle" }> {
  return s.kind === "circle";
}
```

## Exhaustiveness

```ts
function describeAction(action: JobAction): string {
  switch (action) {
    case "reindex":
      return "Rebuild index";
    case "compact":
      return "Compact segments";
    default: {
      const _exhaustive: never = action;
      return _exhaustive; // for void switches: `void _exhaustive;`
    }
  }
}
```

## `satisfies` over `as`

```ts
// Preserves literal `mode: "strict"` while checking RunnerConfig conformance
export const DEFAULT_CONFIG = {
  mode: "strict",
  maxConcurrency: 4,
} satisfies RunnerConfig;
```

## Boundary-once validation & schema-derived types

Validate external data once at the entry point (JSON, CLI, HTTP, DB). Inside, accept the domain type and drop redundant `typeof`/`Array.isArray` checks. Derive projections instead of duplicating interfaces:

```ts
type JobSummaryCard = Pick<JobRecord, "jobId" | "tenantId" | "action">;
```

## Object args

```ts
// Don't: adjacent strings/numbers are easy to swap silently
scheduleJob(jobId, tenantId, maxAttempts, timeoutMs, dryRun);

// Do: order-independent and self-documenting (skip on tight hot loops)
scheduleJob({ jobId, tenantId, maxAttempts, timeoutMs, dryRun });
```

## Real tests & structured telemetry

```ts
// Real local test (temp dir / real parser) instead of mocking local helpers
const parsed = ingestWebhook(JSON.stringify(validPayload));

// Structured telemetry instead of raw console.log
logger?.info("job_started", { jobId: record.jobId, tenantId: record.tenantId });
```
