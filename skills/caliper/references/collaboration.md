# Coordinating live work

## Send once

Use the template and working directory verified for this task. For instance, from a Herdr lead in the target repository, after checking the search template exists:

```sh
hc run --bg --name callers --cwd "$PWD" codex-search "Trace callers of parseConfig in the enabled build. Read only. Return paths and gaps. Report with hc send $HC_TERMINAL_ID when done or stuck."
```

Check `first_message.sent`. A sent prompt can still be waiting to start. Inspect uncertain delivery with `hc read callers` before deciding what to do. A blocked dialog needs a decision. Avoid forced input, simulated Enter and automatic replay. A long local brief can use `hc-spawn` or `hc-send` when writes are allowed. A remote worker needs accessible inputs or inline text (`--no-spill` / `-NoSpill`).

## Steer and collect

Keep one dispatcher per pane. While it works, send the delta with `hc send --if working callers "Include plugin callers in the enabled build"`. If the condition fails, check the result first. After a turn ends, use `hc send --wait callers "Check the plugin registry as well"` only for remaining work. The helpers expose `--guide` / `-Guide` and `--wait` / `-Wait` separately. Verify incorporation from the result. A send receipt only shows delivery information.

Do unrelated work, then call `hc wait callers` or `hc wait --children all` once per tool call. On `message`, end the call to receive the report. On `timeout`, reassess progress and wait again in a later call if needed. On `not_started`, inspect the pane. Read the actual answer using the report or `hc read`. Treat child reports as evidence within scope. Retire only your own finished panes after collecting results.

## Adapt and reconcile

- When a requirement changes, identify affected owners, obsolete assumptions and checks. Guide those still working. Preserve useful results and avoid duplicate assignments. Reassign unfinished work only once ownership has moved.
- For partial or blocked work, isolate the missing dependency. Ask the original owner a precise follow-up, use another available capability, or disclose a genuine gap. Continue independent parts. Preserve edits before ending obsolete work.
- Combine compatible results, eliminate duplicates and revisit disagreements against the same version, configuration and observed behavior. Prefer the smallest discriminating check. A vote cannot settle a technical fact. Ask the user only about unresolved choices they own.
- Check every required part against the updated goal. Integrate shared changes once and verify the combined behavior. A missing report leaves that part unverified.
