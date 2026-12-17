<div align="center">

# Caliper

**A lightweight multi-model engineering kit for Herdr (`hc`) — objective baselines, parallel implementation, clean-room reviews, and live verification gates out of the box**

[![Sanitization Gate](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml/badge.svg)](https://github.com/kovarit/caliper/actions/workflows/sanitize-gate.yml)
[![Latest Release](https://img.shields.io/github/v/release/kovarit/caliper?style=flat&color=2ea44f&label=Release)](https://github.com/kovarit/caliper/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-0969da.svg?style=flat)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS%20%7C%20Linux-555555.svg?style=flat)](#30-second-quick-install-no-git-clone)

[简体中文](README.md) · **English** · [Quick Install](#30-second-quick-install-no-git-clone) · [First 3 Steps](#what-to-do-right-after-install-3-steps) · [Architecture](#orchestration-pipeline) · [Session Preview](#what-a-real-session-looks-like) · [Handbook (CN)](docs/USAGE.md) · [Changelog](CHANGELOG.md)

</div>

---

> [!TIP]
> **In one sentence**: Packages **"Lead sets contracts -> Parallel implementation -> Clean-room read-only review -> Live build/test gates -> Same-round doc sync"** into a cross-platform CLI kit & Herdr template suite. Works automatically whether you run **Antigravity + Codex + Claude** or **Codex only (`gpt-only`)**, while keeping global and project rules strictly isolated.

---

## Raw Multi-Agent vs. With Caliper

The biggest risk in AI-assisted engineering isn't failing to generate code—it's **"looks done on the surface, breaks on build"**. Caliper hardens the 6 most common failure modes:

| Raw Multi-Agent Pain Points | With Caliper |
|---|---|
| **Verbal "done" claims**, or citing stale on-disk build logs | **Objective Live Gates**: Coordinator re-runs build/test commands live and checks exit codes; skipped checks must be marked `UNVERIFIED` |
| **Self-review bias** within the same authoring context | **Ephemeral Clean-Room Review**: Fresh read-only pane audits `git diff`, reports only evidence-backed `P0/P1` (`file:line`), then shuts down |
| **Windows ConPTY swallows Enter** on long prompts (`idle` hang) | **`hc-spawn` / `hc-send` Recovery**: Auto-spills >300-char or multiline prompts to brief files + 3-step `hc keys enter` fallback + exit code `10` (`[STUCK]`) |
| **Runaway quota burn & `xhigh` stalls** during reviews | **80/20 Risk Tiering + Explicit Effort Pins**: Trivial edits skip review, normal uses `medium`, high-risk escalates cleanly—never `xhigh` |
| **Bloated prompts & cross-project rule leakage** | **Two-Layer Decoupling + Bounded Self-Correction**: Global `SKILL.md <= 120` lines hard cap; project quirks stay in each repo's ~30-line `AGENTS.md` |
| **Lost context across sessions & stale docs** | **`hc-handoff` 15-Line Snapshot + Doc Sync Map**: Collects live Git & `hc` panes in one command and updates living docs in the same round |

---

## 30-Second Quick Install (No `git clone`)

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
> **Zero-prompt upgrades for returning users**: your chosen profile, models, and integration options are saved in `~/.agents/skills/caliper/.kit-config`. Re-run the same command anytime to upgrade automatically with **zero interactive prompts** (auto-cleaning stale `references/` & `scripts/` without touching `~/.codex/config.toml` or custom templates). Pass `-Reconfigure` / `--reconfigure` whenever you want to change options.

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

Even if you closed the terminal right after installation, follow these 3 steps to **verify the entire pipeline end-to-end in under 2 minutes**:

### Step 1: Restart Herdr and Verify Installed Templates

If you enabled `PATH` repair, Antigravity sidebar titles, or permission allowlists, **restart Herdr (or open a fresh terminal)** and run:

```bash
hc templates
```

If `codex-impl`, `codex-review`, and `codex-search` appear in the output, both the global Skill and Herdr templates are active.

### Step 2: Open Your Repo in Herdr and Run a 30-Second Smoke Test

Open your target repository in Herdr and start your coordinator session:
- **Antigravity users**: launch your normal `agy` session in the repository;
- **GPT-only (`gpt-only`) users**: always launch Codex with `--no-daemon` (`codex --no-daemon`) so child commands keep the `$HC_TERMINAL_ID` context.

Then copy-paste this smoke-test prompt:

```text
Use codex-search to inspect this repo's build and test commands and report back
```

**What you should see**: a `codex-search` child pane spawns under your active conversation in the Herdr sidebar, inspects the repo read-only, reports back to the coordinator, and closes. (To pin a child pane side-by-side in real time, ask the coordinator to run `herdr-app do terminal.keep --terminal <id> --place right`.)

### Step 3: Generate a Project `AGENTS.md` and Start Shipping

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

Once `AGENTS.md` is in place, drive daily work with one sentence:
- **Trivial 1-2 line fixes / Q&A**: ask the coordinator directly (no extra panes);
- **Multi-file features / refactors**: `Follow caliper multi-model workflow: <your task>`;
- **0->1 interface design**: add `Run codex-arch 3-question critique before implementing`;
- **Long session nearing context cap**: run `scripts/hc-handoff.ps1` (or `.sh`) to generate a 15-line handoff snapshot for a fresh tab.

---

## Orchestration Pipeline

```mermaid
flowchart LR
    U["User Request"] --> L["Coordinator Lead\nPlaybooks · 4 Principles · Contracts"]

    L -->|"Same-Vendor Fast Read"| N["Host-Native Subagent / rg\nZero Terminal Overhead"]
    L -->|"Cross-Vendor Survey / Blast Radius"| S["codex-search\nread-only · low · ephemeral"]
    L -->|"0->1 Critique / Dual Arena"| A["codex-arch / Dual Arena\nread-only · high · ephemeral"]
    L -->|"hc-spawn (.git/caliper-briefs)\ncaliper.* labels + hc wait --children all"| I["codex-impl / high\nParallel Scoped Edits · Build Loop"]

    N --> L
    S --> L
    A --> L
    I --> R{"80/20 Risk Tier\nIncludes git add -N New Files"}

    R -->|"Trivial 1-2 lines"| G["Live Build & Test Gates\n(Prove It Works)"]
    R -->|"Standard Change"| R1["codex-review\nClean-Room · medium · P0/P1 + Deslop"]
    R -->|"High-Risk Path"| R2["Cross-Vendor / High Review\nclaude / hydrogen / codex-high"]

    R1 --> G
    R2 --> G
    G --> D["Same-Round Doc Sync + 4-Part Summary\nhc-handoff 15-Line Snapshot · Promote Recurring UNVERIFIED"]

    I -.->|"Herdr children and role labels"| UI["Optional read-only summary\nStatus bar and collapsible panel"]
    D -.->|"Coordinator reports"| UI
```

### Optional read-only collaboration summary

New installs leave the UI off. Upgrades respect your saved choice. Enable it with `-InstallHerdrUI` or `--install-herdr-ui` and select the `caliper` layout in Herdr. Expand the status bar to inspect blocked work, assignments and declared file scopes for the current coordinator. The optional `hc-report.py` helper (Git and Python 3.8+) supplies reported review results and exit codes. Coordination works without reports. Use the original workflow to run checks, manage terminals and hand off work. See [reporting instructions](skills/caliper/references/playbooks.md#3-optional-herdr-summary).

### Two-Layer Decoupling: Clean Global Skeleton x Thin Project Rules

```text
[Global Layer · Installed by this Kit · Shared Across All Repos]
├─ ~/.agents/skills/caliper/
│   ├─ SKILL.md                           # Core orchestration skeleton (hard cap <= 120 lines)
│   ├─ .kit-config / .kit-version         # Zero-prompt returning-user upgrade state (-Reconfigure to change)
│   ├─ scripts/                           # hc-spawn / hc-send / hc-handoff helpers
│   └─ references/                        # Playbooks & principles + impl/review/Arena/diagnostics briefs + AGENTS starters
├─ Herdr Templates (Windows: %APPDATA%\herdr-core\templates | Unix: ~/.config/herdr-core/templates)
│   └─ Auto-selected for local CLIs; stale templates cleaned on profile switch
├─ Read-only Herdr summary (optional, -InstallHerdrUI / --install-herdr-ui)
│   └─ layouts/caliper.json + caliper-deck / caliper-status / caliper-links
└─ Coordinator Auto-Trigger & Allowlist (Optional)
    └─ Antigravity: settings.json allowlist/title | Codex >= 0.176.0: ~/.codex/AGENTS.md trigger + caliper.rules

        ▲ Merged at runtime (Project rules > Global defaults; project quirks never leak globally)

[Project Layer · One ~30-Line AGENTS.md per Repository]
└─ (1) Hard Invariants <= 15  (2) Objective Build/Test Gates  (3) High-Risk Paths  (4) Code->Doc Sync Map
```

---

## 4 Auto-Detected Device Profiles

| Profile ID | Local CLIs | Standard Review | High-Risk Review (Auto-Adapted) | Optional Coordinator Integration |
|---|---|---|---|---|
| **`gemini-gpt`** *(default)* | Antigravity (Gemini) + Codex (GPT) | `codex-review` | `codex-review-high` (`high`) + lead check / optional `agy-hydrogen-review` | Antigravity dynamic sidebar title + minimal `hc` allowlist |
| **`claude`** *(3-vendor)* | Antigravity + Codex + Claude Code | `codex-review` | Cross-vendor `claude-review` (`plan` read-only) | Same as above |
| **`gpt-only`** *(GPT only)* | Codex (GPT) only | `codex-review` | Fresh read-only `codex-review-high` (`high`, no `xhigh`) | Codex `execpolicy` minimal `hc` rule + 3-line `~/.codex/AGENTS.md` auto-trigger (for Codex `>= 0.176.0`, zero `.gemini` footprint) |
| **`grok`** *(opt-in)* | Antigravity + Codex + Grok | `codex-review` | Cross-vendor `grok-review` (`low`, no-memory `plan`, ~2-3m) | Antigravity sidebar title + `hc` allowlist |

> [!IMPORTANT]
> **Fast Mode & Effort Pins**: All `codex-*` templates explicitly pass `-c service_tier=priority` without touching `~/.codex/config.toml`; pass `-DisableFast` / `--no-fast` (or choose Standard interactively) to save quota. Every template pins explicit sandbox and effort flags and **never inherits `xhigh`**.

---

## What a Real Session Looks Like

One sentence to your Herdr coordinator kicks off the full pipeline automatically:

```text
> You: Follow caliper to add timeout retries to Module A without impacting Module B.

[Coordinator]
  1. Pre-check  hc-spawn -> codex-search maps Module A call sites & blast radius (15s, closed)
  2. Implement  hc-spawn -> codex-impl scoped strictly to module_a.c & test_module_a.c
  3. Review     Fresh read-only codex-review audits git diff -> flags 1 P1 edge case -> fixed & APPROVE
  4. Verify     Coordinator runs full build + unit test suite live -> Exit 0, syncs docs/retry.md

[Delivery Summary · 4 Mandatory Items]
  - Files changed : module_a.c (+28/-6), test_module_a.c (+42/-0), docs/retry.md (+5/-1)
  - Live checks   : build EXIT 0 (0E/0W) | unit-test 18/18 PASS
  - Open items    : Hardware soak test marked UNVERIFIED (pending bench run)
  - Doc sync      : Updated docs/retry.md in the same round; awaiting commit approval
```

---

## Roles, Layout & Built-in Gates

<details>
<summary><b>Full Herdr Window Role & Effort Matrix</b></summary>

| Role | Lifecycle | Template | Model & Effort | Responsibility |
|---|---|---|---|---|
| **Coordinator & Gatekeeper** | Persistent (1) | Antigravity / Codex Lead | `low` dispatch · `medium` normal · `high` arch (no `xhigh`) | Contracts, whitelist dispatch, live final gates, doc approval, sole Git committer |
| **Parallel Read-Only Search** | Ephemeral | `codex-search` | `gpt-6.3-astra` (`low`, read-only) | Codebase survey, blast-radius pre-checks, root-cause diagnosis |
| **0->1 Architecture Critic** | Ephemeral | `codex-arch` | `gpt-6.3-astra` (`high`, read-only) | 1-round 3-question critique before freezing irreversible interfaces |
| **Implementer** | Task-scoped (2-3 parallel) | `codex-impl` / `codex-impl-high` | `gpt-6.3-astra` (80% `medium` · 20% `high`) | Whitelist edits, targeted tests, build/test self-loop; never commits |
| **Clean-Room Reviewer** | Ephemeral | `codex-review` / high-risk templates | `medium` / `high` (**never `xhigh`**) | Read-only `git diff` audit reporting concrete `P0/P1` only; killed right after verdict |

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
│   └── references/                          # Task playbooks/principles, Deslop/Arena/reviewer/implementer/diagnostics briefs & AGENTS starters
├── herdr-templates/                         # 9 standardized Herdr templates
├── herdr-ui/                                # Optional read-only Herdr summary, status bar and preview
├── tests/                                   # Summary and isolated installer regression tests
├── examples/                                # Sanitized AGENTS.md examples (embedded & web/backend)
├── scripts/
│   ├── hc-spawn.ps1 / hc-spawn.sh           # Spawn pane with >300-char/multiline brief spill + 3-step Enter recovery
│   ├── hc-send.ps1 / hc-send.sh             # Turn-aware follow-up delivery with spill + Enter recovery + --wait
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
- **Windows Codex pane stays `idle` with prompt stuck in the input box**: Use `scripts/hc-spawn.ps1` / `hc-spawn.sh` for launch and `scripts/hc-send.ps1` / `hc-send.sh` for follow-ups (auto-spill >300 chars or multiline + 3-step `hc keys enter` fallback + exit code `10`).
- **Repeated `hc` approval prompts, numeric `1/2/3` sidebar titles, or Codex `>= 0.176.0` not auto-triggering `caliper`**: Re-run the installer with `-Reconfigure` (or pass `-SetupAgyTitle -SetupAgyAllowHc` for Antigravity, or `-SetupCodexAllowHc -SetupCodexAgents` for `gpt-only` to also install the 3-line `~/.codex/AGENTS.md` trigger block).
- **`$HC_TERMINAL_ID` missing inside Codex coordinator pane**: Always launch Codex inside Herdr with `--no-daemon`.

</details>

---

<div align="center">

Contributions welcome via [Issue / PR](CONTRIBUTING.md) · [MIT License](LICENSE)

</div>
