#!/usr/bin/env bash
set -euo pipefail

CWD="$(pwd)"
OBJECTIVE=""
COMPLETED="None"
OPEN_ITEMS="None"
DECISIONS="None"
NEXT_ACTION=""
OUT_FILE=""
OPEN_TAB=0
COORDINATOR="agy"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --cwd)         CWD="${2:?missing --cwd}"; shift 2 ;;
    --objective)   OBJECTIVE="${2:?missing --objective}"; shift 2 ;;
    --completed)   COMPLETED="${2:?missing --completed}"; shift 2 ;;
    --open)        OPEN_ITEMS="${2:?missing --open}"; shift 2 ;;
    --decisions)   DECISIONS="${2:?missing --decisions}"; shift 2 ;;
    --next)        NEXT_ACTION="${2:?missing --next}"; shift 2 ;;
    --out)         OUT_FILE="${2:?missing --out}"; shift 2 ;;
    --open-tab)    OPEN_TAB=1; shift ;;
    --coordinator) COORDINATOR="${2:?missing --coordinator}"; shift 2 ;;
    -h|--help)
      echo "Usage: hc-handoff.sh --objective TEXT --next TEXT [--cwd DIR] [--completed TEXT] [--open TEXT] [--decisions TEXT] [--out FILE] [--open-tab] [--coordinator agy|codex]"
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

if [[ -z "$OBJECTIVE" || -z "$NEXT_ACTION" ]]; then
  echo "Error: --objective and --next are required." >&2
  exit 2
fi

RESOLVED_CWD="$(cd "$CWD" && pwd)"
REPO_NAME="$(basename "$RESOLVED_CWD")"
SAFE_REPO="$(printf '%s' "$REPO_NAME" | tr -c 'A-Za-z0-9._-' '_')"
STAMP="$(date +%Y%m%d-%H%M%S)"
NOW_ISO="$(date '+%Y-%m-%d %H:%M')"

BRANCH="n/a"
HEAD_SHA="n/a"
DIRTY_SUMMARY="unknown"
if command -v git >/dev/null 2>&1; then
  B_OUT="$(git -C "$RESOLVED_CWD" branch --show-current 2>/dev/null || true)"
  H_OUT="$(git -C "$RESOLVED_CWD" rev-parse --short HEAD 2>/dev/null || true)"
  [[ -n "$B_OUT" ]] && BRANCH="$B_OUT"
  [[ -n "$H_OUT" ]] && HEAD_SHA="$H_OUT"
  if ST_OUT="$(git -C "$RESOLVED_CWD" status --short 2>/dev/null | awk '
    NR <= 15 { printf "%s%s", (NR == 1 ? "" : "; "), $0 }
    END { if (NR > 15) printf " (+%d more)", NR - 15 }
  ')"; then
    DIRTY_SUMMARY="${ST_OUT:-clean}"
  fi
fi

PANES_SUMMARY="none"
if command -v hc >/dev/null 2>&1; then
  LS_RAW="$(hc ls --json 2>/dev/null || true)"
  PYTHON=""
  for candidate in python3 python; do
    if [[ "$("$candidate" -c 'import sys; sys.stdout.write(str(sys.version_info[0]))' 2>/dev/null)" == 3 ]]; then
      PYTHON=$candidate
      break
    fi
  done
  if [[ -n "$LS_RAW" && -n "$PYTHON" ]]; then
    ADMIN="$(git -C "$RESOLVED_CWD" rev-parse --absolute-git-dir 2>/dev/null || true)"
    PANES_SUMMARY="$(printf '%s' "$LS_RAW" | "$PYTHON" -c '
import json, os, re, sys
from pathlib import Path
txt = sys.stdin.read()
lines = [l for l in txt.splitlines() if l.lstrip().startswith("{")]
if not lines:
    print("none")
    raise SystemExit
d = json.loads(lines[-1])
cur_parent = os.environ.get("HC_TERMINAL_ID", "")
cur_cwd, admin = sys.argv[1:]
def local(cwd):
    if not cwd:
        return False
    if Path(cwd) == Path(cur_cwd):
        return True
    return admin and Path(cwd).parent == Path(admin) / "caliper-scopes" and re.fullmatch("[a-f0-9]{32}", Path(cwd).name)
live = [
    t for t in d.get("terminals", [])
    if t.get("state") == "live" and (
        (cur_parent and t.get("parent") == cur_parent) or
        ((not cur_parent) and t.get("parent") and local(t.get("cwd")))
    )
]
if not live:
    print("none")
else:
    parts = []
    for t in live:
        addr = t.get("address") or ""
        nm = t.get("name") or t.get("template") or ""
        st = t.get("status") or ""
        lbl = t.get("labels") or {}
        if isinstance(lbl, dict):
            kept = [(k, v) for k, v in lbl.items() if not (k.startswith("alma.") or k.startswith("herdr.") or k == "where")]
        else:
            kept = []
        lbl_str = ("[" + ",".join("{0}={1}".format(k, v) for k, v in kept) + "]") if kept else ""
        parts.append("{0}({1}:{2}){3}".format(addr, nm, st, lbl_str))
    print(", ".join(parts))
' "$RESOLVED_CWD" "$ADMIN" 2>/dev/null || echo "none")"
  fi
fi

if [[ -z "$OUT_FILE" ]]; then
  HANDOFF_DIR="${TMPDIR:-/tmp}/hc-handoffs"
  if command -v git >/dev/null 2>&1; then
    GDIR="$(git -C "$RESOLVED_CWD" rev-parse --git-dir 2>/dev/null || true)"
    if [[ -n "$GDIR" ]]; then
      [[ "$GDIR" != /* ]] && GDIR="$(cd "$RESOLVED_CWD" && cd "$GDIR" && pwd)"
      HANDOFF_DIR="$GDIR/caliper-handoffs"
    fi
  fi
  mkdir -p "$HANDOFF_DIR"
  OUT_FILE="$HANDOFF_DIR/handoff-${SAFE_REPO}-${STAMP}.md"
else
  mkdir -p "$(dirname "$OUT_FILE")"
fi

cat > "$OUT_FILE" <<EOF
## Session Handoff ($NOW_ISO)
- Repo / Branch / HEAD: \`$RESOLVED_CWD\` | \`$BRANCH\` @ \`$HEAD_SHA\`
- Working Tree: $DIRTY_SUMMARY
- Objective: $OBJECTIVE
- Completed (Verified): $COMPLETED
- Open / UNVERIFIED: $OPEN_ITEMS
- Active hc Child Panes: $PANES_SUMMARY
- Key Decisions / Blockers: $DECISIONS
- Next Single Action: $NEXT_ACTION
EOF

echo "HANDOFF_FILE=$OUT_FILE"
cat "$OUT_FILE"

if [[ "$OPEN_TAB" -eq 1 ]]; then
  RESUME_TASK="Read the session handoff snapshot at $OUT_FILE and continue from Next Single Action."
  if command -v herdr-app >/dev/null 2>&1; then
    if [[ "$COORDINATOR" == "codex" ]]; then
      ARGV_JSON='["codex","--no-daemon"]'
    else
      ARGV_JSON='["agy"]'
    fi
    PAYLOAD="$(printf '{"folder":"%s","argv":%s,"task":"%s"}' "$RESOLVED_CWD" "$ARGV_JSON" "$RESUME_TASK")"
    herdr-app do tab.new "$PAYLOAD"
  else
    echo "[WARN] herdr-app not found on PATH; open a new coordinator manually and send: $RESUME_TASK" >&2
  fi
fi
