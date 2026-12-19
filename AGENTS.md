# AGENTS.md — `caliper`

## 0. Design principles

Caliper is a lightweight toolkit for multi-model software development in Herdr.
Its goal is to help developers ship reliable changes with less manual coordination.

> **Will this make collaboration between models more efficient or improve the quality of the software they deliver?**

Ask this before adding any feature, script, rule, or dependency.

Start with a concrete problem. Weigh the expected benefit against the time, context, and maintenance the change costs.
If the benefit is unclear, simplify the design, reuse what exists, or leave it out.

- Use Herdr's native support for running agents, sending messages, tracking state, and waiting for results.
- Give models clear goals and necessary constraints, then let them choose how to implement the change.
- Add another agent when parallel work or an independent perspective justifies the coordination cost.
- Prefer a concise instruction or role template when it solves the problem reliably.
- Match safeguards to demonstrated risks and keep project-specific rules in the target repository.
- Judge results by the actual changes and fresh verification evidence, including what remains untested.
- As Herdr and models improve, retire scripts and rules that no longer earn their keep.

Use these principles to guide judgment. They require no separate checklist, report, or CI gate.

## 1. Hard Invariants (≤ 15 items)
1. **Zero BOM & Pure ASCII `.ps1`**: No UTF-8 BOM in scripts/templates/SKILL.md; `install.ps1` must remain 100% pure ASCII (prevents Windows PowerShell 5.1 parse failures).
2. **Executable Unix Scripts**: `install.sh` must be tracked in Git with mode `100755` (`git update-index --chmod=+x <file>`) and remain compatible with both GNU (Linux) and BSD (macOS) `grep`/`sed`.
3. **Zero Sensitive Leaks**: Never commit real OS user paths, non-system Windows drive paths, private IPs, tokens, or local blocklist terms (enforced by `scripts/check_sanitize.py`).
4. **Bounded Global Skills**: `skills/caliper/SKILL.md` and `skills/caliper-init/SKILL.md` must each stay `<= 120` lines; project-specific rules never enter global files.
5. **Explicit Template Safety**: Every `herdr-templates/*.md` must pass `scripts/check_kit_integrity.py` (no outer quotes on `name`/`description`, explicit `--no-daemon`, `model_reasoning_effort`, and sandbox/plan flags; never default to `xhigh`).
6. **Non-Destructive Installers**: `install.ps1` / `install.sh` must back up `settings.json` to `.bak` before edits, stay idempotent on re-runs, never create `.gemini` for `gpt-only`, and clean only kit-managed files on uninstall.
7. **SemVer & Bilingual Changelog Discipline**: `VERSION` (SemVer `X.Y.Z`) and bilingual (`中文` + `English`) `CHANGELOG.md` (`Keep a Changelog`) are the single release source of truth. Before delivery, run `python scripts/check_release_version.py` to judge whether changes since the latest `vX.Y.Z` tag require a bump (`BREAKING` -> `MAJOR`, `feat` -> `MINOR`, runtime `fix/perf/refactor` -> `PATCH`, `docs/chore/ci/test` only -> `NONE`); when releasing, update `VERSION` + bilingual `CHANGELOG.md` in the same round and push annotated tag `vX.Y.Z` (which triggers `.github/workflows/release.yml` to publish the GitHub Release) only after explicit user approval.

## 2. Objective Verification Gates (Run gates matching touched paths; run all applicable gates before delivery and report raw results)
- Integrity: `python scripts/check_kit_integrity.py` -> PASS (exit 0)
- Sanitization: `python scripts/check_sanitize.py --all --check-git-author` -> PASS (exit 0)
- Release check: `python scripts/check_release_version.py` -> inspect recommended bump & CHANGELOG sync
- Shell syntax (when `install.sh` touched): `bash -n install.sh` -> exit 0
- Windows PS 5.1 AST parse (when `install.ps1` touched): `powershell.exe -NoProfile` `Parser::ParseFile` on `install.ps1` -> 0 errors

## 3. High-Risk Paths (Require high-rigor implementation + independent clean-room read-only review, preferring cross-vendor review when available)
- `install.ps1`, `install.sh`
- `scripts/check_sanitize.py`, `scripts/check_kit_integrity.py`
- `.github/workflows/sanitize-gate.yml`, `.github/workflows/release.yml`, `.githooks/*`

## 4. Doc Sync Map (Code path touched -> update right-hand doc in the SAME round)
- `install.ps1` / `install.sh` -> `README.md`, `docs/USAGE.md`, `CHANGELOG.md` (`[Unreleased]` or new release section)
- `skills/caliper/**` / `skills/caliper-init/**` / `roles/*.md` / `herdr-templates/*.md` -> `README.md`, `README.en.md`, `docs/USAGE.md`, `CHANGELOG.md`
- `VERSION` bump -> `CHANGELOG.md` (`## [X.Y.Z] - YYYY-MM-DD`) + annotated Git tag `vX.Y.Z`

## 5. Collaboration & Git Hygiene
- For explicit implementation/fix requests, complete scoped edits and matching verification end-to-end; keep read-only/analysis requests strictly read-only.
- Require explicit user approval before `git commit/push`, version tag release, or out-of-scope edits.
- Commit format: `<type>: <concise summary>` (single-line title); stage explicitly (`git add <paths>`), never `git add -A` / `git add .`.
- Excluded from Git: `.sanitize-blocklist.local`, local secrets, and temp outputs.
