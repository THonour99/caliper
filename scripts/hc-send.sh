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

EFFECTIVE_MSG="$MESSAGE"
if [[ "$NO_SPILL" -eq 0 ]] && { [[ "$MESSAGE" == *$'\n'* || "$MESSAGE" == *$'\r'* ]] || [[ "${#MESSAGE}" -gt "$MAX_SPILL_CHARS" ]]; }; then
  BRIEF_DIR="${TMPDIR:-/tmp}/hc-spawn-briefs"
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
  for delay in 0.6 1.0 1.5; do
    sleep "$delay"
    BEFORE="$(last_json "$(hc get "$ADDR" 2>/dev/null || true)")"
    if [[ -n "$BEFORE" ]]; then
      STATE_OUT="$BEFORE"
      if is_started "$BEFORE" "$PRE_TURN"; then
        STARTED=1
        break
      fi
    fi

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
  done

  if [[ "$STARTED" -eq 0 ]]; then
    printf '%s\n' "$STATE_OUT"
    echo "[STUCK] Pane '$ADDR' did not start after 3 Enter retries (turn remained $PRE_TURN). Run 'hc read $ADDR' to inspect, or 'hc keys $ADDR enter' to nudge." >&2
    exit 10
  fi
fi

if [[ "$WAIT_AFTER" -eq 1 ]]; then
  hc wait "$ADDR"
  exit $?
fi

printf '%s\n' "$STATE_OUT"
