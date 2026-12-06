---
name: ps-unslop
description: "Cut AI writing tells and filler from human-facing prose (docs, RFCs, READMEs, architecture notes, blog posts, emails, explanations, replies). Use when polishing prose or when asked to unslop text. Do not use for source-code diffs (use `ps-deslop`) or agent-instruction files like `AGENTS.md`, `CLAUDE.md`, or `SKILL.md` (use `writing-for-agents`)."
---

# Unslop (Prose Hygiene)

Edit human-facing prose to remove AI writing tells. Scan for the patterns below, then rewrite while preserving factual meaning and intended tone.

## Word Choice & Substance

- **No AI vocabulary:** cut *additionally, crucial, delve, enhance, foster, landscape, pivotal, showcase, testament, underscore, vibrant*.
- **Plain verbs and copulas:** say "is" or "has" instead of "serves as", "stands as", "boasts", "features"; say "use" instead of "utilize" or "leverage".
- **No abstract metaphor nouns:** replace *substrate, wedge, vector, nexus, primitive, harness, surface, scaffolding, paradigm, ratchet, north star, flywheel* with the concrete engineering word.
- **Literal over mannered prose:** avoid metaphors, aphorisms, personified code, and figurative verbs when a literal phrase works.
- **Say what it does, not how it feels:** name the mechanism or number. Cut any sentence that could appear unchanged in another project's docs.
- **One name per thing:** repeat the real term instead of cycling through synonyms.
- **Cut adverbs and filler:** replace weak adverb + verb with a stronger verb or a number. Turn "in order to" into "to"; delete "it is important to note that".
- **No vague attributions:** replace "experts believe" or "teams often find" with a named source, or delete the claim.
- **At most one hedge:** use "may" at most once; drop stacked hedges ("may potentially somewhat").

## Sentence & Rhetoric Patterns

- **One idea per sentence:** split any sentence the reader has to reread.
- **Active voice:** name the actor unless it is unknown or beside the point.
- **Write whole sentences:** keep articles and verbs; spell out arrows and cryptic abbreviations in prose.
- **No trailing `-ing` fluff:** cut participial tails that add no fact ("...ensuring seamless consistency", "...highlighting the robustness").
- **No negative parallelisms:** cut "not just X, but Y" and state the point directly.
- **No forced rule of three:** list the real count of items, not padded triads.
- **No false ranges:** cut "from X to Y" unless X and Y sit on an actual scale.

## Formatting & Conversational Tells

- **No em dashes, en dashes, or dash-like hyphens** (and no parenthetical swaps in their place); use a period or a comma.
- **Colons introduce lists or examples only**, never mid-sentence connectors.
- **Sentence case headings** and **straight quotes** (`"`, `'`).
- **No decorative emojis** and **no bolding every proper noun or acronym**.
- **No restating bold labels:** cut `**Performance:** Performance improved...` (a bold lead-in ending in a period that adds new detail is fine).
- **No chatbot wrappers:** cut praise/agreement openers ("Great question!"), generic conclusions ("paves the way for future innovation"), and sign-offs ("I hope this helps!", "Let me know if...").
