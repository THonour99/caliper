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
  [[ -n $CWD && -d $CWD ]] || exit 2
  printf 'CALIPER_SCOPE=%s\n' "$CWD" >&2
fi
if [[ -n $WHITELIST ]]; then
  LABELS+=(--label "caliper.whitelist=$WHITELIST")
  PROMPT="File scope: $WHITELIST. Task: $PROMPT"
fi

# hc handles readiness and first-message delivery; for codex-* templates stuck idle on
# Windows ConPTY bracketed paste, nudge Enter only while explicitly confirmed idle.
OUT="$(hc run --bg --json --name "$NAME" --cwd "$CWD" "${LABELS[@]}" "$TEMPLATE" "$PROMPT")"

inspect_spawn_json() {
  printf '%s' "$1" | "$PYTHON" -c '
import json, sys
mode, tpl, base_s = sys.argv[1], sys.argv[2], sys.argv[3]
try:
    d = json.load(sys.stdin)
except ValueError:
    print("INVALID")
    sys.exit(0)
if not isinstance(d, dict) or not isinstance(d.get("address"), str) or not d["address"].strip():
    print("INVALID")
    sys.exit(0)
addr = d["address"]
st = d.get("status")
if isinstance(st, dict):
    st = st.get("state")
if d.get("state") == "finished":
    print("EXIT 11 " + addr)
    sys.exit(0)
if mode == "run":
    first = d.get("first_message")
    if st == "blocked" or (isinstance(first, dict) and first.get("sent") is False):
        print("EXIT 9 " + addr)
        sys.exit(0)
    if (d.get("state") != "live" or st == "error" or d.get("error") is not None or
            d.get("exit_code") is not None or not isinstance(first, dict) or
            first.get("sent") is not True):
        print("EXIT 10 " + addr)
        sys.exit(0)
    started = first.get("started", True)
    if not isinstance(started, bool):
        print("EXIT 10 " + addr)
        sys.exit(0)
    if started:
        print("EXIT 0 " + addr)
        sys.exit(0)
    base = first.get("turn") if isinstance(first.get("turn"), int) else (d.get("turn") if isinstance(d.get("turn"), int) else 0)
    if tpl.startswith("codex") and st in (None, "", "idle"):
        print("RETRY " + addr + " " + str(base))
    else:
        print("EXIT 10 " + addr)
else:
    base = int(base_s)
    if st == "blocked":
        print("EXIT 9 " + addr)
        sys.exit(0)
    if st == "error":
        print("EXIT 10 " + addr)
        sys.exit(0)
    turn = d.get("turn") if isinstance(d.get("turn"), int) else 0
    if st in ("working", "done") or turn > base:
        print("EXIT 0 " + addr)
    elif st == "idle":
        print("IDLE " + addr)
    else:
        print("OTHER " + addr)
' "$2" "$TEMPLATE" "${3:-0}"
}

RES="$(inspect_spawn_json "$OUT" run 0)"
KIND="${RES%% *}"
REST="${RES#* }"
case "$KIND" in
  INVALID)
    printf '%s\n' "$OUT"
    echo "Invalid hc launch receipt. Inspect hc ls before retrying." >&2
    exit 10
    ;;
  EXIT)
    CODE="${REST%% *}"
    ADDR="${REST#* }"
    printf '%s\n' "$OUT"
    if [[ "$CODE" == "9" ]]; then
      echo "Blocked or undelivered. Inspect with hc read $ADDR" >&2
    elif [[ "$CODE" == "10" ]]; then
      echo "Start unconfirmed. Do not resend blindly. Inspect with hc read $ADDR" >&2
    fi
    exit "$CODE"
    ;;
  RETRY)
    ADDR="${REST%% *}"
    BASE_TURN="${REST#* }"
    LATEST="$OUT"
    for delay in 0.6 1.0 1.5; do
      "$PYTHON" -c "import time; time.sleep($delay)"
      G_OUT="$(hc get "$ADDR" --json 2>/dev/null || true)"
      if [[ -n "$G_OUT" ]]; then
        G_RES="$(inspect_spawn_json "$G_OUT" get "$BASE_TURN")"
        G_KIND="${G_RES%% *}"
        G_REST="${G_RES#* }"
        [[ "$G_KIND" != "INVALID" ]] && LATEST="$G_OUT"
        if [[ "$G_KIND" == "EXIT" ]]; then
          G_CODE="${G_REST%% *}"
          printf '%s\n' "$LATEST"
          exit "$G_CODE"
        elif [[ "$G_KIND" == "IDLE" ]]; then
          hc keys "$ADDR" enter >/dev/null 2>&1 || true
          "$PYTHON" -c "import time; time.sleep(1.2)"
          A_OUT="$(hc get "$ADDR" --json 2>/dev/null || true)"
          if [[ -n "$A_OUT" ]]; then
            A_RES="$(inspect_spawn_json "$A_OUT" get "$BASE_TURN")"
            A_KIND="${A_RES%% *}"
            A_REST="${A_RES#* }"
            [[ "$A_KIND" != "INVALID" ]] && LATEST="$A_OUT"
            if [[ "$A_KIND" == "EXIT" ]]; then
              A_CODE="${A_REST%% *}"
              printf '%s\n' "$LATEST"
              exit "$A_CODE"
            fi
          fi
        fi
      fi
    done
    printf '%s\n' "$LATEST"
    echo "Start unconfirmed after Enter retries. Inspect with hc read $ADDR" >&2
    exit 10
    ;;
esac
