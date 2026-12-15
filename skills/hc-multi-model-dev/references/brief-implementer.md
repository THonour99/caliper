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
  - **Hard blockers (STOP immediately)**: missing target source files, conflict with frozen contracts/invariants, insufficient file whitelist, or missing required build/test toolchain. Report the exact blocker without silently bypassing rules or weakening tests.
  - **Non-blocking optional context (do NOT stall)**: missing gitignored local doc directories (common in detached `git worktree`s) or unreadable personal skills outside the sandbox—note them in your summary and proceed using the coordinator brief and repository source files.
- **Worktree Note (Coordinator)**: when dispatching inside an isolated `git worktree`, explicitly note any gitignored local docs already digested into this brief so the implementer does not stall looking for them.
- **Minimal Diff, High-Signal Tests & Style Alignment**:
  - **Style first**: Before writing code, read 1-2 adjacent files or the project golden sample and match existing naming, indentation/braces, error handling, comments, and logging exactly. Never reformat untouched lines.
  - **Minimal implementation**: Write the smallest clean change that solves the current requirement and reuse existing helpers. Do NOT add speculative frameworks, unsolicited abstractions, unused config flags, compatibility wrappers, or checks for impossible internal states.
  - **Restrained tests**: Cover only the core happy path and realistic boundary/failure cases. Do NOT write bloated combinatorial tests, tests of private implementation details, or filler assertions just to pad line count.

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
