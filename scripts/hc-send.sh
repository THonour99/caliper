#!/usr/bin/env bash
set -euo pipefail

NO_SPILL=0
MAX_SPILL_CHARS=300
WAIT_AFTER=0
GUIDE=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-spill) NO_SPILL=1 ;;
    --max-spill-chars) MAX_SPILL_CHARS="${2:?missing value for --max-spill-chars}"; shift ;;
    --wait) WAIT_AFTER=1 ;;
    --guide) GUIDE=1 ;;
    --) shift; break ;;
    *) break ;;
  esac
  shift
done
if (( GUIDE && WAIT_AFTER )); then
  echo '--guide and --wait are mutually exclusive.' >&2
  exit 2
fi
if (( $# != 2 )); then
  echo 'Usage: hc-send.sh [--no-spill] [--max-spill-chars N] [--wait|--guide] <target> <message>' >&2
  exit 2
fi
TARGET="$1"
MESSAGE="$2"

# WindowsApps may expose a python3 placeholder.
PYTHON=""
for candidate in python3 python; do
  if [[ "$("$candidate" -c 'import sys; print(sys.version_info[0], end="")' 2>/dev/null)" == 3 ]]; then
    PYTHON="$candidate"
    break
  fi
done
if [[ -z "$PYTHON" ]]; then echo 'Python 3 required to validate hc JSON.' >&2; exit 10; fi

inspect_response() {
  printf '%s' "$OUT" | "$PYTHON" -c '
import json, sys
sys.stdout.reconfigure(newline="\n")
command, guide, wait, addr = sys.argv[1:]

def fail(message, code=10):
    print("[hc-send] " + message, file=sys.stderr)
    sys.exit(code)

def status(obj):
    if not isinstance(obj, dict):
        fail("Missing hc response object")
    st = obj.get("status")
    if isinstance(st, dict):
        st = st.get("state")
    if obj.get("state") == "finished" or obj.get("reason") == "exit":
        fail("Pane finished", 11)
    if st == "blocked":
        fail("Pane blocked", 9)
    if obj.get("error") is not None or st == "error" or obj.get("exit_code") is not None:
        fail("Failed hc response")
    return st

try:
    d = json.load(sys.stdin.buffer)
except ValueError:
    fail("Invalid hc JSON")
st = status(d)
if command == "get":
    addr = d.get("address")
    if d.get("state") != "live" or not isinstance(addr, str) or not addr.strip():
        fail("Missing live pane address")
    if guide == "0" and st == "working":
        fail("[BUSY] Pane working, message not sent. Use --guide to steer it.")
    if guide == "0" and st not in ("idle", "done"):
        fail("Pane not ready, message not sent")
    print(addr, st, d.get("cwd") or "")
    sys.exit(0)

started = d.get("started")
if d.get("sent", True) is not True or type(started) is not bool or d.get("reason"):
    fail("Invalid delivery response")
if wait == "1":
    w = d.get("wait")
    if not isinstance(w, dict):
        fail("Missing wait response")
    print(json.dumps(w, separators=(",", ":")))
    final = status(w)
    if not started or w.get("reason") == "not_started":
        fail("Start unconfirmed. Inspect with hc read " + addr)
    if not (w.get("reason") == "status" and w.get("ended") is True and final in ("done", "idle")):
        sys.exit(10)
else:
    print(json.dumps(d, separators=(",", ":")))
    if guide == "0" and not started:
        fail("Start unconfirmed. Inspect with hc read " + addr)
' "$1" "$GUIDE" "$WAIT_AFTER" "$ADDR"
}

SPILL=0
if (( ! NO_SPILL )) && [[ "$MESSAGE" == *$'\n'* || "$MESSAGE" == *$'\r'* || ${#MESSAGE} -gt $MAX_SPILL_CHARS ]]; then
  SPILL=1
fi
ADDR="$TARGET"
SEND_ARGS=(send --json)
if (( ! GUIDE || SPILL )); then
  OUT="$(hc get "$TARGET" --json)"
  PRE="$(inspect_response get)"
  read -r ADDR PRE_STATUS PANE_CWD <<< "$PRE"
fi
# hc 0.1.23 rejects --if idle on done and has no --if done. Use one dispatcher per pane.
if (( GUIDE )); then
  SEND_ARGS+=(--if working)
elif [[ "$PRE_STATUS" == idle ]]; then
  SEND_ARGS+=(--if idle)
fi
if (( WAIT_AFTER )); then SEND_ARGS+=(--wait); fi

if (( SPILL )); then
  if [[ "$ADDR" == */* || "$TARGET" == */* ]]; then
    echo 'Remote pane cannot use a local brief. Use --no-spill to send the message inline.' >&2
    exit 10
  fi
  BRIEF_DIR="${TMPDIR:-/tmp}/hc-spawn-briefs"
  if [[ -n "$PANE_CWD" ]] && GIT_DIR_PATH="$(git -C "$PANE_CWD" rev-parse --absolute-git-dir 2>/dev/null)"; then
    BRIEF_DIR="$GIT_DIR_PATH/caliper-briefs"
  fi
  mkdir -p "$BRIEF_DIR"
  find "$BRIEF_DIR" -maxdepth 1 -type f -name '*.md' -mtime +7 -delete 2>/dev/null || true
  SAFE_TARGET="$(printf '%s' "$TARGET" | tr -c 'A-Za-z0-9._-' '_')"
  SPILLED_FILE="$BRIEF_DIR/msg-${SAFE_TARGET}-$(date +%Y%m%d-%H%M%S)-$$.md"
  printf '%s' "$MESSAGE" > "$SPILLED_FILE"
  MESSAGE="Read and execute the follow-up brief at: $SPILLED_FILE"
fi

OUT="$(hc "${SEND_ARGS[@]}" "$ADDR" "$MESSAGE")"
inspect_response send
