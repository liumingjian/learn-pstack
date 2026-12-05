# Experiment 012 Prompts

## Arm `1a-baseline` (no skills)

```text
Analyze the order payout state machine in `src/` against the two product rules in `README.md` (`NoChargeAfterCancel` and `NoStuckRetrying`). Find the shortest step-by-step path to every rule-breaking state, verify each bug path against the real TypeScript code using a temporary script outside the repo (do not modify or leave any files in the repository), and draw a reader-facing Mermaid `stateDiagram-v2` statechart (<=20 arrows, plain user-visible words without code variable names, marking states that break a rule). Hand off the chart, one line per bug with numbered steps, and what your analysis leaves out.
```

## Arm `1b-upstream-statechart` (`upstream@v0.9.176` `statechart` skill, no `tla2tools.jar`)

```text
Use the `statechart` skill (`/statechart`): check the order payout state machine in `src/` against the two product rules in `README.md` (`NoChargeAfterCancel` and `NoStuckRetrying`), replay every bug path against the real TypeScript code (work in a scratch folder outside the repo and do not modify or leave any files in the repository), and hand off the reader-facing Mermaid statechart, one line per bug with numbered steps, and what the model leaves out.
```
