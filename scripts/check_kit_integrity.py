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

import re
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
MAX_SKILL_LINES = 120
TEMPLATE_ROLES = {
    "codex-search": "researcher", "codex-arch": "architect",
    "codex-impl": "engineer", "codex-impl-high": "engineer", "codex-verify": "verifier",
    "codex-review": "reviewer", "codex-review-high": "reviewer", "grok-review": "reviewer",
    "claude-review": "reviewer", "agy-hydrogen-review": "reviewer",
}


def check_no_bom(errors):
    targets = [
        REPO_ROOT / "VERSION",
        REPO_ROOT / "CHANGELOG.md",
        REPO_ROOT / "install.ps1",
        REPO_ROOT / "install.sh",
        *sorted((REPO_ROOT / "skills").glob("*/SKILL.md")),
        *sorted((REPO_ROOT / "scripts").glob("*.py")),
        *sorted((REPO_ROOT / "scripts").glob("*.ps1")),
        *sorted((REPO_ROOT / "scripts").glob("*.sh")),
        *sorted((REPO_ROOT / "herdr-templates").glob("*.md")),
        *sorted((REPO_ROOT / "roles").glob("*.md")),
        *sorted((REPO_ROOT / "skills/caliper/references").rglob("*.md")),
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
    for name in sorted(TEMPLATE_ROLES.keys() - {p.stem for p in files}):
        errors.append(f"[TEMPLATE] Missing herdr-templates/{name}.md")
    for role in sorted(set(TEMPLATE_ROLES.values())):
        path = REPO_ROOT / "roles" / f"{role}.md"
        body = path.read_text(encoding="utf-8") if path.is_file() else ""
        if "caliper-role:" in body or not all(word in body for word in ("completed", "partial", "blocked")):
            errors.append(f"[ROLE] Missing or invalid role body or result states in roles/{role}.md")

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

        role = TEMPLATE_ROLES.get(path.stem)
        marker = f"<!-- caliper-role: {role} -->\n"
        if not role or text.count("caliper-role:") != 1 or not text[m.end():].endswith("\n" + marker):
            errors.append(f"[TEMPLATE] {rel}: expected one final role marker for {role}.")
        # Check role permissions without duplicating the templates' model choices.
        cmd = fields.get("command", "")
        provider = path.stem.split("-", 1)[0]
        if provider == "codex":
            sandbox = "workspace-write" if role in ("engineer", "verifier") else "read-only"
            modes = re.findall(r"(?:^|\s)(?:--sandbox|-s)(?:=|\s+)(\S+)", cmd)
            if modes != [sandbox]:
                errors.append(f"[TEMPLATE] {rel}: expected one {sandbox} sandbox.")
        effort_option = {"codex": "model_reasoning_effort", "grok": "--reasoning-effort", "claude": "--effort"}
        if provider in effort_option:
            levels = re.findall(rf"(?:^|\s){effort_option[provider]}(?:=|\s+)(\S+)", cmd)
            if len(levels) != 1 or levels[0] not in ("low", "medium", "high"):
                errors.append(f"[TEMPLATE] {rel}: expected one explicit effort level (low, medium or high).")
        required = {
            "codex": ("--no-daemon", "-m", "-c service_tier=priority"),
            "grok": ("--no-subagents", "--no-memory", "--permission-mode plan"),
            "claude": ("--permission-mode plan", "--disallowedTools Agent,Edit,Write,NotebookEdit"),
            "agy": ("--mode plan", "--model"),
        }
        if not cmd.startswith(provider + " ") or any(
            f" {flag} " not in f" {cmd} " for flag in required.get(provider, ())
        ):
            errors.append(f"[TEMPLATE] {rel}: missing required {provider} launch options.")
        if path.stem == "agy-hydrogen-review" and "NO SHELL COMMANDS" not in text[m.end():]:
            errors.append(f"[TEMPLATE] {rel}: missing no-shell restriction.")


def check_skill_cap(errors):
    for skill_name in ("caliper", "caliper-init"):
        skill = REPO_ROOT / "skills" / skill_name / "SKILL.md"
        if not skill.is_file():
            errors.append(f"[SKILL] skills/{skill_name}/SKILL.md not found.")
            continue
        text = skill.read_text(encoding="utf-8")
        lines = text.splitlines()
        if len(lines) > MAX_SKILL_LINES:
            errors.append(
                f"[SKILL_CAP] skills/{skill_name}/SKILL.md has {len(lines)} lines, exceeding hard cap of {MAX_SKILL_LINES}."
            )
        m = re.match(r"^---\r?\n(.*?)\r?\n---\r?\n", text, re.DOTALL)
        if not m:
            errors.append(f"[SKILL] skills/{skill_name}/SKILL.md missing YAML frontmatter block.")
            continue
        fields = {}
        for line in m.group(1).splitlines():
            if ":" in line:
                k, v = line.split(":", 1)
                fields[k.strip()] = v.strip()
        if fields.get("name") != skill_name:
            errors.append(
                f"[SKILL] skills/{skill_name}/SKILL.md frontmatter name '{fields.get('name')}' != '{skill_name}'."
            )
        desc = fields.get("description", "")
        if not desc:
            errors.append(f"[SKILL] skills/{skill_name}/SKILL.md missing frontmatter 'description'.")
        elif skill_name == "caliper-init" and ("/caliper-init" not in desc or "$caliper-init" not in desc):
            errors.append(
                "[SKILL] skills/caliper-init/SKILL.md description should advertise '/caliper-init' and '$caliper-init'."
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


def main():
    errors = []
    check_no_bom(errors)
    check_ps1_ascii(errors)
    check_sh_exec_mode(errors)
    check_version_and_changelog(errors)
    check_templates(errors)
    check_skill_cap(errors)

    if errors:
        print(f"[FAIL] Kit integrity check failed ({len(errors)} issue(s)):")
        for e in errors:
            print("  -", e)
        return 1

    print("[PASS] Kit integrity check clean (no BOM, valid templates, SKILL.md within cap).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
