# Measuring an improvement

Use when claiming a change in time, cost, memory or another measurable outcome. Skip performance claims if no relevant baseline exists.

Define the observable metric, unit, workload and correctness constraints. Capture a baseline on the same target and settings. Locate the dominant cost before tuning. Prefer one variable per comparison when this clarifies causality. For coupled changes measure the combination and limit attribution accordingly.

Alternate runs under comparable load. Keep cold starts separate from warm runs. Include sample count, spread, failures and side effects. Check for time or memory shifted to another component. Stop when the improvement survives normal variance and preserves required behavior, or state why the effect remains uncertain. Revert only your own unsuccessful experiments.
