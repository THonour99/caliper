#!/usr/bin/env python3
"""
Kit integrity & anti-regression check for caliper.

Validates:
  1. No UTF-8 BOM in scripts or templates (prevents Windows `irm | iex` parse failure)
  2. All `.ps1` scripts are pure ASCII (prevents Windows PowerShell 5.1 CP936/ANSI parse crashes on BOM-less files)
  3. Every `herdr-templates/*.md` has valid frontmatter (`name`, `description`, `command`)
     without literal outer quotes and with required safety/effort flags
  4. Global `SKILL.md` stays within the 120-line bounded capacity cap
"""

import json
import re
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
MAX_SKILL_LINES = 120


def check_no_bom(errors):
    targets = [
        REPO_ROOT / "VERSION",
        REPO_ROOT / "CHANGELOG.md",
        REPO_ROOT / "install.ps1",
        REPO_ROOT / "install.sh",
        REPO_ROOT / "skills" / "caliper" / "SKILL.md",
        *sorted((REPO_ROOT / "scripts").glob("*.py")),
        *sorted((REPO_ROOT / "scripts").glob("*.ps1")),
        *sorted((REPO_ROOT / "scripts").glob("*.sh")),
        *sorted((REPO_ROOT / "herdr-templates").glob("*.md")),
        *sorted((REPO_ROOT / "herdr-ui").rglob("*.json")),
        *sorted((REPO_ROOT / "herdr-ui").rglob("*.js")),
    ]
    for path in targets:
        if not path.is_file():
            continue
        raw = path.read_bytes()
        if raw.startswith(b"\xef\xbb\xbf"):
            rel = path.relative_to(REPO_ROOT).as_posix()
            errors.append(f"[BOM] {rel} starts with UTF-8 BOM (breaks Windows irm | iex or shebang).")


def check_ps1_ascii(errors):
    ps1_files = [
        REPO_ROOT / "install.ps1",
        *sorted((REPO_ROOT / "scripts").glob("*.ps1")),
    ]
    for path in ps1_files:
        if not path.is_file():
            continue
        raw = path.read_bytes()
        try:
            raw.decode("ascii")
        except UnicodeDecodeError as exc:
            rel = path.relative_to(REPO_ROOT).as_posix()
            errors.append(
                f"[PS1_ASCII] {rel} contains non-ASCII bytes at offset {exc.start} (breaks Windows PowerShell 5.1 without BOM)."
            )


def check_templates(errors):
    tpl_dir = REPO_ROOT / "herdr-templates"
    files = sorted(tpl_dir.glob("*.md"))
    if not files:
        errors.append("[TEMPLATES] No templates found in herdr-templates/.")
        return

    for path in files:
        rel = path.relative_to(REPO_ROOT).as_posix()
        text = path.read_text(encoding="utf-8")
        m = re.match(r"^---\r?\n(.*?)\r?\n---\r?\n", text, re.DOTALL)
        if not m:
            errors.append(f"[TEMPLATE] {rel}: missing YAML frontmatter block.")
            continue

        fields = {}
        for line in m.group(1).splitlines():
            if ":" in line:
                k, v = line.split(":", 1)
                fields[k.strip()] = v.strip()

        for key in ("name", "description", "command"):
            val = fields.get(key, "")
            if not val:
                errors.append(f"[TEMPLATE] {rel}: missing frontmatter field '{key}'.")
                continue
            if key in ("name", "description") and (
                (val.startswith('"') and val.endswith('"'))
                or (val.startswith("'") and val.endswith("'"))
            ):
                errors.append(
                    f"[TEMPLATE] {rel}: '{key}' must not wrap value in outer quotes (hc keeps quotes literally)."
                )

        if fields.get("name") != path.stem:
            errors.append(
                f"[TEMPLATE] {rel}: frontmatter name '{fields.get('name')}' != filename '{path.stem}'."
            )

        cmd = fields.get("command", "")
        if cmd.startswith("codex "):
            if "--no-daemon" not in cmd:
                errors.append(f"[TEMPLATE] {rel}: codex command must include '--no-daemon'.")
            if "model_reasoning_effort=" not in cmd:
                errors.append(f"[TEMPLATE] {rel}: codex command must explicitly pass model_reasoning_effort.")
            if "-c service_tier=priority" not in cmd:
                errors.append(f"[TEMPLATE] {rel}: default codex template must include '-c service_tier=priority'.")
            if any(tag in path.stem for tag in ("review", "arch", "search")):
                if "--sandbox read-only" not in cmd:
                    errors.append(f"[TEMPLATE] {rel}: read-only codex template must include '--sandbox read-only'.")
            elif "--sandbox workspace-write" not in cmd:
                errors.append(f"[TEMPLATE] {rel}: codex impl template must include '--sandbox workspace-write'.")
        elif cmd.startswith("grok "):
            for req in ("--no-subagents", "--no-memory", "--permission-mode plan", "--reasoning-effort"):
                if req not in cmd:
                    errors.append(f"[TEMPLATE] {rel}: grok review template missing '{req}'.")
        elif cmd.startswith("claude "):
            for req in ("--permission-mode plan", "--effort ", "--disallowedTools "):
                if req not in cmd:
                    errors.append(f"[TEMPLATE] {rel}: claude review template missing '{req}'.")
        elif cmd.startswith("agy "):
            if "--model " not in cmd:
                errors.append(f"[TEMPLATE] {rel}: agy template missing '--model '.")
            if any(tag in path.stem for tag in ("review", "arch", "search")) and "--mode plan" not in cmd:
                errors.append(f"[TEMPLATE] {rel}: read-only agy template missing '--mode plan'.")


def check_skill_cap(errors):
    skill = REPO_ROOT / "skills" / "caliper" / "SKILL.md"
    if not skill.is_file():
        errors.append("[SKILL] skills/caliper/SKILL.md not found.")
        return
    lines = skill.read_text(encoding="utf-8").splitlines()
    if len(lines) > MAX_SKILL_LINES:
        errors.append(
            f"[SKILL_CAP] SKILL.md has {len(lines)} lines, exceeding hard cap of {MAX_SKILL_LINES}."
        )


def check_sh_exec_mode(errors):
    if not (REPO_ROOT / ".git").exists():
        return
    try:
        res = subprocess.run(
            ["git", "ls-files", "-s", "--", "install.sh", "scripts/*.sh"],
            cwd=REPO_ROOT,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
    except OSError:
        return
    if res.returncode != 0:
        return
    for line in res.stdout.splitlines():
        parts = line.split()
        if len(parts) < 4:
            continue
        mode, rel = parts[0], parts[3]
        if mode != "100755":
            errors.append(
                f"[SH_MODE] {rel} has Git mode {mode} (expected 100755; run: git update-index --chmod=+x {rel})."
            )


def check_version_and_changelog(errors):
    vfile = REPO_ROOT / "VERSION"
    clfile = REPO_ROOT / "CHANGELOG.md"
    if not vfile.is_file():
        errors.append("[VERSION] Missing root VERSION file.")
        return
    ver = vfile.read_text(encoding="utf-8").strip()
    if not re.match(r"^\d+\.\d+\.\d+$", ver):
        errors.append(f"[VERSION] Invalid SemVer '{ver}' in VERSION (expected X.Y.Z).")
        return
    if not clfile.is_file():
        errors.append("[CHANGELOG] Missing root CHANGELOG.md file.")
        return
    cl_text = clfile.read_text(encoding="utf-8")
    if not re.search(rf"^##\s+\[{re.escape(ver)}\]", cl_text, re.MULTILINE):
        errors.append(f"[CHANGELOG] CHANGELOG.md missing release heading '## [{ver}]'.")


def check_herdr_ui(errors):
    ui_dir = REPO_ROOT / "herdr-ui"
    if not ui_dir.is_dir():
        return
    for jpath in sorted(ui_dir.rglob("*.json")):
        rel = jpath.relative_to(REPO_ROOT).as_posix()
        try:
            json.loads(jpath.read_text(encoding="utf-8"))
        except Exception as exc:
            errors.append(f"[HERDR_UI] {rel}: invalid JSON ({exc}).")


def main():
    errors = []
    check_no_bom(errors)
    check_ps1_ascii(errors)
    check_sh_exec_mode(errors)
    check_version_and_changelog(errors)
    check_templates(errors)
    check_skill_cap(errors)
    check_herdr_ui(errors)

    if errors:
        print(f"[FAIL] Kit integrity check failed ({len(errors)} issue(s)):")
        for e in errors:
            print("  -", e)
        return 1

    print("[PASS] Kit integrity check clean (no BOM, valid templates, SKILL.md within cap).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
