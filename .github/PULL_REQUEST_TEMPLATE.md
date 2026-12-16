## Summary / 变更摘要

<!-- Concise summary of what changed and why -->

## Verification Checklist / 门禁自查

- [ ] `python3 scripts/check_sanitize.py --all --check-git-author` passed
- [ ] `python3 scripts/check_kit_integrity.py` passed (no BOM, pure ASCII `.ps1`, `100755` `.sh`, `SKILL.md <= 120` lines)
- [ ] `python3 scripts/check_release_version.py` checked (and bilingual `CHANGELOG.md` updated if user-facing)
- [ ] Shell syntax (`bash -n`) and Windows PowerShell 5.1 AST parse verified (if scripts touched)
- [ ] Docs synced (`README.md` / `README.en.md` / `docs/USAGE.md` / `AGENTS.md`) where applicable
