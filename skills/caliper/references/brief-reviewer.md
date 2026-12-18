# Review and design briefs

Use a fresh, tool-restricted read-only context for independent review. Share the relevant candidate and constraints without the author's verdict.

## Diff review

```markdown
Inspect <baseline and candidate including local changes>. New files to include are <paths>.
Check <user behavior, public contracts, callers and project invariants>.
Return the inspected scope and evidence for each material finding, including path, line, trigger, consequence and smallest correction. Separate optional improvements and any gaps. If rechecking, focus on <previous issues and affected behavior>.
```

See [review](methods/review.md) for severity and stopping criteria. A missing file needed for a decision leaves a gap.

## Architecture or alternatives

```markdown
Decide <specific expensive choice> under <constraints>. Compare against <current approach or example> using <agreed criteria>. Identify the assumption most likely to change the decision, the impact on callers, and how to verify it. Return a recommendation and residual uncertainty.
```

For [alternatives](methods/alternatives.md) give each independent participant the same inputs. The lead compares evidence and checks the combined proposal.
