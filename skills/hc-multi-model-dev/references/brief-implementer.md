# Implementer Task Brief Template

Use this template when assigning scoped implementation or rework in a Herdr pane via `hc`:

```markdown
## Role & Constraints
You are the Implementation Engineer.
- Follow the frozen interface contracts and project `AGENTS.md` invariants strictly.
- **File Whitelist** (ONLY modify/create these files):
  - `<path/to/file1>`
  - `<path/to/file2>`
  - `<path/to/test_file>`
- **Hard Prohibitions**:
  - Do NOT modify frozen interfaces/contracts without coordinator approval.
  - Do NOT modify files outside the whitelist or governance docs (`AGENTS.md`, etc.).
  - Do NOT run `git commit` or `git push`.
  - Do NOT spawn sub-agents or delegate further work.
- **Stop-on-Blocker Discipline**:
  - If you hit an environment error, missing dependency, or conflict with frozen contracts/invariants, **STOP and report the exact blocker**—do NOT silently work around rules or weaken tests.
- **Anti-Over-Defensiveness**:
  - Validate inputs at public boundaries and handle real failure modes cleanly.
  - Do NOT add speculative checks for impossible internal states, unused fallback layers, or over-abstracted helpers that deviate from project conventions.

## Objective
<Concise 2-4 sentence description of what to build/fix and why.>

## Reference Baseline & Project Constraints
- Reference pattern / golden sample to follow: `<path/to/sample>`
- Key domain invariants from project `AGENTS.md`:
  - <Constraint 1>
  - <Constraint 2>

## Verification Commands (from project `AGENTS.md`)
1. Build: `<build command>` -> report exit code, errors, and new warnings.
2. Tests: `<test command>` -> report exact pass/fail counts and any skipped cases.
3. Extra project gates (if any): `<lint / static check command>`.

## Required Return Summary
- Files modified/created (brief summary)
- Actual verification output (exit codes, pass/fail counts; explicitly mark anything not run as `UNVERIFIED`)
- Out-of-scope issues noticed (report only; do not fix outside whitelist)
```
