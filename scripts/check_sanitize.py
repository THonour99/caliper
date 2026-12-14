#!/usr/bin/env python3
"""
Pre-commit / pre-push / CI sanitization gate for herdr-multi-model-kit.

Blocks accidental leaks of:
  1. Forbidden local/secret filenames (.env, config.toml, *.local.*, keys)
  2. Real OS home paths (C:\\Users\\<name>, /Users/<name>, /home/<name>)
  3. Non-system local Windows drive paths (D:\\ .. Z:\\)
  4. API tokens, private keys, and credentials
  5. Private intranet Git URLs / private RFC1918 IP addresses
  6. Custom local blocklist words from `.sanitize-blocklist.local` (gitignored)
  7. Git commit author name/email matching the local blocklist (--check-git-author)

Lines containing `sanitize-allow` are explicitly skipped for documented examples.
"""

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent

FORBIDDEN_NAME_PATTERNS = [
    re.compile(r"(^|/)config\.toml$", re.IGNORECASE),
    re.compile(r"(^|/)\.env(\..+)?$", re.IGNORECASE),
    re.compile(r"\.local(\.[^/]+)?$", re.IGNORECASE),
    re.compile(r"(^|/)settings\.local\.json$", re.IGNORECASE),
    re.compile(r"\.(pem|key|p12|pfx)$", re.IGNORECASE),
]

CONTENT_RULES = [
    (
        "OS_USER_HOME_WIN",
        re.compile(
            r"[A-Za-z]:\\Users\\(?!<user>|YourName|username|example)[A-Za-z0-9._-]+",
            re.IGNORECASE,
        ),
    ),
    (
        "OS_USER_HOME_UNIX",
        re.compile(
            r"(?<!\w)/(?:Users|home)/(?!<user>|yourname|username|example)[A-Za-z0-9._-]+",
        ),
    ),
    (
        "LOCAL_DRIVE_PATH",
        re.compile(r"(?<![A-Za-z0-9_])[D-Z]:\\[^\s\"'`<>]+"),
    ),
    (
        "SECRET_TOKEN",
        re.compile(
            r"\b(?:ghp_[A-Za-z0-9]{20,}|gho_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}"
            r"|sk-[A-Za-z0-9_-]{20,}|xai-[A-Za-z0-9_-]{20,}"
            r"|AIza[0-9A-Za-z\-_]{35}|AKIA[0-9A-Z]{16})\b"
        ),
    ),
    (
        "PRIVATE_KEY_HEADER",
        re.compile(r"-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----"),
    ),
    (
        "PRIVATE_GIT_URL",
        re.compile(r"git@(?!github\.com:|example\.com:)[A-Za-z0-9._-]+:[A-Za-z0-9._/-]+"),
    ),
    (
        "PRIVATE_IP",
        re.compile(
            r"\b(?:10\.\d{1,3}\.\d{1,3}\.\d{1,3}"
            r"|192\.168\.\d{1,3}\.\d{1,3}"
            r"|172\.(?:1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3})\b"
        ),
    ),
]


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


def load_local_blocklist():
    path = REPO_ROOT / ".sanitize-blocklist.local"
    if not path.is_file():
        return []
    terms = []
    for raw in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("re:"):
            terms.append((line, re.compile(line[3:], re.IGNORECASE)))
        else:
            terms.append((line, re.compile(re.escape(line), re.IGNORECASE)))
    return terms


def collect_files(staged_only):
    if staged_only:
        rc, out = run_git(["diff", "--cached", "--name-only", "--diff-filter=ACM"])
        if rc == 0 and out:
            return [line for line in out.splitlines() if line]
        return []

    rc, out = run_git(["ls-files"])
    if rc == 0 and out:
        files = [line for line in out.splitlines() if line]
    else:
        files = []
        for p in REPO_ROOT.rglob("*"):
            if p.is_file() and ".git" not in p.parts:
                files.append(p.relative_to(REPO_ROOT).as_posix())
    return files


def check_git_author(blocklist):
    findings = []
    for key in ("user.name", "user.email"):
        rc, val = run_git(["config", key])
        if rc != 0 or not val:
            continue
        for term, pat in blocklist:
            if pat.search(val):
                findings.append(
                    f"[GIT_AUTHOR] git config {key} matches local blocklist term (redacted)."
                )
    return findings


def scan_files(files, blocklist):
    findings = []
    self_rel = Path(__file__).resolve().relative_to(REPO_ROOT).as_posix()

    for rel in files:
        norm = rel.replace("\\", "/")
        for pat in FORBIDDEN_NAME_PATTERNS:
            if pat.search(norm):
                findings.append(f"[FORBIDDEN_FILE] {norm}")

        full = REPO_ROOT / norm
        if not full.is_file():
            continue
        try:
            data = full.read_bytes()
        except OSError as exc:
            findings.append(f"[READ_ERROR] {norm}: {exc}")
            continue

        if b"\x00" in data[:4096]:
            continue  # Skip binary files

        text = data.decode("utf-8", errors="replace")
        for lineno, line in enumerate(text.splitlines(), 1):
            if "sanitize-allow" in line:
                continue
            if norm == self_rel:
                # Only apply custom local blocklist to the gate script itself
                for _, pat in blocklist:
                    if pat.search(line):
                        findings.append(
                            f"[LOCAL_BLOCKLIST] {norm}:{lineno} (matched local blocklist)"
                        )
                continue

            for rule_name, pat in CONTENT_RULES:
                if pat.search(line):
                    findings.append(f"[{rule_name}] {norm}:{lineno}: {line.strip()[:120]}")
            for _, pat in blocklist:
                if pat.search(line):
                    findings.append(
                        f"[LOCAL_BLOCKLIST] {norm}:{lineno} (matched local blocklist)"
                    )
    return findings


def main():
    parser = argparse.ArgumentParser(description="Sanitization & secret-leak gate.")
    parser.add_argument("--staged", action="store_true", help="Scan staged files only.")
    parser.add_argument("--all", action="store_true", help="Scan all tracked/repo files.")
    parser.add_argument(
        "--check-git-author",
        action="store_true",
        help="Validate git user.name/user.email against local blocklist.",
    )
    args = parser.parse_args()

    blocklist = load_local_blocklist()
    files = collect_files(staged_only=args.staged and not args.all)

    findings = []
    if args.check_git_author:
        findings.extend(check_git_author(blocklist))
    findings.extend(scan_files(files, blocklist))

    if findings:
        print(f"[FAIL] Sanitization gate blocked ({len(findings)} finding(s)):")
        for item in findings:
            print("  -", item)
        return 1

    bl_note = f", local blocklist: {len(blocklist)} terms" if blocklist else ""
    print(f"[PASS] Sanitization gate clean ({len(files)} file(s) scanned{bl_note}).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
