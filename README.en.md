<div align="center">

<a href="#on-the-back-of-the-caliper"><img src="docs/assets/wordmark.svg" width="224" height="60" alt="Caliper"></a>

**Collaborate when needed. Ship with evidence.**

A lightweight toolkit for multi-model software development in Herdr.<br>
Start with one coordinator. Bring in other panes to investigate, implement, review or verify a change.

[![CI](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml/badge.svg)](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml) [![Release](https://img.shields.io/github/v/release/kovarit/caliper?label=release&color=168673)](https://github.com/kovarit/caliper/releases) [![MIT](https://img.shields.io/badge/license-MIT-486575)](LICENSE)

[简体中文](README.md) · **English**

[Quick start](#quick-start) · [Features](#features) · [Roles](#how-it-works) · [Handbook in Chinese](docs/USAGE.md)

</div>

![Illustrative workflow. A and B share a send function. A reviewer flags a risk to B, the engineer limits retries to A, and the verifier counts requests from each module.](docs/assets/retry.en.svg)

**Why test B?** You asked for one retry when A times out. Putting that retry in the shared send function could make B send a duplicate request. In this example, force the first request from each module to time out. The acceptance criteria are easy to check. **A sends twice. B sends once.**

## Features

Herdr runs terminals, delivers messages, transfers files, executes across machines and waits for results. Caliper provides [coordinator instructions](skills/caliper/SKILL.md), [shared roles](roles/) and [role templates](herdr-templates/) without wrapping `hc`, so the coordinator uses native Herdr primitives directly and reports what changed, what was checked and what remains uncertain.

| When you need to… | The coordinator can… |
|---|---|
| Fix a typo | Make the edit directly and follow the project's checks. |
| Change a shared interface | Ask one pane to trace callers and another to check compatibility independently. |
| Add a constraint mid-task | Tell the active engineer that B must never retry and add B's request count to the acceptance criteria. |
| Edit two modules in parallel | Assign files to each worker and isolate overlapping writes with native `git worktree`. |
| Run slow builds or work on another machine | Offload slow commands with `hc run --bg` (omit `--rm` when logs are needed), or dispatch remotely via `--on <machine>` and `hc put`. |
| Resolve conflicting answers | Find and run the smallest test that distinguishes the two predictions. |
| Switch coordinators mid-task | Capture Git state and `hc ls`, then resume in a fresh tab with `herdr-app do tab.new`. |

## Quick start

Install **Herdr Core, `hc` and Codex CLI**. On Windows, Git for Windows provides the required `sh.exe`. [Prerequisites](docs/USAGE.md#1-环境准备)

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

> Workers edit in place by default. Use native `git worktree` when two writers genuinely contend on files. `codex-verify` can write authorized build and temporary files. Choose a read-only template for strictly read-only work. [Native dispatch and handoffs](docs/USAGE.md#原生派工回执与文件传递)

## Engineering evidence

Every role template is composed at install time from [shared roles](roles/) and [launch templates](herdr-templates/), and verified automatically for sandbox flags, model overrides (including `default` to inherit local CLI config), legacy migration, installer rollback and read-only Git permissions.

Run these checks locally from the repository root without live terminals or network access:

```bash
python scripts/check_kit_integrity.py
python tests/roles.py
python tests/install-rollback.py
python tests/git-permissions.py
```

When does collaboration pay off? Try [12 engineering scenarios](benchmarks/cases.md) across [three comparison groups](benchmarks/README.md). Compare elapsed time, human interventions, missed defects and false positives.

## Documentation and resources

| Goal | Start here |
|---|---|
| Manage your installation | [Configuration and version pinning](docs/USAGE.md#2-安装切换与升级) · [Upgrades and removal](docs/USAGE.md#23-原地升级与卸载) |
| Try it on a project | [AGENTS.md starter templates](skills/caliper/references/agents-templates.md) · [Firmware example](examples/AGENTS.embedded.example.md) · [Web example](examples/AGENTS.webapp.example.md) · [Sample tasks](docs/USAGE.md#7-直接给主控的任务示例) |
| Explore coordinator instructions | [Delegation & remote](skills/caliper/references/delegation.md) · [Native coordination](skills/caliper/references/collaboration.md) · [Briefs](skills/caliper/references/briefs.md) · [Methods](skills/caliper/references/methods.md) · [Verification](skills/caliper/references/verification.md) |
| Contribute | [Guide](CONTRIBUTING.md) · [Repository rules](AGENTS.md) · [Tests](tests/) · [Changelog](CHANGELOG.md) · [MIT license](LICENSE) |

## On the back of the caliper

<img src="docs/assets/caliper.svg" alt="A terminal prompt between the jaws" width="64" align="left">

**Range**　From one typo to a bug hunt across several models.<br>
**Resolution**　One test case that changes the answer.<br>
**Calibration**　Replace “should be fixed” with “here’s how to reproduce it.”
