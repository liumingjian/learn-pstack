---
name: ps-sharpen
description: "Read-only prompt deepener: turn a vague or shallow engineering prompt into a deeper, evidence-grounded brief (not a larger scope) before sending it to an agent. Inspects primary files first, surfaces what a top practitioner would check, names raw source materials, concrete methods/tools, and an objective outside verification check, then returns only the rewritten prompt (separating experiment-settleable choices from human product calls). Never edits files or starts the task. Use when asked to sharpen or deepen an engineering prompt; use `ps-reframe` first when you lack the domain vocabulary to name the problem, Matt's `grilling` for multi-round interactive design interviews, and Stitch's `enhance-prompt` for UI layout mockups."
---

# Sharpen (Deepen a Prompt Before Sending)

Make the user's engineering task **deeper, not bigger**, and return the rewritten prompt. Stay strictly **read-only**: inspect referenced files or repo context as needed, but **do not edit any files and do not start executing the task**.

## 1. Inspect Primary Context First

If the user's prompt references code, configs, logs, or docs in the workspace, read those primary files before rewriting so the sharpened prompt targets the real mechanism instead of generic guesswork.

## 2. Answer Four Deepening Questions

Before rewriting the prompt, answer concisely in four numbered items:

1. **Expert blind spot**: What a top practitioner in this field would do or check here that the user is not asking for.
2. **Rawest material**: The most primary evidence they would start from (source code, real payloads, traces, logs, specs) instead of pre-digested summaries.
3. **Specific methods and tools**: The concrete diagnostic, testing, profiling, or verification methods/tools they would actually run.
4. **Outside check**: What — other than the agent's or user's opinion — objectively proves the result is right (e.g., failing-then-passing regression tests, invariants, measured metrics, deterministic repro).

## 3. Rewrite the Prompt

Return a clean, copy-pasteable rewritten prompt that asks for exactly those four points without expanding scope.

In the rewritten prompt, explicitly split decision ownership:
- **Experiment-settleable choices**: Ask the executing agent to prototype or benchmark competing options and recommend one based on observed evidence.
- **Product or preference choices**: Leave decisions that no experiment can settle explicitly for the human to make.
