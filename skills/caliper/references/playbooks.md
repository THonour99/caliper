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

## 3. Optional `caliper-herdr-ui` Live Contract Protocol

When the user runs [caliper-herdr-ui](https://github.com/kovarit/caliper-herdr-ui) in Herdr, the coordinator acts as the **producer** of live task state (zero Git pollution):

1. **Repo onboarding (optional)**: alongside `AGENTS.md`, ask whether to generate `.caliper/pipeline.json` to customize stages for this repository (embedded, web, etc.); omit to keep the default 5 stages.
2. **Task start**: write `<git-dir>/caliper-run.json` (`goal`, `playbook`, `stage`, `p0: 0`, `p1: 0`, `whitelist`, optional `metric`).
3. **Review / optimization updates**: update `stage`, `p0`, `p1`, and `metric` in `<git-dir>/caliper-run.json` as clean-room reviews or hillclimb iterations complete.
4. **Delivery close-out**: delete `<git-dir>/caliper-run.json` once the task is delivered so the cockpit returns cleanly to idle readiness.
