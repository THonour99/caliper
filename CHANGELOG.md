# Changelog

All notable changes to `herdr-multi-model-kit` are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] - 2026-12-16

### Added
- **Cross-Platform Guided Installers** (`install.ps1`, `install.sh`): one-line remote or local installation, profile auto-detection (`gemini-gpt`, `claude`, `gpt-only`, `grok`), stale-template cleanup on profile switch, Fast/Standard toggle, Windows `Git\usr\bin\sh.exe` detection, and clean `--uninstall` / `-Uninstall`.
- **Optional Coordinator Integrations**:
  - Antigravity CLI -> Herdr dynamic session title sync (`agy-title.js` / `agy-title.py`) and minimal `hc` + read-only `git` permission allowlist (auto-skipped for `gpt-only`, backs up `settings.json.bak`).
  - `gpt-only` / Codex coordinator minimal `hc` collaboration execpolicy rule (`~/.codex/rules/herdr-multi-model-kit.rules`, excludes `server`/`exec`/`file`).
- **9 Standardized Herdr Templates** (`herdr-templates/`): explicit model, reasoning effort (no `xhigh`), Fast tier, `--no-daemon`, and read-only/workspace-write sandbox bindings (`codex-impl`, `codex-impl-high`, `codex-review`, `codex-review-high`, `codex-arch`, `codex-search`, `claude-review`, `agy-hydrogen-review`, `grok-review`).
- **Herdr Orchestration Helper Scripts** (`scripts/`):
  - `hc-spawn.ps1` / `hc-spawn.sh`: auto-spill long/multi-line prompts (>300 chars or multiline) to temp brief files + 3-step `hc keys enter` fallback with explicit `[STUCK]` exit code `10`.
  - `hc-send.ps1` / `hc-send.sh`: turn-aware follow-up message delivery with auto-spill and Enter recovery.
  - `hc-handoff.ps1` / `hc-handoff.sh`: live Git + active `hc` pane collection into a 15-line handoff snapshot with optional `-OpenTab` / `--open-tab` coordinator launch.
- **Global Skill & Reference Templates** (`skills/hc-multi-model-dev/`): bounded `SKILL.md` (<=120 lines), implementer/reviewer/diagnostics/blast-radius/handoff briefs, universal & embedded `AGENTS.md` starter templates, and full guide (`docs/USAGE.md`).
- **Automated Governance & 3-OS CI**: `check_sanitize.py`, `check_kit_integrity.py` (no BOM, pure ASCII `.ps1`, `100755` `.sh` mode, template & SemVer/Changelog validation), `check_release_version.py` (automatic SemVer bump & Changelog decision engine), `.githooks`, and GitHub Actions matrix (`ubuntu-latest`, `macos-latest`, `windows-latest`).
