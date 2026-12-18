# Independent verification

Use when another environment, tool or independent observation adds evidence. A lead can perform the same check locally.

```markdown
Verify <user-visible behavior> on <candidate revision plus relevant local changes, configuration and target>.
Exercise <real entry point> with <inputs> and compare against <expected result from the requirement or known baseline>.
Allowed operations and resources are <commands, test data and permitted side effects>. Leave source and assertions unchanged.
Report what ran, what it observed, the exit status, and any discrepancies. Distinguish simulated dependencies, actual integration and unavailable targets. Identify remaining UNVERIFIED claims and why.
```

For example, to check a follow-up, verify both that a live receiver processed the extra requirement and that a later turn still runs. A successful send alone cannot prove either outcome. See [verification](verification.md).
