# Parallel work

Use when independent results save time or uncover different risks. Keep tightly coupled edits with one owner if coordination would dominate.

- For each branch name its input, output and consumer. Start branches with ready inputs. A different filename does not make an unresolved API dependency independent.
- Agree on a minimal shared example first. Assign shared configuration, generated outputs, build directories and devices to one owner at a time. Use separate copies only when required by actual contention.
- For independent coverage, collect every required area. For competing proposals use [alternatives](alternatives.md). If a worker drops out, reuse its verified result and redistribute only the uncovered portion.

Stop parallel work when the lead has the needed inputs. Merge the shared pieces once and exercise a path crossing the boundary. Two isolated passes alone cannot establish integration.
