<div align="center">

# Caliper

**A lightweight toolkit for multi-model software development in Herdr**

Divide the work, get an independent review, and verify changes with fresh builds and tests.

[![Sanitization Gate](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml/badge.svg)](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml)
[![Latest Release](https://img.shields.io/github/v/release/kovarit/caliper?style=flat&color=2ea44f&label=Release)](https://github.com/kovarit/caliper/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-0969da.svg?style=flat)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS%20%7C%20Linux-555555.svg?style=flat)](#quick-install)

[简体中文](README.md) · **English** · [Quick Install](#quick-install) · [First 3 Steps](#what-to-do-right-after-install-3-steps) · [Architecture](#orchestration-pipeline) · [Session Preview](#what-a-real-session-looks-like) · [Handbook (CN)](docs/USAGE.md) · [Changelog](CHANGELOG.md)

</div>

---

Describe the task once to your coordinator in Herdr. Caliper’s [coordination guide](skills/caliper/SKILL.md), [role templates](herdr-templates/), and [task briefs](skills/caliper/references/) help the coordinator assign work, share context, and collect results so you spend less time relaying messages between panes.

## When is another pane worth opening?

The coordinator can fix a typo in an error message directly. When two modules share code, an independent reviewer has a specific risk to investigate.

> Add retries on timeout to Module A. Keep Module B’s behavior unchanged.

- **Scope the change.** The coordinator traces both call paths to find shared code. The implementer chooses the files and approach within that scope. Independent changes can proceed in parallel.
- **Get a second perspective.** In a fresh read-only pane, the reviewer follows Module B’s path through the diff to check whether a timeout could now trigger a second request.
- **Verify the result.** The coordinator runs the project’s build and tests, reports exit codes, and identifies gaps. A hardware soak test that hasn’t run stays `UNVERIFIED`.

Herdr manages panes, messages, and task state, so you can steer work in progress. Caliper supports [Codex alone or a mix of providers](#4-auto-detected-device-profiles). The coordinator follows existing project build and review requirements. Repositories without `AGENTS.md` work too.

---

## Quick Install

> [!IMPORTANT]
> **To try the new features in this checkout**, run `./install.sh` (macOS / Linux) or `.\install.ps1` (Windows) from the root of the local repository containing these changes. The updated installer must build complete Herdr templates for your profile by filling each `caliper-role` marker in the [templates](herdr-templates/) from [roles/](roles/), the single source of role instructions. Do not copy marked files directly. Check that `codex-verify` is present and the installed templates contain the role instructions. If the template is missing or markers remain unexpanded, check the local installer version first. The clone-free commands below fetch `main` and will include these changes only after merge.

The guided installer detects local CLIs (`hc` / `codex` / `agy` / `claude` / `grok`), recommends the matching profile, and optionally sets up **Herdr dynamic sidebar titles** and **minimal `hc` allowlists**:

### Windows (PowerShell 5.1 / 7)

```powershell
irm https://raw.githubusercontent.com/kovarit/caliper/main/install.ps1 | iex
```

### macOS / Linux

```bash
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/main/install.sh | bash
```

> [!NOTE]
> **Zero-prompt upgrades for returning users**: your chosen profile, models, and integration options are saved in `~/.agents/skills/caliper/.kit-config`. Re-run the same command anytime to upgrade automatically with **zero interactive prompts** (clearing stale `references/` and `scripts/` and migrating the legacy `hc-multi-model-dev` installation while preserving `~/.codex/config.toml` and custom templates). Pass `-Reconfigure` / `--reconfigure` whenever you want to change options.

<details>
<summary><b>Advanced Options</b>: Pin Release Tag / Switch to GPT-Only / Disable Fast / Clean Uninstall</summary>

```powershell
# Windows: pin a specific release tag (supports branch, vX.Y.Z tag, or commit SHA)
$env:CALIPER_REF='v1.3.0'; irm https://raw.githubusercontent.com/kovarit/caliper/v1.3.0/install.ps1 | iex

# Windows: switch directly to GPT-only (auto-cleans stale templates)
$env:CALIPER_PROFILE='gpt-only'; irm https://raw.githubusercontent.com/kovarit/caliper/main/install.ps1 | iex

# Windows: local clone + non-interactive setup (add -DisableFast for Standard tier)
git clone https://github.com/kovarit/caliper.git
cd caliper
.\install.ps1 -Profile gemini-gpt -NonInteractive -FixPath -SetupAgyTitle -SetupAgyAllowHc

# Clean uninstall (preserves config.toml, PATH, and custom templates)
.\install.ps1 -Uninstall
```

```bash
# macOS / Linux: pin a specific release tag
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/v1.3.0/install.sh \
  | CALIPER_REF=v1.3.0 bash

# macOS / Linux: switch to GPT-only (add CALIPER_FAST=0 for Standard tier)
curl -fsSL https://raw.githubusercontent.com/kovarit/caliper/main/install.sh \
  | CALIPER_PROFILE=gpt-only bash -s -- --yes

# Clean uninstall
./install.sh --uninstall
```

</details>

---

## What to Do Right After Install (3 Steps)

### Step 1: List Available Herdr Templates

If you enabled `PATH` repair, Antigravity sidebar titles, or permission allowlists, **restart Herdr (or open a fresh terminal)** and run:

```bash
hc templates
```

Seeing `codex-impl`, `codex-review`, or `codex-search` confirms only that Herdr can find the templates. It does not establish that the coordinator loaded the Skill or a worker ran a task.

### Step 2: Try a Read-Only Task in Your Repository

Open your target repository in Herdr and start your coordinator session:
- **Antigravity users**: launch your normal `agy` session in the repository;
- **GPT-only (`gpt-only`) users**: always launch Codex with `--no-daemon` (`codex --no-daemon`) so child commands keep the `$HC_TERMINAL_ID` context.

Then copy-paste this smoke-test prompt:

```text
Use codex-search to inspect this repo's build and test commands and report back
```

Inspect the `codex-search` pane’s output and check the commands and source files reported to the coordinator. This read-only task leaves builds and tests unrun. To pin the pane on the right, ask the coordinator to run `herdr-app do terminal.keep --terminal <id> --place right`.

### Step 3: Draft a Project `AGENTS.md` (Optional)

In the same coordinator session, send one of the prompts below (it drafts `AGENTS.md` for your approval without modifying project code):

- **Embedded repos (MCU / RTOS / BSP / firmware)**:
  ```text
  Generate a draft AGENTS.md for this repository using caliper's embedded template for my review first
  ```
- **General repos (backend / frontend / CLI)**:
  ```text
  Generate a draft AGENTS.md for this repository using caliper's universal template for my review first
  ```

> Want to preview finished examples? See [Embedded Example](examples/AGENTS.embedded.example.md) · [Web/Backend Example](examples/AGENTS.webapp.example.md).

For daily work, state the goal, constraints and acceptance criteria. Run `scripts/hc-handoff.ps1` or `scripts/hc-handoff.sh` for a handoff snapshot when switching panes. See the [handbook](docs/USAGE.md) for more prompts and pane controls.

---

## Orchestration Pipeline

When the goal is clear, the coordinator can implement and verify even a multi-file change directly. For missing expertise, parallel work or an independent assessment, the coordinator [chooses roles and tools](skills/caliper/references/delegation.md), shares [only the relevant context](skills/caliper/references/context.md) and [adjusts assignments](skills/caliper/references/collaboration.md) as dependencies and evidence change. Project review and acceptance requirements always apply.

Load diagnosis, impact analysis or design comparisons from the [engineering methods index](skills/caliper/references/playbooks.md) as needed. Work in place by default, agree on ownership for concurrent edits and use an [isolated copy](skills/caliper/references/playbooks.md#4-scoped-writes) when useful. The coordinator [checks the integrated result](skills/caliper/references/verification.md), updates affected documentation and reports gaps.

The [three-way benchmark](benchmarks/README.md) uses the same tasks for a single model, baseline Caliper (`ef52b23`) and the candidate version. It provides tasks, checks and blank records. No results are available yet.

### Optional read-only collaboration summary

New installs leave the UI off. Upgrades respect your saved choice. Enable it with `-InstallHerdrUI` or `--install-herdr-ui` and select the `caliper` layout in Herdr. Expand the status bar to inspect blocked work, assignments and declared file scopes for the current coordinator. The optional `hc-report.py` helper (Git and Python 3.8+) supplies reported review results and exit codes. Coordination works without reports. Use the original workflow to run checks, manage terminals and hand off work. See [reporting instructions](skills/caliper/references/playbooks.md#3-optional-herdr-summary).

### Two-Layer Decoupling: Clean Global Skeleton x Thin Project Rules

```text
[Global Layer · Installed by this Kit · Shared Across All Repos]
├─ ~/.agents/skills/caliper/
│   ├─ SKILL.md                           # Core orchestration skeleton (hard cap <= 120 lines)
│   ├─ .kit-config / .kit-version         # Zero-prompt returning-user upgrade state (-Reconfigure to change)
│   ├─ scripts/                           # hc-spawn / hc-send / hc-handoff helpers
│   └─ references/                        # On-demand methods, task briefs and AGENTS starters
├─ Herdr Templates (Windows: %APPDATA%\herdr-core\templates | Unix: ~/.config/herdr-core/templates)
│   └─ Auto-selected for local CLIs; stale templates cleaned on profile switch
├─ Read-only Herdr summary (optional, -InstallHerdrUI / --install-herdr-ui)
│   └─ layouts/caliper.json + caliper-deck / caliper-status / caliper-links
└─ Coordinator Auto-Trigger & Allowlist (Optional)
    └─ Antigravity: settings.json allowlist/title | Codex >= 0.176.0: ~/.codex/AGENTS.md trigger + caliper.rules

        ▲ Merged at runtime (Project rules > Global defaults; project quirks never leak globally)

[Project layer · Optional AGENTS.md]
└─ Project constraints, build and test commands, risk and review requirements, code-to-doc map
```

---

## 4 Auto-Detected Device Profiles

Profiles determine available templates. Project rules govern risk classification and required reviews. For a Codex implementation, a fresh Codex pane gives a new context with the same provider. A cross-provider review counts only when a different provider actually reviews the change. The coordinator reports any missing required review.

| Profile ID | Local CLIs | Same-provider review | Other review options | Optional Coordinator Integration |
|---|---|---|---|---|
| **`gemini-gpt`** *(default)* | Antigravity (Gemini) + Codex (GPT) | `codex-review` | `codex-review-high` (same provider, `high`) / optional cross-provider `agy-hydrogen-review` | Antigravity dynamic sidebar title + minimal `hc` allowlist |
| **`claude`** *(3-vendor)* | Antigravity + Codex + Claude Code | `codex-review` | Cross-vendor `claude-review` (`plan` read-only) | Same as above |
| **`gpt-only`** *(GPT only)* | Codex (GPT) only | `codex-review` | Fresh read-only `codex-review-high` (`high`, no `xhigh`) | Codex `execpolicy` minimal `hc` rule + 3-line `~/.codex/AGENTS.md` auto-trigger (for Codex `>= 0.176.0`, zero `.gemini` footprint) |
| **`grok`** *(opt-in)* | Antigravity + Codex + Grok | `codex-review` | Cross-vendor `grok-review` (`low`, no-memory `plan`) | Antigravity sidebar title + `hc` allowlist |

> [!IMPORTANT]
> **Fast Mode & Effort Pins**: All `codex-*` templates explicitly pass `-c service_tier=priority` without touching `~/.codex/config.toml`; pass `-DisableFast` / `--no-fast` (or choose Standard interactively) to save quota. Every template pins explicit sandbox and effort flags and **never inherits `xhigh`**.

---

## What a Real Session Looks Like

In the timeout example, the coordinator finds that A and B share a request function, adds retries only at A’s call site and asks a read-only reviewer to trace B’s path. An illustrative delivery note might read as follows.

> Updated `module_a.c`, `test_module_a.c` and `docs/retry.md`. With a simulated timeout on the first attempt, A sent two requests and B still sent one. The build and unit tests both exited with code 0. All 18 tests passed. The hardware soak test remains `UNVERIFIED` pending a bench run.

---

## Roles, Layout & Built-in Gates

<details>
<summary><b>Full Herdr Window Role & Effort Matrix</b></summary>

The coordinator owns delivery. One model can cover several of these five [specialist roles](roles/) where independence permits. Codex templates default to `gpt-6.3-astra`.

| Role | Template | Codex effort | Scope |
|---|---|---|---|
| Researcher | `codex-search` | `low` | Trace callers, impact and root-cause evidence read-only |
| Architect | `codex-arch` | `high` | Compare designs, interface constraints and costs read-only |
| Engineer | `codex-impl` / `codex-impl-high` | `medium` / `high` | Implement changes, add tests and run focused checks |
| Reviewer | `codex-review` / `codex-review-high` or another profile option | `medium` / `high` | Inspect the actual change in a fresh read-only context and report risks, evidence and gaps |
| Verifier | `codex-verify` | `medium` | Independently run authorized builds, tests or checks using the [verification brief](skills/caliper/references/brief-verifier.md) |

`codex-verify` uses `workspace-write` for permitted build outputs, caches and disposable test artifacts only. The verifier must leave source, tests, configuration and Git state unchanged and may neither fix failures nor weaken assertions.

</details>

<details>
<summary><b>Full Repository Directory Tree</b></summary>

```text
caliper/
├── VERSION                                  # Single source of truth SemVer (synced with CHANGELOG & Git tags)
├── CHANGELOG.md                             # Bilingual (Chinese + English) Keep a Changelog history
├── CONTRIBUTING.md                          # Contributor workflow & PR gate checklist
├── AGENTS.md                                # Self-hosted engineering & release invariants
├── README.md / README.en.md                 # Chinese & English homepages
├── install.ps1 / install.sh                 # Cross-platform guided installers (branch / tag / commit SHA)
├── docs/USAGE.md                            # Full usage handbook (Chinese)
├── skills/caliper/
│   ├── SKILL.md                             # Global orchestration skeleton (hard cap <= 120 lines)
│   └── references/                          # Methods, coordination guides, task briefs and AGENTS.md starters
├── roles/                                   # Single source for five specialist roles
├── herdr-templates/                         # Template sources filled by the installer per profile
├── benchmarks/                              # Three-way benchmark
├── herdr-ui/                                # Optional read-only Herdr summary, status bar and preview
├── tests/                                   # Summary and isolated installer regression tests
├── examples/                                # Sanitized AGENTS.md examples (embedded & web/backend)
├── scripts/
│   ├── hc-spawn.ps1 / hc-spawn.sh           # Start a pane and verify its first message
│   ├── hc-send.ps1 / hc-send.sh             # Start a turn with optional --wait or steer with --guide
│   ├── hc-scope.py                          # Isolate, check and apply scoped edits
│   ├── hc-handoff.ps1 / hc-handoff.sh       # Live git + hc pane collector into <=15-line handoff snapshot
│   ├── hc-report.py                         # Publish a coordinator's latest review and verification snapshot
│   ├── check_sanitize.py                    # Sanitization & secret-leak gate
│   ├── check_kit_integrity.py               # Zero-BOM, pure ASCII .ps1, 100755 .sh, template & SemVer/Changelog gate
│   └── check_release_version.py             # Conventional Commits SemVer bump advisor & release-note extractor
├── .githooks/                               # pre-commit / pre-push local gates
└── .github/
    ├── ISSUE_TEMPLATE/                      # Structured Bug Report & Feature Request forms
    ├── PULL_REQUEST_TEMPLATE.md             # PR verification checklist
    └── workflows/
        ├── sanitize-gate.yml                # 3-OS CI matrix (ubuntu / macos / windows)
        └── release.yml                      # Automated bilingual GitHub Release publisher on vX.Y.Z tag push
```

</details>

<details>
<summary><b>Forking & Built-in Sanitization / Quality Gates</b></summary>

```bash
# Enable local pre-commit & pre-push hooks
git config core.hooksPath .githooks

# Optional: add .sanitize-blocklist.local (gitignored, 1 term or re:<regex> per line)
python3 scripts/check_sanitize.py --all --check-git-author
python3 scripts/check_kit_integrity.py
python3 scripts/check_release_version.py
```

</details>

<details>
<summary><b>Troubleshooting</b></summary>

- **Windows `hc run <template>` fails with `cannot start "sh": sh: not found on PATH`**: Run `.\install.ps1 -FixPath` to add `Git\usr\bin` to your user `PATH`, then restart Herdr.
- **Unconfirmed startup** — `hc-spawn` and `hc-send` spill multiline prompts and messages longer than 300 characters. Inspect the pane with `hc read` before retrying.
- **Working directory** — Both implementation templates edit in place. Workers choose files within the task unless you specify `--whitelist`. Only `--isolate --whitelist` (PowerShell `-Isolate -Whitelist`) creates a [separate copy](skills/caliper/references/playbooks.md#4-scoped-writes), requiring Git and Python 3.8+. Bash helpers use Python 3 for JSON.
- **Steering** — Use `hc send --if working <pane> "Additional guidance"` or `hc-send.sh --guide` (PowerShell `-Guide`) during a turn. Use `hc send --wait` for a new turn or `hc wait --children all` for parallel workers.
- **Repeated `hc` approval prompts, numeric `1/2/3` sidebar titles, or Codex `>= 0.176.0` not auto-triggering `caliper`**: Re-run the installer with `-Reconfigure` (or pass `-SetupAgyTitle -SetupAgyAllowHc` for Antigravity, or `-SetupCodexAllowHc -SetupCodexAgents` for `gpt-only` to also install the 3-line `~/.codex/AGENTS.md` trigger block).
- **`$HC_TERMINAL_ID` missing inside Codex coordinator pane**: Always launch Codex inside Herdr with `--no-daemon`.

</details>

---

<div align="center">

Contributions welcome via [Issue / PR](CONTRIBUTING.md) · [MIT License](LICENSE)

</div>
