# Contributing to `herdr-multi-model-kit`

Thanks for your interest in contributing! This repository is self-hosted under its own [AGENTS.md](AGENTS.md) invariants—please read it before opening a pull request.

## Quick Setup

```bash
git clone https://github.com/THonour99/herdr-multi-model-kit.git
cd herdr-multi-model-kit
git config core.hooksPath .githooks
```

## Non-Negotiable Rules

1. **Zero BOM & Pure ASCII `.ps1`**: Never commit UTF-8 BOM; keep `install.ps1` and `scripts/*.ps1` 100% ASCII so Windows PowerShell 5.1 never fails to parse them.
2. **Executable Unix Scripts**: Keep `install.sh` and `scripts/*.sh` tracked with Git mode `100755` (`git update-index --chmod=+x <file>`) and compatible with both GNU (Linux) and BSD (macOS) tools.
3. **Zero Sensitive Leaks**: Never commit real user home paths, non-system drive paths, private IPs, tokens, or project-specific secrets.
4. **Bounded Global Skill**: Keep `skills/hc-multi-model-dev/SKILL.md` at `<= 120` lines.

## Required Local Checks Before PR

Run all checks locally and include the results in your PR:

```bash
python3 scripts/check_sanitize.py --all --check-git-author
python3 scripts/check_kit_integrity.py
python3 scripts/check_release_version.py
bash -n install.sh scripts/hc-spawn.sh scripts/hc-send.sh scripts/hc-handoff.sh
```

On Windows, also verify PowerShell 5.1 AST parsing for `install.ps1` and `scripts/*.ps1` (also enforced by CI).

## Commit & Release Convention

- Use single-line Conventional Commit titles: `<type>: <concise summary>` (`feat`, `fix`, `perf`, `refactor`, `docs`, `ci`, `chore`, `test`).
- For user-facing runtime changes (`install.*`, `scripts/hc-*`, `skills/**`, `herdr-templates/**`), add bilingual (Chinese + English) entries under `CHANGELOG.md` (`[Unreleased]` for PRs; maintainers cut `VERSION` bumps and `vX.Y.Z` tags).
