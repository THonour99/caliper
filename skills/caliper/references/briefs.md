# Context and task briefs

Start from the actual checkout and enabled build. Check applicable project instructions, a nearby implementation, manifests, CI and the real entry point. Discover relevant project or host skills and confirm the chosen worker can read the same revision and run the required tools. Keep credentials and unrelated history out.

A one-sentence prompt is enough when it stands alone. For complex work include only the lines that clarify the job: goal, starting point, ownership/dependencies, constraints, acceptance evidence and what to return.

## Diagnosis (read-only)

```markdown
Trace <observed symptom> on <target, revision, configuration>. Evidence available: <minimal repro or log excerpt>.
Identify the first divergence and competing explanations. Return confirmed facts with file:line, uncertainties and the smallest check that distinguishes the causes. No edits or execution with side effects.
```

## Impact analysis (read-only)

```markdown
Changing <shared behavior> affects <known consumer>. Trace other enabled callers, build/packaging selection and downstream data readers within <authorized scope>.
Return each affected consumer with file:line, compatibility constraint, required check and any consumer you could not inspect. No edits.
```

## Implementation or rework

```markdown
## Outcome
<observable change, user path and acceptance example>
## Starting point
<checkout/worktree, target, local changes to preserve, relevant project skill or command>
## Ownership and dependencies
<owned behavior, frozen contract/example, inputs pending and their owner, optional file scope>
## Evidence
<focused check, project gate or measurable baseline, execution limits>
## Return
<completed/partial/blocked, changed paths, fresh commands + exit codes, remaining blockers>
```

For follow-up guidance, state the changed assumption and affected acceptance example; leave unrelated work intact.

## Diff review (fresh read-only context)

Share the candidate and constraints **without** the author's verdict.

```markdown
Inspect <baseline and candidate including staged, unstaged and untracked files: paths>.
Check <user behavior, public contracts, callers and project invariants>.
Return inspected scope and evidence for each material P0/P1 finding (path, line, trigger, consequence, smallest fix). Keep advisory notes separate and state any coverage gaps.
```

## Architecture or alternatives (read-only)

```markdown
Decide <specific expensive choice> under <constraints>. Compare against <current approach or example> using <agreed criteria>.
Identify the assumption most likely to reverse the decision, caller impact and how to verify it. Return a recommendation and residual uncertainty.
```

For parallel alternatives, give each participant identical inputs and compare against common criteria. When asking for an independent proposal, give only the user's original request, necessary background, constraints and criteria, without the lead's existing proposal. Include that proposal only when asking the participant to critique it.

## Independent verification

```markdown
Verify <user-visible behavior> on <candidate revision plus local changes, configuration and target>.
Exercise <real entry point> with <inputs> against <expected result or baseline>.
Allowed operations: <commands, test data and permitted side effects>. Leave source and assertions unchanged.
Report what ran, observed output, raw exit code, counts, discrepancies and any UNVERIFIED claims with reasons.
```

## Handoff

```markdown
## Session Handoff (<timestamp>)
- Repo / Branch / HEAD: `<path>` | `<branch>` @ `<sha>`
- Working Tree: <concise `git status --short` summary>
- Goal & Constraints: <current user goal and invariants still in force>
- Completed (Verified): <changes + commands/targets/outcomes>
- Open / UNVERIFIED / Blockers: <remaining gaps and questions>
- Active hc Panes & Ownership: <pane address(name:status) and owned scope>
- Next Single Action: <exact next step and evidence that completes it>
```

The next lead verifies the branch, dirty files, live pane ownership and changed assumptions before continuing, and never starts a duplicate writer.
