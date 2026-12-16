# Herdr Multi-Model Dev Kit

[![Sanitization Gate](https://github.com/THonour99/herdr-multi-model-kit/actions/workflows/sanitize-gate.yml/badge.svg)](https://github.com/THonour99/herdr-multi-model-kit/actions/workflows/sanitize-gate.yml)
[![Latest Release](https://img.shields.io/github/v/release/THonour99/herdr-multi-model-kit?color=brightgreen)](https://github.com/THonour99/herdr-multi-model-kit/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS%20%7C%20Linux-lightgrey.svg)](#quick-install-one-liner-no-git-clone)

[简体中文](README.md) | **English** · [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)

A lightweight multi-model engineering orchestration kit built for **Herdr APP (`hc`)**. It packages a **clean global orchestration skeleton, auto-adapted Herdr templates, clean-room read-only code review, objective verification gates, same-round doc sync, and bounded self-correction** into a drop-in engineering standard.

> Built for embedded firmware (MCU / RTOS / BSP), backend, frontend, and multi-language repositories; **project rules stay strictly isolated from global rules with zero cross-project pollution**.  
> Full handbook (Chinese): [docs/USAGE.md](docs/USAGE.md)

---

## Why This Kit?

Addresses the 5 most common failure modes in AI-assisted multi-agent development with hard engineering guardrails:

1. **No "Fake Done"**: Never trusts verbal completion claims or stale on-disk build logs; the coordinator must re-run objective build/test gates live and verify exit codes, explicitly marking unexecuted checks `UNVERIFIED`.
2. **No Code/Test Bloat or Style Drift**: Implementers inspect adjacent golden samples before editing, keep minimal diffs and targeted tests, and clean-room reviewers flag over-engineering or broad style drift as `P1`.
3. **No Review Churn (80/20 Risk Tiering)**: Trivial edits skip review; normal changes take a single clean-room `medium` pass; high-risk paths trigger cross-vendor or elevated clean-room review—strictly read-only, never `xhigh`, reporting only evidence-backed `P0/P1`.
4. **No Stale Docs**: Code headers and comments remain the API source of truth; each repo's `AGENTS.md` defines a 3-5 line `code path -> living doc` map synced in the same delivery round.
5. **No Rule Bloat or Cross-Project Leakage**: Enforces **bounded self-correction** (`SKILL.md <= 120` lines, project invariants `<= 15` items, preferring script/test enforcement over prose) and strict global vs. project separation.

---

## Quick Install (One-Liner, No `git clone`)

The guided installer detects installed CLIs (`hc` / `codex` / `antigravity` / `grok` / `claude`), recommends the matching profile, installs only valid templates, and optionally configures coordinator integrations:

### Windows (PowerShell 5.1 / 7)

```powershell
irm https://raw.githubusercontent.com/THonour99/herdr-multi-model-kit/main/install.ps1 | iex
```

### macOS / Linux

```bash
curl -fsSL https://raw.githubusercontent.com/THonour99/herdr-multi-model-kit/main/install.sh | bash
```

> **Upgrading**: Re-run the same command to update in place (never modifies `~/.codex/config.toml` or custom templates).

<details>
<summary>Advanced Options: Pin Release Tag / GPT-Only / Disable Fast / Local Clone / Uninstall</summary>

```powershell
# Windows: pin a specific release tag (supports branch, vX.Y.Z tag, or commit SHA)
$env:HERDR_KIT_REF='v1.0.1'; irm https://raw.githubusercontent.com/THonour99/herdr-multi-model-kit/v1.0.1/install.ps1 | iex

# Windows: switch directly to GPT-only (cleans stale templates automatically)
$env:HERDR_KIT_PROFILE='gpt-only'; irm https://raw.githubusercontent.com/THonour99/herdr-multi-model-kit/main/install.ps1 | iex

# Windows: local clone + non-interactive setup with Antigravity title sync & minimal hc allowlist
git clone https://github.com/THonour99/herdr-multi-model-kit.git
cd herdr-multi-model-kit
.\install.ps1 -Profile gemini-gpt -NonInteractive -FixPath -SetupAgyTitle -SetupAgyAllowHc

# Clean uninstall (preserves config.toml, PATH, and custom templates)
.\install.ps1 -Uninstall
```

```bash
# macOS / Linux: pin a specific release tag (supports branch, vX.Y.Z tag, or commit SHA)
curl -fsSL https://raw.githubusercontent.com/THonour99/herdr-multi-model-kit/v1.0.1/install.sh \
  | HERDR_KIT_REF=v1.0.1 bash

# macOS / Linux: switch to GPT-only (add HERDR_KIT_FAST=0 for Standard tier)
curl -fsSL https://raw.githubusercontent.com/THonour99/herdr-multi-model-kit/main/install.sh \
  | HERDR_KIT_PROFILE=gpt-only bash -s -- --yes

# Clean uninstall
./install.sh --uninstall
```

</details>

---

## Supported Profiles (Auto-Detected)

| Profile ID | Installed CLIs | Standard Review | High-Risk Review (Auto-Adapted) |
|---|---|---|---|
| **`gemini-gpt`** | Antigravity (Gemini) + Codex (GPT) | `codex-review` (`gpt-6.3-astra`) | Fresh read-only `codex-review-high` (`high`, no `xhigh`) + optional Gemini lead check |
| **`claude`** | Antigravity + Codex + Claude Code | `codex-review` (`gpt-6.3-astra`) | Cross-vendor `claude-review` (`plan` mode) |
| **`gpt-only`** | Codex (GPT) only | `codex-review` (`gpt-6.3-astra`) | Fresh read-only `codex-review-high` (`high`, no `xhigh`) |
| **`grok`** *(optional compat)* | Antigravity + Codex + Grok | `codex-review` (`gpt-6.3-astra`) | Cross-vendor `grok-review` (`low`, no-memory `plan`; ~2-3m, opt-in only) |

> **Codex Fast Mode**: All `codex-*` templates explicitly pass `-c service_tier=priority` without touching `~/.codex/config.toml`; pass `-DisableFast` / `--no-fast` (or choose Standard interactively) to disable it. Every template pins explicit reasoning effort and sandbox mode and never inherits `xhigh`. Optional `herdr-templates/agy-hydrogen-review.md` (`gemini-4-hydrogen-high`) is also included for Antigravity users with Hydrogen access.

---

## Architecture

### 1. Two-Layer Decoupling (Global Skeleton + Thin Project Rules)

```text
[Global Layer · Installed by this Kit · Shared Across Projects]
├─ ~/.agents/skills/hc-multi-model-dev/
│   ├─ SKILL.md                           # Orchestration skeleton, risk tiers, clean-room review & bounded self-correction
│   ├─ scripts/                           # hc-spawn / hc-send / hc-handoff helper scripts
│   └─ references/                        # Implementer, reviewer, diagnostics/handoff briefs & AGENTS.md starters
└─ Herdr Templates (Windows: %APPDATA%\herdr-core\templates | Unix: ~/.config/herdr-core/templates)
    └─ codex-impl / codex-impl-high / codex-review / codex-arch / codex-search + high-risk reviewer templates

        ▲ Combined at runtime (Project rules override global defaults; project quirks never leak back globally)

[Project Layer · One Thin AGENTS.md per Repository (~25-40 lines)]
└─ Holds only 4 project-specific items: (1) Hard invariants (<=15) (2) Objective build/test gates (3) High-risk paths (4) Doc sync map
```

### 2. Window Roles & Lifecycle

| Role | Lifecycle | Template | Default Model & Effort | Responsibility |
|---|---|---|---|---|
| **Coordinator & Gatekeeper** | Persistent (1) | Antigravity / Codex lead | `low` for dispatch/gates · `medium` normal · `high` arch/contracts (no `xhigh`) | Architecture, frozen contracts, whitelist dispatch, live final gates, doc approval, and Git commits |
| **Parallel Read-Only Search** | Ephemeral | `codex-search` | `gpt-6.3-astra` (`low`, read-only) | Codebase survey, blast-radius pre-checks, root-cause diagnosis without bloating lead context |
| **0-to-1 Architecture Critic** | Ephemeral | `codex-arch` | `gpt-6.3-astra` (`high`, read-only) | 1-round 3-question critique before freezing irreversible interfaces |
| **Implementer** | Task-scoped (2-3 parallel) | `codex-impl` / `codex-impl-high` | `gpt-6.3-astra` (`medium` / `high`) | Whitelist-scoped edits, targeted tests, build/test self-loop; never commits or spawns sub-agents |
| **Clean-Room Reviewer** | Ephemeral | `codex-review` / high-risk templates | `medium` / `high` (never `xhigh`) | Read-only `git diff` audit reporting concrete `P0/P1` only; killed immediately after verdict |

---

## 60-Second Quickstart in a New Repository

1. **Generate a project `AGENTS.md`**: Open the repository in Herdr and ask the coordinator to draft `AGENTS.md` from `hc-multi-model-dev`'s embedded or universal starter template (see sanitized examples: [Embedded Example](examples/AGENTS.embedded.example.md) · [Web/Backend Example](examples/AGENTS.webapp.example.md)).
2. **Verify `hc` pane spawning**: Run a quick read-only survey (`Use codex-search to inspect this repo's build and test commands and report back`).
3. **Orchestrate by task size**: Handle 1-2 line trivial fixes directly in the coordinator; route multi-file edits and build/test loops to `codex-impl`; trigger clean-room reviews automatically by risk tier.

---

## Repository Layout

```text
herdr-multi-model-kit/
├── VERSION                                  # Single source of truth SemVer (synced with CHANGELOG & Git tags)
├── CHANGELOG.md                             # Bilingual (Chinese + English) Keep a Changelog history
├── CONTRIBUTING.md                          # Contributor workflow & gate checklist
├── AGENTS.md                                # Self-hosted engineering & release invariants
├── README.md / README.en.md                 # Chinese & English documentation
├── install.ps1 / install.sh                 # Cross-platform guided installers (Windows PS 5.1/7, macOS, Linux)
├── docs/USAGE.md                            # Full usage handbook (Chinese)
├── skills/hc-multi-model-dev/
│   ├── SKILL.md                             # Global orchestration skeleton (hard cap <= 120 lines)
│   └── references/                          # Implementer, reviewer, diagnostics/handoff briefs & AGENTS templates
├── herdr-templates/                         # 9 standardized Herdr templates
├── examples/                                # Sanitized AGENTS.md examples (embedded & web/backend)
├── scripts/
│   ├── hc-spawn.ps1 / hc-spawn.sh           # Spawn pane with >300-char/multiline brief spill + 3-step Enter recovery
│   ├── hc-send.ps1 / hc-send.sh             # Turn-aware follow-up delivery with spill + Enter recovery + wait
│   ├── hc-handoff.ps1 / hc-handoff.sh       # Live git + hc pane collector into <=15-line handoff snapshot
│   ├── check_sanitize.py                    # Sanitization & secret-leak gate
│   ├── check_kit_integrity.py               # Zero-BOM, pure ASCII .ps1, 100755 .sh, template & SemVer/Changelog gate
│   └── check_release_version.py             # Conventional Commits SemVer bump advisor & release-note extractor
├── .githooks/                               # pre-commit / pre-push local gates
└── .github/
    ├── ISSUE_TEMPLATE/                      # Structured Bug Report & Feature Request forms
    ├── PULL_REQUEST_TEMPLATE.md             # PR verification checklist
    └── workflows/
        ├── sanitize-gate.yml                # 3-OS CI matrix (ubuntu / macos / windows)
        └── release.yml                      # Automated GitHub Release publisher on vX.Y.Z tag push
```

---

## Built-in Sanitization & Quality Gates

If you fork this repository for team standards, enable the built-in Git hooks so personal paths, non-system drive paths, tokens/keys, private IPs, and custom local blocklist terms are blocked before commit/push:

```bash
git config core.hooksPath .githooks
# Optional: create .sanitize-blocklist.local (gitignored, 1 term or re:<regex> per line)
python3 scripts/check_sanitize.py --all --check-git-author
python3 scripts/check_kit_integrity.py
python3 scripts/check_release_version.py
```

---

## Troubleshooting

- **Windows `hc run <template>` fails with `cannot start "sh": sh: not found on PATH`**: Run `.\install.ps1 -FixPath` (or follow Step 4 of the installer) to add `Git\usr\bin` to your user `PATH`, then restart Herdr.
- **Windows Codex pane stays `idle` with prompt stuck in the input box**: Use `scripts/hc-spawn.ps1` / `hc-spawn.sh` for initial launch and `scripts/hc-send.ps1` / `hc-send.sh` for follow-ups; long/multiline prompts are spilled to temp brief files automatically with 3-step `hc keys enter` fallback and explicit exit code `10` (`[STUCK]`).
- **Repeated permission prompts for `hc` or numeric `1/2/3` sidebar titles**: Re-run the installer with `-SetupAgyTitle -SetupAgyAllowHc` (Antigravity) or `-SetupCodexAllowHc` (`gpt-only`).
- **`$HC_TERMINAL_ID` missing inside Codex coordinator pane**: Always launch Codex inside Herdr with `--no-daemon`.

---

## License

[MIT](LICENSE)
