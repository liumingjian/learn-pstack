---
name: ps-reframe
description: "Read-only pre-design vocabulary & problem-framing tool: when you can only describe what you're building or fixing in everyday words, inspects your files and description, disambiguates candidate problems with discriminating signs, teaches 8-12 ranked expert terms with verified references, borrows framing from 2-3 neighboring fields (including where each analogy breaks), flags unmentioned risks, and rewrites your description in expert language. Never edits files. Use before designing or prompting when you lack the right technical terms; pipe the rewritten description into `ps-sharpen` to craft an execution prompt, or use Matt's `domain-modeling` to formalize project-internal `GLOSSARY.md` terms and ADRs."
---

# Reframe (Expert Vocabulary & Problem Framing)

Teach the user the expert vocabulary for what they are building or diagnosing so they can ask agents precisely. Start from their own files, code, and raw description — not a generic summary. Stay strictly **read-only**: do not edit any files or start implementing a fix.

## 1. Disambiguate Candidate Problems (When Ambiguous)

If the user's description could refer to more than one underlying problem:
- List the 2 or 3 candidate problems it could be, each with **the technical term that names it** and **the observable sign that tells it apart** from the others.
- Pick the most likely candidate (grounded in the files/code if present) and state why, then teach the vocabulary for that primary problem while noting latent secondary risks.

## 2. Teach Ranked Expert Terms (8–12)

Give 8 to 12 expert terms ranked by how much each would change what gets built. For each term, include:
- The term and its meaning in one plain sentence.
- The exact part of the user's code or description it names.
- One concrete real project, paper, RFC, or system that uses the term that way, with a verified link (see Citation Verification below).
- What knowing this term lets the user ask an agent for.

## 3. Borrow from Neighboring Fields (2–3)

Pick 2 or 3 neighboring disciplines that solved the same shape of problem under different names (e.g., databases, version control, distributed systems, compilers, interaction design). For each, state:
- What carries over.
- Where the analogy breaks.
- Which terms come back.

## 4. Flag Unmentioned Concerns & Rewrite

- Name the critical failure modes, invariants, or edge cases the user did not mention but should care about.
- Rewrite the user's description concisely using the new expert terms so it is ready to hand to a coding agent (or pipe into `ps-sharpen`).

## Citation Verification & Offline Fallback

- Open every external URL you plan to cite and confirm the page actually uses the term in that sense. **Cut any citation you cannot confirm** — never invent or guess URLs.
- If web/network access is unavailable in the current session, omit external URLs rather than guessing or looping on blocked fetches, name the canonical project/RFC/book in plain text only when certain, and state in one line that external links were omitted offline.
- Keep prose tight; no padding.
