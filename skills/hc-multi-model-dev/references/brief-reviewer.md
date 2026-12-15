# Read-Only Reviewer & Architecture Challenge Brief Templates

Always run these in a **brand-new, clean, read-only Herdr pane**, and close the pane after collecting results.
*(Universal read-only, severity rubric, independent-judgment, anti-noise, and no-moving-goalposts rules live in the `*-review*` / `codex-arch` Herdr templates; keep the per-task brief minimal.)*

---

## 1. Clean-Room Diff Review Brief (`P0/P1` Only)

```markdown
## Scope to Review
- Target diff: `<git diff command, inline diff, or .diff file path>`
- Frozen contracts: `<path/to/contract>`
- Key invariants (`AGENTS.md`, 3-5 bullets max):
  - <Invariant 1>
  - <Invariant 2>
- Review round: `<Round 1 | Re-review of P0/P1 fixes: ...>`

## Output Format
- Findings only (`P0` blocker / `P1` should fix): `[Severity] path:line — trigger path -> minimal fix`
- If clean, return `APPROVE` with a 1-line list of verified areas.
```

---

## 2. Critical Architecture Challenge Brief (0->1 / Irreversible Contracts Only)

Use only before freezing a major 0->1 architecture or hard-to-change public contract (`codex-arch`):

```markdown
## Draft & Constraints
- Architecture / contract draft: `<concise summary or file path>`
- Key project constraints (`AGENTS.md`):
  - <Constraint 1>
  - <Constraint 2>

## Scope
Answer ONLY the 3 template questions (Fatal Flaws / Over-Engineering / Future Lock-In) concisely; do NOT rewrite the proposal.
```
