# Implementer Task Brief Template

Use this template when dispatching scoped implementation, rework, or whitelisted doc updates via `hc`.
*(Universal rules—whitelist isolation, no sub-agents/git commit, style alignment, anti-bloat, and Stop-on-Blocker—live in the `codex-impl*` Herdr template; do NOT repeat them here.)*

```markdown
## Objective & Done Criteria
<2-3 sentences: what to build/fix/update, why, and the exact "done when" condition.>

## File Whitelist (ONLY modify/create these files)
- `<path/to/file1>`
- `<path/to/file2>`
- `<path/to/test_or_doc_file>`

## Task-Specific Constraints & Baseline
- Frozen contract(s): `<path/to/contract>`
- Style / golden sample reference: `<path/to/sample>`
- Domain invariants (from `AGENTS.md`, 2-4 bullets max):
  - <Constraint 1>
  - <Constraint 2>
- Bug-fix / optimization gate (include only when applicable):
  - Bug fix: add or run a failing reproduction/regression test proving the root cause before claiming fixed.
  - Perf/resource optimization: report same-methodology before/after metrics and explain any anomalous variance.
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
