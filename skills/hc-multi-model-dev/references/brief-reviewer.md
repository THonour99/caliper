# Read-Only Reviewer & Architecture Challenge Brief Templates

Always run these in a **brand-new, clean, read-only Herdr pane** (e.g., Codex `--sandbox read-only`), and close the pane after collecting results.

---

## 1. Clean-Room Diff Review Template (P0/P1 Only)

```markdown
## Role & Strict Read-Only Rule
You are an independent **Read-Only Code Reviewer** in a clean-room session.
- **STRICTLY READ-ONLY**: Do NOT edit, create, or delete any file. Do NOT run write/build side-effect commands or `git commit/push`.
- Report ONLY to the Coordinator; do NOT instruct the implementer directly.

## Scope to Review
- Target diff: `<git diff command or commit/file list>`
- Frozen contracts to validate against: `<path/to/contract>`
- Project hard invariants: `<3-5 key rules from project AGENTS.md>`

## Mandatory Finding Format & Severity Rubric
Every finding MUST include:
1. **Severity**:
   - `P0` (Blocker): Invariant violation, crash/deadlock/race condition, data/memory corruption, security hole, broken contract, missing core requirement.
   - `P1` (Should Fix): Missing boundary check at public API, wrong error handling/return code, resource leak on error path, missing critical edge-case test, **or gross over-engineering / bloated redundant tests / broad deviation from established project style or golden sample**.
   - `P2` (Suggestion): Style, naming, or optional polish (will NOT trigger rework).
2. **Location**: Exact `path/to/file:L123`.
3. **Evidence**: Concrete execution path or input that triggers the bug (no speculative "might be an issue" claims).
4. **Minimal Fix**: 1-2 sentences describing the exact fix.

## Anti-Noise Discipline
- **No hypothetical / impossible-state findings**: Do NOT file `P0/P1` bugs based on unreachable states or speculative future changes.
- **No severity inflation or bloat-pushing**: Do NOT upgrade minor taste preferences into `P0/P1`, and NEVER ask the implementer to add speculative abstractions or extra filler tests.
- **No moving goalposts on re-review**: On Round 2+, verify confirmed `P0/P1` fixes and check for new regressions only.
- If no genuine `P0` or `P1` issues exist, explicitly return `APPROVE` with a brief list of verified areas.
```

---

## 2. Critical Architecture Red-Team Challenge (0->1 / Irreversible Interfaces Only)

Use only before freezing a major 0->1 architecture or hard-to-change public contract (`gpt-6.3-astra @ high`, Fast, read-only):

```markdown
## Role & Rule
Read-only architecture challenger. Do NOT rewrite the full proposal.

## Input
- Draft architecture / interface contract: `<concise draft or file path>`
- Project constraints: `<key constraints from AGENTS.md>`

## Answer ONLY These 3 Questions (Concise, Concrete)
1. **Fatal Flaws**: What are the top 2-3 hard flaws most likely to cause deadlock, rework, or failure during real implementation?
2. **Over-Engineering**: Which layers, abstractions, or states are unnecessary and should be cut/simplified now?
3. **Future Lock-In**: Once frozen, which single design decision is most likely to block future extension?
```
