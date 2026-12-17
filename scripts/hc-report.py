"""Publish one optional, coordinator-reported snapshot for the Herdr summary."""

import argparse
import json
import os
import stat
import subprocess
import tempfile
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import quote


def text(value):
    if not value.strip() or len(value) > 512 or any(ord(c) < 32 for c in value):
        raise ValueError("Expected a non-empty single line (up to 512 characters)")
    return value.strip()


def snapshot(args, session):
    data = {
        "schema": 1,
        "session": session,
        "runId": args.run_id,
        "updatedAt": datetime.now(timezone.utc).isoformat(timespec="milliseconds").replace("+00:00", "Z"),
        "goal": text(args.goal),
    }
    if args.stage:
        data["stage"] = text(args.stage)
    if args.review:
        verdict, p0, p1 = args.review
        if not (0 <= int(p0) <= 2147483647 and 0 <= int(p1) <= 2147483647):
            raise ValueError("Invalid review counts")
        data["review"] = {"verdict": text(verdict), "p0": int(p0), "p1": int(p1)}
    gates = {}
    for name, code, evidence in args.gate:
        name = text(name)
        if name in gates:
            raise ValueError("Duplicate gate name")
        result = None if code == "?" else int(code)
        if result is not None and not -(2**31) <= result < 2**32:
            raise ValueError("Invalid exit code")
        gates[name] = {"name": name, "code": result, "evidence": text(evidence)}
    if gates:
        data["gates"] = list(gates.values())
    payload = json.dumps(data, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    if len(payload) > 32768:
        raise ValueError("Report exceeds 32 KiB")
    return payload


def publish(args):
    session = os.environ.get("HC_TERMINAL_ID", "")
    if not session or len(session) > 96 or text(session) != session:
        raise ValueError("Run from the coordinator terminal with HC_TERMINAL_ID set")
    root = subprocess.check_output(["git", "rev-parse", "--absolute-git-dir"], encoding="utf-8").rstrip("\r\n")
    folder = Path(root) / "caliper-runs"
    path = folder / (quote(session, safe="-_.!~*'()") + ".json")
    if args.clear and (args.goal or args.stage or args.review or args.gate):
        raise ValueError("Use --clear with --run-id only")
    if not args.clear:
        payload = snapshot(args, session)
        folder.mkdir(mode=0o700, exist_ok=True)
    # lstat exposes junctions on Windows even before Path.is_junction (Python 3.12).
    for entry, expected in ((folder, stat.S_ISDIR), (path, stat.S_ISREG)):
        try:
            info = entry.lstat()
        except FileNotFoundError:
            if args.clear:
                return
            if entry == folder:
                raise
            break
        redirected = os.name == "nt" and info.st_file_attributes & stat.FILE_ATTRIBUTE_REPARSE_POINT
        if redirected or not expected(info.st_mode):
            raise ValueError("Refusing a redirected or invalid report path")
    else:
        if info.st_size > 32768:
            raise ValueError("Unexpected report size")
        previous = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(previous, dict) or previous.get("schema") != 1 or previous.get("session") != session:
            raise ValueError("Not a Caliper report for this terminal")
        if args.clear:
            if previous.get("runId") != args.run_id:
                raise ValueError("Report belongs to another run")
            path.unlink()
            return

    # Replace a complete snapshot so the UI cannot read half a JSON document.
    temp = tempfile.NamedTemporaryFile(dir=folder, delete=False)
    try:
        with temp:
            temp.write(payload)
        os.replace(temp.name, path)
    finally:
        Path(temp.name).unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run-id", required=True, type=text)
    parser.add_argument("--goal", default="")
    parser.add_argument("--stage")
    parser.add_argument("--review", nargs=3, metavar=("VERDICT", "P0", "P1"))
    parser.add_argument("--gate", action="append", default=[], nargs=3, metavar=("NAME", "EXIT_OR_?", "EVIDENCE"))
    parser.add_argument("--clear", action="store_true", help="Remove this run's snapshot")
    args = parser.parse_args()
    try:
        publish(args)
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
