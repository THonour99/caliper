# Implementer Task Brief Template

Use this template when dispatching scoped implementation, rework, or whitelisted doc updates via `hc`.
The `codex-impl*` templates cover project rules and verification. Omit the file list when the objective defines the scope. For parallel work, identify which files each worker owns.

```markdown
## Objective & Done Criteria
<2-3 sentences: what to build/fix/update, why, and the exact "done when" condition.>

## Optional File Whitelist (when supplied, edit only these files)
- `<path/to/file1>`
- `<path/to/file2>`
- `<path/to/test_or_doc_file>`

## Task-Specific Constraints & Baseline
- Frozen contract(s): `<path/to/contract>`
- Style / golden sample reference: `<path/to/sample>`
- Domain invariants (from `AGENTS.md`, 2-4 bullets max):
  - <Constraint 1>
  - <Constraint 2>
- Task-type gate (include only when applicable):
  - Bug fix: add or run a failing reproduction/regression test proving the root cause before claiming fixed.
  - Refactor / feature: apply **Subtract Before You Add** (remove dead branches/redundant wrappers before adding new layers); avoid AI slop (no silent fallback `try/catch`, no fix-narration comments, no single-use wrappers).
  - Perf/resource optimization: lock one objective metric and use **Single-Variable Hillclimb** (change one variable per run, revert if no measurable gain); report same-methodology before/after metrics and explain any anomalous variance.
  - End-to-end proof (**Prove It Works**): exercise the real entry point/CLI/integration path when practical; mark any unexecuted check `UNVERIFIED`.
- Worktree note (if applicable): `<list gitignored local docs already digested above>`

## Verification Commands
1. Build: `<build command>`
2. Tests: `<test command>`
3. Extra gate (optional): `<lint / static check>`

## Return Format (Concise, Decision-Ready Only)
- Modified files + brief diff summary (or root cause for fixes)
- Raw verification exit codes & pass/fail counts (mark skipped checks `UNVERIFIED`)
- Hard blockers / partial-completion gaps / out-of-scope observations (if any)
```
