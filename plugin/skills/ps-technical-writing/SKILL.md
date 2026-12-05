---
name: ps-technical-writing
description: "Layered technical-writing standard for human-facing engineering documentation: Diátaxis mode separation, Google developer style, STE sentence load limits, and Global English clarity. Use when drafting or reviewing READMEs, RFCs, architecture docs, tutorials, how-to guides, reference docs, or commit messages. Defer agent instructions (`AGENTS.md`, `CLAUDE.md`, `SKILL.md`) to `writing-for-agents` and PR body templates to `pr`."
---

# Technical Writing

Write so a tired engineer understands on the first read.

- Cut every word that does no work, and prefer the short, everyday word ("use", not "utilize").
- When a rule makes a sentence worse, fix the sentence another way or leave it alone.
- Write the real symbol, file path, flag, or command name from the repository — never a synonym or vague description of it.
- Do not invent jargon. Use the words a developer would say out loud; define an established pattern name the first time it appears.
- Mix sentence lengths: split a sentence carrying two thoughts, keep a long sentence carrying one.
- Be specific: not "schema changes can cause issues", but "a column rename fails the build".
- Have a view in explanation; keep reference dry.

## 1. Pick One Mode First (Diátaxis)

One document, one mode. Do not mix modes in one file; split into sibling docs and link them. (Skip Diátaxis for commit messages and short PR prose.)

- **Tutorial (learning by doing):** state what the learner will build; every step produces a visible result you describe; keep explanation to one clause plus a link.
- **How-to (steps to a goal):** solve a specific task for a competent reader; action only; allow decision forks; title by the task.
- **Reference (facts for lookup):** describe only — dry, complete, accurate, mirroring the structure of the API/CLI/config described.
- **Explanation (understanding and why):** one bounded topic; cover design decisions, history, constraints, and alternatives. Opinion belongs here and nowhere else.

## 2. Address the Reader Directly (Google Developer Style)

- Address the reader as "you" in the present tense.
- Name who does what; use passive voice only when the actor is unknown or beside the point.
- Write procedures as direct imperative commands. Put the condition or warning **before** the instruction, and put the common case first.
- Cut buzzwords, figurative language, "please", and dismissive words ("simply", "easy", "quickly") in procedures.
- Do not pre-announce, and do not start consecutive sentences with the same phrase.
- Make link text state where the link goes.
- Write headings in sentence case that carry the section's point. One `h1` per page; no skipped heading levels.
- Use numbered lists for sequences, bullets for everything else. Introduce each list with a complete sentence and keep items parallel.
- Put code/flags/paths in code font and UI labels in bold. Use serial commas. Drop "etc.".

## 3. Load One Statement at a Time (STE)

- One instruction per sentence; one thought per sentence everywhere else.
- Split instructions longer than ~20 words and other sentences longer than ~25 words.
- Keep articles ("the", "a").
- Give each word one meaning, and use one verb per action across the document.
- Avoid unnecessary `-ing` forms in procedures.

## 4. Leave No Sentence Open to Two Readings (Global English)

- Place "only" and "not" directly next to the word they modify.
- Break up long noun strings.
- Make every "it", "they", and "this" point to one obvious noun; never use "this" or "which" to refer to an entire prior clause.
- Do not drop verbs or structural words like "that".
- Repeat the article in a series when it prevents misreading; make clear what "and" or "or" joins.
- Prefer periods over semicolons or em dashes; avoid slashes and "(s)"; make parenthetical text a full grammatical unit.
- Call each concept by one name everywhere; skip idioms, Latin abbreviations, and metaphors.

## 5. Voice, Prose Hygiene & Repo Grounding

- Apply `ps-unslop` if available; otherwise strip AI tells yourself (no AI hype vocabulary, no em dashes, no decorative emojis, no chatbot openers/closers, no restating bold labels, no filler or stacked hedges).
- Match the repository's existing code indentation style. Verify every path, default, flag, and count against the live source before writing; for generated counts or trees, include the regenerating command.
- Keep commit messages and PR prose brief enough to read in under a minute; link long CI/agent logs, SHA lists, and raw metric tables instead of pasting them inline.
- Product UI copy follows product copy guidelines, not this skill.
