#!/usr/bin/env bash
set -euo pipefail

NO_SPILL=0
MAX_SPILL_CHARS=300
WAIT_AFTER=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-spill)
      NO_SPILL=1
      shift
      ;;
    --max-spill-chars)
      MAX_SPILL_CHARS="${2:?missing value for --max-spill-chars}"
      shift 2
      ;;
    --wait)
      WAIT_AFTER=1
      shift
      ;;
    --)
      shift
      break
      ;;
    *)
      break
      ;;
  esac
done

if [[ $# -lt 2 ]]; then
  echo "Usage: hc-send.sh [--no-spill] [--max-spill-chars N] [--wait] <target> <message>" >&2
  exit 2
fi

TARGET="$1"
MESSAGE="$2"

last_json() {
  printf '%s\n' "$1" | grep -E '^[[:space:]]*\{' | tail -n 1 || true
}

extract_turn() {
  local t
  t="$(printf '%s' "$1" | sed -n 's/.*"turn":\([0-9][0-9]*\).*/\1/p')"
  printf '%s' "${t:-0}"
}

is_started() {
  local line="$1"
  local prev="$2"
  local cur_turn
  cur_turn="$(extract_turn "$line")"
  if [[ "$cur_turn" -gt "$prev" ]]; then
    return 0
  fi
  if printf '%s' "$line" | grep -Eq '"state":"working"|"status":"working"'; then
    return 0
  fi
  return 1
}

PRE_RAW="$(hc get "$TARGET" 2>/dev/null || true)"
PRE_JSON="$(last_json "$PRE_RAW")"
PRE_TURN="$(extract_turn "$PRE_JSON")"
ADDR="$(printf '%s' "$PRE_JSON" | sed -n 's/.*"address":"\([^"]*\)".*/\1/p')"
ADDR="${ADDR:-$TARGET}"
is_codex_pane_json() {
  local line="$1"
  [[ -z "$line" ]] && return 1
  if command -v python3 >/dev/null 2>&1; then
    printf '%s' "$line" | python3 -c '
import json, sys
try:
    d = json.loads(sys.stdin.read())
except Exception:
    raise SystemExit(1)
tpl = str(d.get("template") or "")
st = d.get("status")
app = str(st.get("app") or "") if isinstance(st, dict) else ""
raise SystemExit(0 if (tpl.startswith("codex") or app == "codex") else 1)
' 2>/dev/null
    return $?
  fi
  printf '%s' "$line" | grep -Eq '"status":\{[^}]*"app":"codex"'
}

is_pane_idle_json() {
  local line="$1"
  [[ -z "$line" ]] && return 1
  if command -v python3 >/dev/null 2>&1; then
    printf '%s' "$line" | python3 -c '
import json, sys
try:
    d = json.loads(sys.stdin.read())
except Exception:
    raise SystemExit(1)
st = d.get("status")
val = str(st.get("state") or "") if isinstance(st, dict) else str(st or "")
raise SystemExit(0 if val == "idle" else 1)
' 2>/dev/null
    return $?
  fi
  printf '%s' "$line" | grep -Eq '"status":\{[^}]*"state":"idle"|"status":"idle"'
}

PANE_CWD="$(printf '%s' "$PRE_JSON" | sed -n 's/.*"cwd":"\([^"]*\)".*/\1/p')"
IS_CODEX_PANE=0
if is_codex_pane_json "$PRE_JSON"; then
  IS_CODEX_PANE=1
fi

resolve_brief_dir() {
  local target_cwd="$1"
  if [[ -n "$target_cwd" ]] && command -v git >/dev/null 2>&1; then
    local gdir
    gdir="$(git -C "$target_cwd" rev-parse --git-dir 2>/dev/null || true)"
    if [[ -n "$gdir" ]]; then
      if [[ "$gdir" != /* ]]; then
        gdir="$(cd "$target_cwd" && cd "$gdir" && pwd)"
      fi
      printf '%s/caliper-briefs' "$gdir"
      return 0
    fi
  fi
  printf '%s/hc-spawn-briefs' "${TMPDIR:-/tmp}"
}

EFFECTIVE_MSG="$MESSAGE"
if [[ "$NO_SPILL" -eq 0 ]] && { [[ "$MESSAGE" == *$'\n'* || "$MESSAGE" == *$'\r'* ]] || [[ "${#MESSAGE}" -gt "$MAX_SPILL_CHARS" ]]; }; then
  BRIEF_DIR="$(resolve_brief_dir "$PANE_CWD")"
  mkdir -p "$BRIEF_DIR"
  find "$BRIEF_DIR" -maxdepth 1 -type f -name '*.md' -mtime +7 -delete 2>/dev/null || true
  SAFE_TARGET="$(printf '%s' "$TARGET" | tr -c 'A-Za-z0-9._-' '_')"
  STAMP="$(date +%Y%m%d-%H%M%S)"
  SPILLED_FILE="$BRIEF_DIR/msg-${SAFE_TARGET}-${STAMP}-$$.md"
  printf '%s' "$MESSAGE" > "$SPILLED_FILE"
  EFFECTIVE_MSG="Read and execute the follow-up brief at: $SPILLED_FILE"
fi

OUT="$(hc send "$ADDR" "$EFFECTIVE_MSG")"
JSON_LINE="$(last_json "$OUT")"
STATE_OUT="${JSON_LINE:-$OUT}"

STARTED=0
if printf '%s' "$JSON_LINE" | grep -q '"started":true' || is_started "$JSON_LINE" "$PRE_TURN"; then
  STARTED=1
fi

if [[ "$STARTED" -eq 0 ]]; then
  if [[ "$IS_CODEX_PANE" -eq 1 ]]; then
    DELAYS=(0.6 1.0 1.5)
  else
    DELAYS=(0.6)
  fi
  for delay in "${DELAYS[@]}"; do
    sleep "$delay"
    BEFORE="$(last_json "$(hc get "$ADDR" 2>/dev/null || true)")"
    CAN_NUDGE=0
    if [[ -n "$BEFORE" ]]; then
      STATE_OUT="$BEFORE"
      if is_started "$BEFORE" "$PRE_TURN"; then
        STARTED=1
        break
      fi
      if [[ "$IS_CODEX_PANE" -eq 1 ]] && is_pane_idle_json "$BEFORE"; then
        CAN_NUDGE=1
      fi
    fi

    if [[ "$CAN_NUDGE" -eq 1 ]]; then
      hc keys "$ADDR" enter >/dev/null || true
      sleep 1.2

      AFTER="$(last_json "$(hc get "$ADDR" 2>/dev/null || true)")"
      if [[ -n "$AFTER" ]]; then
        STATE_OUT="$AFTER"
        if is_started "$AFTER" "$PRE_TURN"; then
          STARTED=1
          break
        fi
      fi
    fi
  done

  if [[ "$STARTED" -eq 0 ]]; then
    printf '%s\n' "$STATE_OUT"
    if [[ "$IS_CODEX_PANE" -eq 1 ]]; then
      echo "[STUCK] Pane '$ADDR' did not start after 3 Enter retries (turn remained $PRE_TURN). Run 'hc read $ADDR' to inspect, or 'hc keys $ADDR enter' to nudge." >&2
    else
      echo "[STUCK] Pane '$ADDR' did not start without auto-Enter on non-codex pane (turn remained $PRE_TURN). Run 'hc read $ADDR' to inspect." >&2
    fi
    exit 10
  fi
fi

if [[ "$WAIT_AFTER" -eq 1 ]]; then
  hc wait "$ADDR"
  exit $?
fi

printf '%s\n' "$STATE_OUT"
