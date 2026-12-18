#!/usr/bin/env python3
"""
Deterministic SemVer & Changelog release advisor / gate for caliper.

Inspects commits since the latest `vX.Y.Z` Git tag using Conventional Commits:
  - BREAKING CHANGE or `<type>!:` -> MAJOR
  - `feat` / `feat(...)`          -> MINOR
  - `fix` / `perf` / `refactor` touching runtime deliverables
    (install.*, scripts/hc-*, skills/**, roles/**, herdr-templates/**) -> PATCH
  - Only `docs` / `chore` / `ci` / `test` (or non-deliverable files)  -> NONE

Also validates `VERSION` and `CHANGELOG.md` consistency.
Use `--strict-release` before tagging to fail if `VERSION` or `CHANGELOG.md`
has not been updated for pending user-facing changes.
"""

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
SEMVER_RE = re.compile(r"^(\d+)\.(\d+)\.(\d+)$")
TAG_RE = re.compile(r"^v(\d+)\.(\d+)\.(\d+)$")
COMMIT_RE = re.compile(r"^([a-zA-Z]+)(?:\([^)]*\))?(!)?:\s*(.*)$")

DELIVERABLE_PREFIXES = (
    "install.ps1",
    "install.sh",
    "scripts/hc-",
    "skills/",
    "roles/",
    "herdr-templates/",
)

BUMP_ORDER = {"NONE": 0, "PATCH": 1, "MINOR": 2, "MAJOR": 3}


def run_git(args):
    res = subprocess.run(
        ["git", *args],
        cwd=REPO_ROOT,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    return res.returncode, res.stdout.strip()


def read_version():
    vfile = REPO_ROOT / "VERSION"
    if not vfile.is_file():
        return None, "VERSION file not found."
    text = vfile.read_text(encoding="utf-8").strip()
    if not SEMVER_RE.match(text):
        return None, f"VERSION '{text}' is not valid SemVer (X.Y.Z)."
    return text, None


def latest_semver_tag():
    if not (REPO_ROOT / ".git").exists():
        return None
    rc, out = run_git(["tag", "--list", "v*", "--sort=-v:refname"])
    if rc != 0 or not out:
        return None
    for line in out.splitlines():
        tag = line.strip()
        if TAG_RE.match(tag):
            return tag
    return None


def commits_since(tag):
    if not (REPO_ROOT / ".git").exists():
        return []
    rev_range = f"{tag}..HEAD" if tag else "HEAD"
    rc, out = run_git(["log", rev_range, "--format=%H%x1f%s%x1f%b%x1e"])
    if rc != 0 or not out:
        return []
    commits = []
    for raw in out.split("\x1e"):
        raw = raw.strip()
        if not raw:
            continue
        parts = raw.split("\x1f")
        sha = parts[0].strip()
        subject = parts[1].strip() if len(parts) > 1 else ""
        body = parts[2].strip() if len(parts) > 2 else ""
        _, files_out = run_git(["diff-tree", "--no-commit-id", "--name-only", "-r", "--root", sha])
        files = [f.strip().replace("\\", "/") for f in files_out.splitlines() if f.strip()]
        commits.append({"sha": sha[:7], "subject": subject, "body": body, "files": files})
    return commits


def touches_deliverable(files):
    for f in files:
        for pref in DELIVERABLE_PREFIXES:
            if f == pref or f.startswith(pref):
                return True
    return False


def recommend_bump(commits):
    bump = "NONE"
    reasons = []
    for c in commits:
        subj = c["subject"]
        body = c["body"]
        m = COMMIT_RE.match(subj)
        ctype = m.group(1).lower() if m else ""
        bang = bool(m and m.group(2))
        has_breaking = bang or ("BREAKING CHANGE" in body)

        cand = "NONE"
        if has_breaking:
            cand = "MAJOR"
        elif ctype == "feat":
            cand = "MINOR"
        elif ctype in ("fix", "perf", "refactor") and touches_deliverable(c["files"]):
            cand = "PATCH"

        if BUMP_ORDER[cand] > BUMP_ORDER[bump]:
            bump = cand
        if cand != "NONE":
            reasons.append(f"{c['sha']} [{cand}] {subj}")
    return bump, reasons


def apply_bump(version_str, bump):
    major, minor, patch = (int(x) for x in version_str.split("."))
    if bump == "MAJOR":
        return f"{major + 1}.0.0"
    if bump == "MINOR":
        return f"{major}.{minor + 1}.0"
    if bump == "PATCH":
        return f"{major}.{minor}.{patch + 1}"
    return version_str


def check_changelog(version_str):
    cl_path = REPO_ROOT / "CHANGELOG.md"
    if not cl_path.is_file():
        return False, False, "CHANGELOG.md not found."
    text = cl_path.read_text(encoding="utf-8")
    has_version = bool(re.search(rf"^##\s+\[{re.escape(version_str)}\]", text, re.MULTILINE))
    m_unrel = re.search(r"^##\s+\[Unreleased\]\s*\r?\n(.*?)(?=^##\s+\[|\Z)", text, re.MULTILINE | re.DOTALL)
    has_unreleased_notes = bool(m_unrel and m_unrel.group(1).strip())
    return has_version, has_unreleased_notes, None


def extract_release_notes(version_str):
    cl_path = REPO_ROOT / "CHANGELOG.md"
    if not cl_path.is_file():
        return None, "CHANGELOG.md not found."
    text = cl_path.read_text(encoding="utf-8")
    pattern = re.compile(
        rf"^##\s+\[{re.escape(version_str)}\][^\r\n]*\r?\n(.*?)(?=^##\s+\[|\Z)",
        re.MULTILINE | re.DOTALL,
    )
    m = pattern.search(text)
    if not m:
        return None, f"CHANGELOG.md has no section for version '{version_str}'."
    body = m.group(1).strip()
    if not body:
        return None, f"CHANGELOG.md section '## [{version_str}]' is empty."
    return body, None


def main():
    parser = argparse.ArgumentParser(description="Automatic SemVer bump & Changelog consistency checker.")
    parser.add_argument("--json", action="store_true", help="Output JSON summary.")
    parser.add_argument(
        "--extract-notes",
        metavar="VERSION",
        help="Extract release notes markdown for the given version (e.g. 1.0.0 or v1.0.0) from CHANGELOG.md.",
    )
    parser.add_argument(
        "--strict-release",
        action="store_true",
        help="Fail if pending user-facing commits require a bump not yet reflected in VERSION/CHANGELOG.md.",
    )
    args = parser.parse_args()

    if args.extract_notes:
        ver_arg = args.extract_notes.lstrip("v").strip()
        if not SEMVER_RE.match(ver_arg):
            print(f"[FAIL] Invalid version '{args.extract_notes}' (expected X.Y.Z or vX.Y.Z).", file=sys.stderr)
            return 1
        notes, err = extract_release_notes(ver_arg)
        if err:
            print(f"[FAIL] {err}", file=sys.stderr)
            return 1
        sys.stdout.buffer.write((notes + "\n").encode("utf-8"))
        return 0

    version_str, ver_err = read_version()
    if ver_err:
        print(f"[FAIL] {ver_err}", file=sys.stderr)
        return 1

    has_cl_ver, has_unrel_notes, cl_err = check_changelog(version_str)
    if cl_err:
        print(f"[FAIL] {cl_err}", file=sys.stderr)
        return 1

    tag = latest_semver_tag()
    commits = commits_since(tag)
    bump, reasons = recommend_bump(commits)

    base_ver = tag[1:] if tag else version_str
    next_ver = apply_bump(base_ver, bump) if tag else version_str

    needs_release = False
    if tag is None:
        needs_release = True
        action = f"Initial release: tag v{version_str} once CHANGELOG.md [{version_str}] is ready."
    elif bump == "NONE":
        action = "No release needed (only docs/chore/ci/test changes since latest tag)."
    elif version_str == next_ver and has_cl_ver:
        action = f"Ready to tag v{version_str} (VERSION and CHANGELOG.md already updated)."
    else:
        needs_release = True
        action = f"Bump VERSION {base_ver} -> {next_ver}, add ## [{next_ver}] to CHANGELOG.md, then tag v{next_ver}."

    report = {
        "version": version_str,
        "latest_tag": tag,
        "commits_since_tag": len(commits),
        "recommended_bump": bump,
        "recommended_next_version": next_ver,
        "changelog_has_version": has_cl_ver,
        "changelog_has_unreleased_notes": has_unrel_notes,
        "needs_release_update": needs_release,
        "action": action,
        "trigger_commits": reasons[:10],
    }

    if args.json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print(f"VERSION          : {version_str}")
        print(f"Latest Tag       : {tag or '(none)'}")
        print(f"Commits Since Tag: {len(commits)}")
        print(f"Recommended Bump : {bump} -> {next_ver}")
        print(f"CHANGELOG Entry  : {'OK' if has_cl_ver else 'MISSING'} ([{version_str}])")
        print(f"Action           : {action}")
        if reasons:
            print("Trigger Commits  :")
            for r in reasons[:10]:
                print(f"  - {r}")

    if not has_cl_ver:
        print(f"[FAIL] CHANGELOG.md is missing section '## [{version_str}]'.", file=sys.stderr)
        return 1
    if args.strict_release and tag is not None and bump != "NONE" and version_str != next_ver:
        print(
            f"[FAIL] Pending {bump} changes require VERSION={next_ver} (currently {version_str}).",
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
