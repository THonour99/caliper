# Acceptance, evidence and lessons

Use whenever a claim depends on actual behavior. For a read-only analysis, limit claims to observed sources and state what still requires execution. A passed code review never establishes runtime behavior.

## Verify the integrated candidate

1. Express the expected outcome at the user's entry point. Confirm which target, configuration and inputs actually exercise it, and inspect what the project's verification command really runs.
2. Check the exact candidate to be delivered, including staged, unstaged and untracked files. For interacting changes, test the combination. For a bug fix, demonstrate failure on baseline and pass on candidate when practical without resetting the user's working tree.
3. Match evidence to the claim: a mocked check proves argument routing, a real terminal proves delivery, and an agent's output proves whether guidance took effect. For firmware, report host tests, target compile/link and on-board/HIL behavior separately. Run only authorized checks.
4. Reuse fresh evidence for unchanged parts; recheck everything affected by later edits. Report the command, target, raw exit code, key counts/measurements and any `UNVERIFIED` items with reasons.

## Capture lessons from rework

When rework, a missed edge case or a cross-model disagreement exposes a recurring trap, convert it into durable protection instead of leaving it in chat history:
- Prefer adding the smallest regression test that would have caught the defect.
- If it is a project-specific constraint or build/hardware rule, propose a one-line invariant for the project's `AGENTS.md` (with user approval).
- Never modify global Caliper rules without explicit authorization.

Stop when every required outcome has direct evidence or a clearly identified gap. Use the [verification brief](briefs.md#independent-verification) when a separate validator adds independence or environment access.
