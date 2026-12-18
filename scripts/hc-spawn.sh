#!/usr/bin/env bash
set -euo pipefail

NO_SPILL=0
MAX_SPILL_CHARS=300
ROLE=''
TIER=''
WHITELIST=''
ISOLATE=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-spill) NO_SPILL=1; shift ;;
    --isolate) ISOLATE=1; shift ;;
    --max-spill-chars) MAX_SPILL_CHARS="${2:?missing length}"; shift 2 ;;
    --role) ROLE="${2:?missing role}"; shift 2 ;;
    --tier) TIER="${2:?missing tier}"; shift 2 ;;
    --whitelist) WHITELIST="${2:?missing file list}"; shift 2 ;;
    --) shift; break ;;
    *) break ;;
  esac
done
if [[ $# -ne 4 ]]; then
  echo 'Usage: hc-spawn.sh [--no-spill] [--max-spill-chars N] [--role R] [--tier T] [--whitelist CSV] [--isolate] <name> <cwd> <template> <prompt>' >&2
  exit 2
fi
if [[ $ISOLATE == 1 && -z ${WHITELIST//[[:space:]]/} ]]; then
  echo '--isolate requires --whitelist with relative file paths.' >&2
  exit 2
fi
NAME=$1
CWD=$2
TEMPLATE=$3
PROMPT=$4

# WindowsApps may expose a nonfunctional python3 alias.
PYTHON=''
for candidate in python3 python; do
  if [[ "$("$candidate" -c 'import sys; sys.stdout.write(str(sys.version_info[0]))' 2>/dev/null)" == 3 ]]; then
    PYTHON=$candidate
    break
  fi
done
if [[ -z $PYTHON ]]; then echo 'Python 3 required to read hc JSON.' >&2; exit 10; fi

if [[ -z $ROLE ]]; then
  case "$TEMPLATE" in
    *search*) ROLE=search ;;
    *arch*) ROLE=arch ;;
    *review*) ROLE=review ;;
    codex-verify) ROLE=verify ;;
    *impl*) ROLE=impl ;;
    *) ROLE=worker ;;
  esac
fi
if [[ -z $TIER ]]; then
  case "$TEMPLATE" in
    *search*|*grok*) TIER=low ;;
    *high*|*-arch*|*_arch*|arch) TIER=high ;;
    *) TIER=medium ;;
  esac
fi
LABELS=(--label "caliper.role=$ROLE" --label "caliper.tier=$TIER")
if [[ $NO_SPILL == 0 ]] && { [[ $PROMPT == *$'\n'* || $PROMPT == *$'\r'* ]] || [[ ${#PROMPT} -gt $MAX_SPILL_CHARS ]]; }; then
  BRIEF_DIR="${TMPDIR:-/tmp}/hc-spawn-briefs"
  if GIT_DIR_PATH="$(git -C "$CWD" rev-parse --absolute-git-dir 2>/dev/null)"; then
    BRIEF_DIR="$GIT_DIR_PATH/caliper-briefs"
  fi
  mkdir -p "$BRIEF_DIR"
  find "$BRIEF_DIR" -maxdepth 1 -type f -name 'brief-*.md' -mtime +7 -delete 2>/dev/null || true
  SAFE_NAME="$(printf '%s' "$NAME" | tr -c 'A-Za-z0-9._-' '_')"
  BRIEF_FILE="$BRIEF_DIR/brief-${SAFE_NAME}-$(date +%Y%m%d-%H%M%S)-$$.md"
  printf '%s' "$PROMPT" > "$BRIEF_FILE"
  PROMPT="Read the full task brief at: $BRIEF_FILE"
  LABELS+=(--label "caliper.brief=$BRIEF_FILE")
fi
if [[ $ISOLATE == 1 ]]; then
  CWD="$("$PYTHON" "$(dirname "${BASH_SOURCE[0]}")/hc-scope.py" prepare --cwd "$CWD" --whitelist="$WHITELIST")"
  CWD=${CWD%$'\r'}
  [[ -n $CWD && -d $CWD ]] || exit 2
  printf 'CALIPER_SCOPE=%s\n' "$CWD" >&2
fi
if [[ -n $WHITELIST ]]; then
  LABELS+=(--label "caliper.whitelist=$WHITELIST")
  PROMPT="File scope: $WHITELIST. Task: $PROMPT"
fi

OUT="$(hc run --bg --json --name "$NAME" --cwd "$CWD" "${LABELS[@]}" "$TEMPLATE" "$PROMPT")"
printf '%s\n' "$OUT"
printf '%s' "$OUT" | "$PYTHON" -c '
import json, sys
try:
    d = json.load(sys.stdin.buffer)
except ValueError:
    d = None
addr = d.get("address") if isinstance(d, dict) else None
if not isinstance(addr, str) or not addr.strip():
    print("Invalid hc launch receipt. Inspect hc ls before retrying.", file=sys.stderr)
    sys.exit(10)
st = d.get("status")
if isinstance(st, dict):
    st = st.get("state")
first = d.get("first_message")
if d.get("state") == "finished":
    sys.exit(11)
if st == "blocked" or (isinstance(first, dict) and first.get("sent") is False):
    print("Blocked or undelivered. Inspect with hc read", addr, file=sys.stderr)
    sys.exit(9)
if (d.get("state") != "live" or st == "error" or d.get("error") is not None or
        d.get("exit_code") is not None or not isinstance(first, dict) or
        first.get("sent") is not True or first.get("started", True) is not True):
    print("Start unconfirmed. Inspect with hc read", addr, file=sys.stderr)
    sys.exit(10)
'
