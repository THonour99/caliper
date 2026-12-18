<div align="center">

<a href="#on-the-back-of-the-caliper"><img src="docs/assets/wordmark.svg" width="224" height="60" alt="Caliper"></a>

**Collaborate when needed. Ship with evidence.**

A lightweight toolkit for multi-model software development in Herdr.<br>
Start with one coordinator. Bring in other panes to investigate, implement, review or verify a change.

[![CI](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml/badge.svg)](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml) [![Release](https://img.shields.io/github/v/release/kovarit/caliper?label=release&color=168673)](https://github.com/kovarit/caliper/releases) [![MIT](https://img.shields.io/badge/license-MIT-486575)](LICENSE)

[简体中文](README.md) · **English**

[Quick start](#quick-start) · [Features](#features) · [Roles](#how-it-works) · [Sidebar](#collaboration-sidebar) · [Handbook in Chinese](docs/USAGE.md)

</div>

![Illustrative workflow. A and B share a send function. A reviewer flags a risk to B, the engineer limits retries to A, and the verifier counts requests from each module.](docs/assets/retry.en.svg)

**Why test B?** You asked for one retry when A times out. Putting that retry in the shared send function could make B send a duplicate request. In this example, force the first request from each module to time out. The acceptance criteria are easy to check. **A sends twice. B sends once.**

## Features

Herdr runs terminals, delivers messages, tracks status and waits for results. Caliper gives the coordinator [instructions](skills/caliper/SKILL.md), [role templates](herdr-templates/) and [helper scripts](scripts/) to follow project rules, divide the work and report what changed, what was checked and what remains uncertain.

| When you need to… | The coordinator can… |
|---|---|
| Fix a typo | Make the edit directly and follow the project's checks. |
| Change a shared interface | Ask one pane to trace callers and another to check compatibility independently. |
| Add a constraint mid-task | Tell the active engineer that B must never retry and add B's request count to the acceptance criteria. |
| Edit two modules in parallel | Assign files to each worker and create isolated copies when needed. |
| Resolve conflicting answers | Find and run the smallest test that distinguishes the two predictions. |
| Switch coordinators mid-task | Capture Git state and the active child panes that can be linked to the task. |

## Quick start

Install **Herdr Core, `hc` and Codex CLI**. On Windows, Git for Windows provides the required `sh.exe`. Bash dispatch helpers use Python 3. [Prerequisites](docs/USAGE.md#1-环境准备)

### 1. Install

Choose **`gpt-only`** if you use Codex alone. Other [profiles](docs/USAGE.md#22-选择能力) support Gemini through Antigravity, with optional Claude Code or Grok review.

**Windows · PowerShell**

```powershell
irm https://raw.githubusercontent.com/kovarit/caliper/main/install.ps1 | iex
```

**macOS / Linux · Bash**

```bash
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/main/install.sh | bash
```

These commands download and run the installer from `main`. To use a local checkout, run [`.\install.ps1`](install.ps1) or [`./install.sh`](install.sh) from the repository root.

### 2. Start the coordinator

Open a fresh Herdr terminal in your project. Run `hc templates` and look for `codex-search`. Then start Codex with the coordinator's pane ID preserved.

```bash
codex --no-daemon
```

For an Antigravity coordinator, run `agy` instead. You can keep your existing `AGENTS.md`.

### 3. Try a read-only task

Send this to the coordinator.

```text
Use codex-search to inspect this repository read-only. Which checks must I run
before committing? Cite each command and its source file. Flag any missing
instructions. Leave files untouched and do not run tests.
```

**What to expect** — A research pane opens. The coordinator returns commands and source locations or reports that it found no explicit rules. Check one answer against the cited file. This exercise covers only the research workflow. [Full installation checks](docs/USAGE.md#3-验证安装与首次协作)

## How it works

```mermaid
flowchart TD
    A[Coordinator reads project rules and task] --> B{Need help?}
    B -->|Self-contained| C[Handle directly]
    B -->|Parallel work or another perspective| D[Choose roles and share constraints]
    C --> E{Acceptance criteria met?}
    D --> E
    E -->|Investigate or revise| B
    E -->|Yes| F[Deliver changes and evidence]
    E -->|Blocked| G[Report gaps and reasons]
```

Pick only the roles the task needs. For the retry example, each role answers a different question.

| Role | Question | Deliverable |
|---|---|---|
| [Researcher](roles/researcher.md) | Who calls the send function? | Call sites and affected modules |
| [Architect](roles/architect.md) | Where should retries live? | Design options and compatibility constraints |
| [Engineer](roles/engineer.md) | How can we limit retries to A? | Patch and focused tests |
| [Reviewer](roles/reviewer.md) | Could any other path cause B to retry? | Trigger conditions and code references |
| [Verifier](roles/verifier.md) | How many requests did each module send? | Reproduction steps, observed counts and coverage gaps |

> Workers edit in place by default. `--whitelist` communicates scope. Pair it with `--isolate` to create a copy. `codex-verify` can write authorized build and temporary files. Choose a read-only template for strictly read-only work. [Working directories and handoffs](docs/USAGE.md#工作目录与交接)

## Collaboration sidebar

The Herdr App sidebar shows the task, assignments, blocked panes and latest verification report. Select a pane to jump to its terminal. `done` means the turn ended. Check the commands, output and exit codes to see what passed.

![Herdr App showing a pagination task on the left and team panes and the latest report on the right](docs/assets/herdr.png)

<sub>Herdr App screenshot with sample task and test data. The sidebar is off by default. Terminal collaboration works independently. [Enable the sidebar and report results](docs/USAGE.md#9-herdr-只读协作摘要)</sub>

## Engineering evidence

Caliper once included a pane from another project in a handoff. The fix depends on whether the coordinator ID is available.

<details>
<summary><b>Reproduce the regression · Why does the answer change from t9 to t7?</b></summary>

The test places `t9` in an isolated copy of this repository and `t8` in another repository. Pane `t7` has no known working directory and lists `other-project` as its parent.

| Input | Keep | Reason |
|---|---|---|
| Coordinator ID unavailable | `t9` | Only its directory ties it to this repository. |
| Coordinator ID is `other-project` | `t7` | The parent ID establishes ownership directly. |

With Git, Bash and Python 3 installed, run this from the repository root. Use `python3` on Unix if needed.

```bash
python tests/handoff.py
```

The [regression test](tests/handoff.py) supplies a simulated pane list to the actual [Bash script](scripts/hc-handoff.sh). On Windows it also checks the [PowerShell script](scripts/hc-handoff.ps1).

![Two Herdr terminals running the handoff regression and template check. Both exit with code 0.](docs/assets/checks.en.gif)

<sub>Animation recreated from two Windows `hc run` outputs, including the [template check](scripts/check_kit_integrity.py).</sub>

</details>

When does collaboration pay off? Try [12 engineering scenarios](benchmarks/cases.md) across [three comparison groups](benchmarks/README.md). Compare elapsed time, human interventions, missed defects and false positives.

## Documentation and resources

| Goal | Start here |
|---|---|
| Manage your installation | [Configuration and version pinning](docs/USAGE.md#2-安装切换与升级) · [Upgrades and removal](docs/USAGE.md#23-原地升级与卸载) |
| Try it on a project | [Firmware example](examples/AGENTS.embedded.example.md) · [Web example](examples/AGENTS.webapp.example.md) · [Sample tasks](docs/USAGE.md#7-直接给主控的任务示例) |
| Explore coordinator instructions | [Delegation](skills/caliper/references/delegation.md) · [Context](skills/caliper/references/context.md) · [Steering](skills/caliper/references/collaboration.md) · [Verification](skills/caliper/references/verification.md) |
| Contribute | [Guide](CONTRIBUTING.md) · [Repository rules](AGENTS.md) · [Tests](tests/) · [Changelog](CHANGELOG.md) · [MIT license](LICENSE) |

## On the back of the caliper

<img src="docs/assets/caliper.svg" alt="A terminal prompt between the jaws" width="64" align="left">

**Range**　From one typo to a bug hunt across several models.<br>
**Resolution**　One test case that changes the answer.<br>
**Calibration**　Replace “should be fixed” with “here’s how to reproduce it.”
