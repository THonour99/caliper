# Engineering methods

Open only the section that helps resolve the current question. A known solution with a clear check can go straight to implementation. No method implies another agent or an extra report.

| Question | Section | Useful result |
|---|---|---|
| Why does this fail? | [Diagnosis](#diagnosis) | A cause and a check that distinguishes it |
| Who relies on old behavior? | [Impact](#change-impact) | Affected consumers and compatibility evidence |
| Where should a change live? | [Architecture](#architecture) | An interface, owner and failure path |
| Can the work overlap? | [Parallel work](#parallel-work) | Ready inputs, ownership and integration check |
| Which design should we pick? | [Alternatives](#alternatives-arena) | A justified synthesis against common criteria |
| Does the candidate add a defect? | [Review](#independent-review) | Concrete findings, coverage and gaps |
| Did the change improve a metric? | [Optimization](#measuring-an-improvement) | Comparable results and uncertainty |

## Diagnosis

For an unexplained failure: pin the first observable divergence between expected and actual behavior (input, target, configuration, error) and trace back to the first violated assumption. Pick an observation that distinguishes leading explanations—inspect the native receipt and target program before blaming a wrapper or retrying blindly. When execution is authorized, reproduce on baseline, verify on candidate and exercise the neighboring success path.

## Change impact

For shared behavior, configuration, exported formats or dependencies: follow a representative input through the actual entry point, selected build/packaging target and downstream consumers (including persisted records or wire readers missed by symbol search). Prove compatibility from both producer and reader where available; empty search results alone never prove compatibility.

## Architecture

Before a costly interface, state ownership or deployment choice: state the user outcome and invariant at risk, and first check whether an existing interface, config change or deletion solves it. Trace one normal path and one failure path through each credible option, naming the owner of mutable state, resource lifetime, caller obligations and error visibility. Stop when an implementer has a concrete example and an independent check can verify correctness.

## Parallel work

Use when independent branches save time or uncover distinct risks; keep tightly coupled edits with one owner. Name each branch's input, output and consumer, and settle shared contracts first. Assign shared configs, build directories and hardware devices to one owner at a time; use `git worktree` only when real write contention exists. Merge shared pieces once and test a path crossing the boundary—two isolated passes alone never establish integration.

## Alternatives (Arena)

For consequential uncertainty: give each independent read-only participant the same goal, baseline, examples and criteria (compatibility, latency, operability, migration cost). For an independent proposal, share only the user's original request, necessary background, constraints and criteria, not the lead's existing proposal; include that proposal only when asking the participant to critique it. Separate facts from preferences, test the assumption most likely to reverse the choice, pick the simplest viable foundation and merge compatible strengths while preserving invariants. Never decide by vote or vendor.

## Independent review

Review staged, unstaged and untracked files plus affected callers in a fresh, tool-restricted read-only context. Trace a realistic trigger to an observable impact with file:line evidence. Reserve blocking findings (P0/P1) for demonstrable defects or broken explicit requirements, and explain how to disprove each finding. Keep style and optional cleanup advisory. Default to at most two review rounds unless the user explicitly requests more. The first round finds issues; the second checks whether those issues were fixed and whether the fixes introduced regressions. The lead verifies any issues still unresolved after the second round and lists them at delivery. Approval covers only the inspected scope and never grants release permission.

## Measuring an improvement

Before claiming speed, size, memory or cost gains: define metric, unit, workload and correctness constraints, capture a same-target baseline and find the dominant cost first. Keep cold starts separate from warm runs, report sample count, spread, failures and shifted costs, and revert unsuccessful experiments.
