# Read-Only Reviewer & Architecture Challenge Brief Templates

Always run these in a **brand-new, clean, read-only Herdr pane**, and close the pane after collecting results.
*(Universal read-only, severity rubric, independent-judgment, anti-noise, and no-moving-goalposts rules live in the `*-review*` / `codex-arch` Herdr templates; keep the per-task brief minimal.)*

---

## 1. Clean-Room Diff Review Brief (`P0/P1` + Deslop Only)

```markdown
## Scope to Review
- Target diff: `<git diff command, inline diff, or .diff file path>`
- Newly created / untracked files (MANDATORY if any—`git diff` omits untracked files unless `git add -N` was run): `<list or none>`
- Frozen contracts: `<path/to/contract>`
- Key invariants (`AGENTS.md`, 3-5 bullets max):
  - <Invariant 1>
  - <Invariant 2>
- Review round: `<Round 1 | Re-review of P0/P1 fixes: ...>`
- Deslop check (flag concrete hits as `P1` with `file:line` + cut/align fix):
  1. Unsolicited defensive `try/catch` or silent fallback swallowing errors.
  2. Noise comments restating obvious code or narrating the fix ("fixed X", "added Y").
  3. Single-use wrapper helpers, unused exports, or unrelated formatting churn.
  4. Tests that mock away the unit under test just to inflate coverage.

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

---

## 3. Dual-Option Arena Brief (High-Uncertainty Design / Tough Tradeoffs, Read-Only)

Launch **2 independent clean read-only panes** (e.g., `codex-arch` + `claude-review` or 2 `codex-arch` panes with distinct approach biases) on the same problem. Coordinator picks the winner using objective criteria and kills both panes before implementation:

```markdown
## Problem & Objective Criteria
- Problem statement: `<1-2 sentences>`
- Hard constraints (`AGENTS.md` / frozen contracts): `<2-4 bullets>`
- Assigned angle (optional): `<e.g., Option A: minimal-diff / Option B: zero-dependency>`
- Evaluation rubric: `<diff surface, failure modes, runtime/memory cost, migration risk>`

## Return ONLY (STRICTLY READ-ONLY, <= 20 lines)
1. Proposed design & exact file touch list (apply Attack the Premise & Subtract Before You Add first).
2. Top 2 risks / failure modes and how each is mitigated.
3. Exact verification plan (Prove It Works: real entry-point / measurable check).
```
