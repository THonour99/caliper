# Engineering methods

## 1. Choose a method

Open only the entry that helps resolve a current question. A known solution with a clear check can go straight to implementation. No entry implies another agent or an extra report.

| Question | Reference | Useful result |
|---|---|---|
| Why does this fail? | [Diagnosis](methods/diagnosis.md) | A cause and a check that distinguishes it |
| Who relies on the previous behavior? | [Impact](methods/impact.md) | Affected consumers and compatibility evidence |
| Where should a change live? | [Architecture](methods/architecture.md) | An interface, owner and failure path |
| Can the work overlap? | [Parallel work](methods/parallel-work.md) | Ready inputs, ownership and integration check |
| Which design should we pursue? | [Alternatives](methods/alternatives.md) | A justified synthesis against common criteria |
| Does the candidate introduce a defect? | [Review](methods/review.md) | Concrete findings, coverage and gaps |
| Does the user path work? | [Verification](verification.md) | Fresh evidence for the actual target |
| Did the change improve the metric? | [Optimization](methods/optimization.md) | Comparable results and uncertainty |
| What should another session know? | [Context](context.md) | The minimum relevant facts and next action |

## 2. Combine methods as needed

If an apparent regression comes from the wrong build target, verify selection before proposing code changes. If two independently working components fail together, inspect the shared example and run the combined path before expanding the team. For incomplete or conflicting results see [coordination](collaboration.md).

## 3. Scoped writes

Both implementation templates edit in place by default. `--whitelist` conveys scope in a prompt and labels. When a separate copy is useful, add `--isolate` and exact comma-separated paths relative to the working directory. This requires Git and Python 3.8+. On Windows use `hc-spawn.ps1 -Name fix -Cwd . -Template codex-impl -Isolate -Whitelist 'src/a.c,tests/a.c' -Prompt 'Fix the bounds check'` and `python` for the helper.

```bash
kit="$HOME/.agents/skills/caliper/scripts"
"$kit/hc-spawn.sh" --isolate --whitelist 'src/a.c,tests/a.c' fix "$PWD" codex-impl 'Fix the bounds check'
```

Keep the `CALIPER_SCOPE` path printed on stderr even if dispatch fails. Inspect the pane before retrying. The snapshot lacks Git history and ignored dependencies. Keep build outputs elsewhere. File isolation depends on the worker's host permissions. Direct `hc run` bypasses this workflow.

After the worker exits, set `scope` to the reported path. Pause other writers on these files until `apply` returns. A process with a writable handle can still save after the final conflict check. Review each difference first, for example `git diff --no-index -- src/a.c "$scope/src/a.c"` returns 1 for a difference.

```bash
python3 "$kit/hc-scope.py" check --cwd "$PWD" --scope "$scope"
# After review, repeat validation and publish the listed changes.
python3 "$kit/hc-scope.py" apply --cwd "$PWD" --scope "$scope"
```

Overlap blocks preparation. Unexpected changes in the copy or conflicts in the original block publication. Keep rejected work for inspection. A successful `apply` removes the copy. Use `discard` only when its contents can be deleted. Verify integration against the original.
