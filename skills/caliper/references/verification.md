# Acceptance and evidence

Use when a claim depends on actual behavior. For a read-only analysis, limit claims to observed sources and identify what requires execution. A passed review cannot establish runtime behavior.

1. Express the expected outcome at the user's entry point. Determine which target, configuration and inputs exercise it. Reuse project verification instructions and inspect what the command really runs.
2. Check the candidate that will be delivered, including relevant staged, unstaged and new files. For interacting changes test the combination. For a defect, show the same input fails on the baseline and succeeds on the candidate when practical. Avoid resetting the user's working tree to obtain a baseline.
3. Match the evidence to the claim. A simulated transport proves argument routing. A real terminal proves delivery. An agent's work product shows whether guidance was followed. For firmware, distinguish host tests, target compile/link and board behavior. Only run authorized checks.
4. Reuse fresh, inspectable evidence for unchanged parts. Recheck affected claims after changes to code, configuration or acceptance. If the project requires lead-run gates, run them. Record the command, target, outcome, exit code and relevant counts or measurements. Missing tools and skipped checks are `UNVERIFIED` with a reason.

Stop when each required outcome has direct evidence or a clearly identified gap. A failed requirement stays open. Report remaining decisions concisely. Use the [verification brief](brief-verifier.md) for a separate validator when it adds independence or access.
