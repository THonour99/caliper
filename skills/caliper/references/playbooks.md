# Task Playbooks & Engineering Principles

On-demand coordinator reference for routing tasks by type and steering agents with named engineering principles. Load this when planning non-trivial work; keep `SKILL.md` minimal.

---

## 1. Task-Type Playbook Router

Pick the matching playbook before spawning panes; skip unnecessary stages for 1-2 line trivial fixes.

| Task Type | Fixed Stage Pipeline | Key Gate / Exit Rule |
|---|---|---|
| **Bug Fix** | `codex-search` root-cause diagnosis -> write failing reproduction test -> `codex-impl` minimal fix -> clean-room review -> live gate | Root cause proved with `file:line`; reproduction fails before fix and passes after. |
| **Refactor / Cleanup** | `codex-search` blast-radius pre-check -> **Subtract Before You Add** (delete dead code/wrappers first) -> `codex-impl` behavior-preserving refactor -> clean-room review + Deslop -> live gate | Zero unintended behavior change; net diff complexity decreases or stays bounded. |
| **Perf / Size / Resource Optimization** | Lock single objective metric & measurement methodology -> profile/locate bottleneck -> **Single-Variable Hillclimb** (1 change per run; revert immediately if no gain) -> clean-room review -> live before/after baseline | Same-methodology before/after numbers + explicit variance/limitation notes. |
| **0->1 Feature / Irreversible Contract** | **Attack the Premise** -> `codex-arch` 1-round 3-question challenge -> freeze contract & whitelist -> parallel/scoped `codex-impl` -> clean-room review + Deslop -> live gate + doc sync | Contract frozen before code; real entry-point / end-to-end verification passed. |
| **High-Uncertainty Design (Arena)** | Launch 2 clean read-only panes (`Arena Brief` in `brief-reviewer.md`, optionally cross-vendor) -> compare proposals on objective criteria -> pick winner & kill both panes -> implement winner | Winner chosen by concrete tradeoff table (diff surface, risk, measured metric), not intuition. |

---

## 2. Named Engineering Principles (Callable Mid-Task)

Both the coordinator and the user can invoke these by name to steer or correct an approach immediately:

1. **Attack the Premise（先审前提）**
   Before writing code, verify the problem statement itself: does a zero-code, config-only, or deletion-based fix solve the root need without adding new complexity?
2. **Subtract Before You Add（先减后加）**
   Before introducing a new abstraction, flag, or wrapper, check whether an obsolete branch, compatibility shim, or duplicate layer can be deleted or merged first.
3. **Prove It Works（端到端实证）**
   A green compiler or mocked unit test is not proof. Exercise the real entry point (CLI invocation, integration test, or target hardware path) whenever practical; otherwise explicitly mark what remains `UNVERIFIED`.
4. **Single-Variable Hillclimb（单变量爬山）**
   For optimization or tuning tasks, lock one objective metric, change one variable per iteration, keep only measurable wins, and revert regressions immediately.

---

## 3. Optional Herdr summary

The coordinator alone may publish a short report when the installed `.kit-config` has `INSTALL_HERDR_UI=1`, the task permits writes and the current terminal has `HC_TERMINAL_ID`. Skip on read-only tasks. Skip reporting if Git, Python 3.8+ or UI support is missing. Keep secrets and raw logs out of the report.

Run `python ~/.agents/skills/caliper/scripts/hc-report.py` from the worktree (use `python3` on Unix). Use the same unique `--run-id` for one task, including when the terminal serves several tasks in sequence.

- At task start publish `--run-id <id> --goal "<short goal>" --stage "<current stage>"`. Publish a new full snapshot at meaningful changes. Omitted fields are cleared.
- After independent review, include `--review <verdict> <p0-count> <p1-count>` only if reported by the reviewer. For each fresh check include `--gate "<name>" <exit-code> "<command and short result>"`. Use `"?"` with the reason for an unverified check. A changed worktree needs fresh evidence.
- At delivery publish the final summary. The view expires reports after 30 minutes. Use `--run-id <id> --clear` to retire a cancelled task. Keep the authoritative review and test results in the normal delivery.

## 4. Scoped writes

Both implementation templates normally edit the supplied working directory. An optional `--whitelist` adds a file list to the task and labels. Use `hc send --if working` to guide a live turn, `hc send --wait` for a new turn and `hc wait --children all` to collect parallel workers. Use one dispatcher per pane. In hc 0.1.23 a `done` pane rejects `--if idle` and there is no `--if done`, so a second sender can race a new dispatch. Inspect the native reason on early return. Never poll or resend automatically.

Only request a separate copy when needed. Pass `--isolate` and comma-separated paths relative to the working directory. This requires Git and Python 3.8+. On Windows use `hc-spawn.ps1 -Name fix -Cwd . -Template codex-impl -Isolate -Whitelist 'src/a.c,tests/a.c' -Prompt 'Fix the bounds check'` and `python` for the helper.

```bash
kit="$HOME/.agents/skills/caliper/scripts"
"$kit/hc-spawn.sh" --isolate --whitelist 'src/a.c,tests/a.c' fix "$PWD" codex-impl 'Fix the bounds check'
```

Keep the `CALIPER_SCOPE` path printed on stderr even when dispatch fails. Inspect the pane before retrying. A worker edits a snapshot of this directory without Git history or ignored dependencies. Keep build products outside the copy. Never grant the worker write access to the original, the coordinator metadata or another worker's directory. Raw `hc run` bypasses this workflow.

After the worker exits, set `scope` to the printed absolute path and run the following commands from the original directory. Pause editors, formatters and other writers on the listed files until `apply` returns. A process holding a writable handle can still save after the final conflict check. Review the listed files against the originals before applying. For example, `git diff --no-index -- src/a.c "$scope/src/a.c"` returns 1 when the files differ.

```bash
python3 "$kit/hc-scope.py" check --cwd "$PWD" --scope "$scope"
# After review, repeat validation and publish the listed changes.
python3 "$kit/hc-scope.py" apply --cwd "$PWD" --scope "$scope"
```

An overlap blocks preparation. Unexpected changes in the copy or conflicts in the original block publication. Keep rejected work for inspection. Successful `apply` removes the copy. Use `discard` in place of `apply` only when all work in the copy can be deleted. Run integration checks against the original after all workers finish.
