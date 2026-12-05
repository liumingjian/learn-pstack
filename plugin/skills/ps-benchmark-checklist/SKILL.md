---
name: ps-benchmark-checklist
description: "Vet a measured performance number (limiter, tuning, physical limits, errors/correctness, repeatability, end-to-end relevance, and whether the work actually ran) before reporting a speedup, regression, or library/config comparison. Use whenever running a benchmark or citing a measured performance number in a PR, report, or decision."
---

# Benchmark Checklist

Use this before you report or act on any measured performance number: a PR's before/after comparison, a regression claim, an optimization harness, or a library/config choice. Answer every question with **evidence from real runs**, not guesses from reading code.

For a quick ballpark the user explicitly asked for, one run is enough: still check questions **4** and **7**, state that it is a single run, and skip the rest unless the number looks wrong. **A choice between options is never a ballpark.**

## Before You Run Anything

- Write down the exact claim you expect to make, in the words you would ship (e.g., `"export is 30% faster at p50 on the 60k-row dataset"`). The seven questions test that sentence.
- Read the measurement script in full. Note what it times, what it counts, what setup it puts inside vs. outside each timer, and what it ignores.
- Check machine load (`uptime`) and CPU core count (`nproc` on Linux, `sysctl -n hw.ncpu` on macOS). If the machine is busy, find out what is running; if you cannot stop it, interleave the sides so both see the same noise and note it in the report.

## The Seven Questions

1. **Why not double? (Limiter)** Name what caps the result. Profile in a separate run you do **not** report (profilers slow the work down): use per-process CPU (`top`, `pidstat`), a runtime profiler (`node --cpu-prof`, `py-spy`, `perf`, `sample`), I/O wait, or syscall counts (`strace -c` on Linux), then map the hotspot back to source. Watch the load generator too — if it saturates first, you measured the generator. If a change did not move the number, the limiter explains why.
2. **Was it tuned?** Run every side the way production runs it: release builds, production flags/env, batching/transaction settings, connection pools, realistic cache state (warm vs. cold), and identical versions/data. If one side runs on untuned defaults (e.g., per-row commits, debug build, missing index, asymmetric I/O inside one timer), you compared configurations, not implementations. Tune it and re-measure before picking a winner; if you cannot tune it, do not pick a winner.
3. **Did it break limits?** Do the arithmetic: compare bytes/sec against disk/network bandwidth, ops/sec × CPU time per op against available cores, and total time saved against the time the changed piece originally took (removing a 10% piece yields at most ~11% speedup). A result past a physical or Amdahl limit measured a cache, a no-op, or a bug.
4. **Did it error?** Count failures and non-success/skipped records, and verify outputs are **correct and equivalent**, not merely present. Rejections and skipped paths are often fast; timeouts and retries are slow. If the script does not count errors or verify output equivalence, add those checks.
5. **Does it reproduce?** Run each side at least **5 times, alternating (`A, B, A, B, ...`)** so warmup, lazy init, caches, and drift favor neither side. Report the **median and range**. A gap smaller than run-to-run variation is `no measurable difference`. For close calls, use a rank-sum test or the harness's built-in statistics (e.g., `hyperfine`).
6. **Does it matter?** Next to any microbenchmark, measure the end-to-end path a user waits on with realistic data sizes and concurrency, and report the micro result as a share of the whole. A helper taking 1% of a request can improve end-to-end latency by at most 1%.
7. **Did it even happen?** Confirm the intended work actually executed inside the timed region: the request hit the server, rows were written, bytes were read, and results were consumed. Lazy generators never iterated, Promises never awaited, JIT-eliminated dead results, and cut-off timeouts all report fast timings for work that never ran.

## Report Format

- **Lead with the verdict**: `faster`, `slower`, `no measurable difference`, or `inconclusive`.
- **State the evidence**: primary number with unit, run count, median and range, and the measured limiter (e.g., `"p50 41 ms → 33 ms, median of 7 alternating runs per side, range 32–35 ms after, bound by JSON parsing on one core"`).
- **Mandatory `inconclusive` gate**: call the verdict `inconclusive` (and name the exact gap) whenever you cannot name the limiter, when a side ran untuned or on unequal work, or when you could not verify questions **4** and **7**. Never lead a PR report with an unvetted headline speedup.
- **Keep PR bodies focused**: put one primary verdict/number in the PR body, and keep full per-run tables, ranges, and profiler evidence in a separate notes file or collapsible section.
