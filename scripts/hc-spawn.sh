#!/usr/bin/env bash
set -euo pipefail

NO_SPILL=0
MAX_SPILL_CHARS=300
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
    --)
      shift
      break
      ;;
    *)
      break
      ;;
  esac
done

if [[ $# -lt 4 ]]; then
  echo "Usage: hc-spawn.sh [--no-spill] [--max-spill-chars N] <name> <cwd> <template> <prompt>" >&2
  exit 2
fi

NAME="$1"
CWD="$2"
TEMPLATE="$3"
PROMPT="$4"

EFFECTIVE_PROMPT="$PROMPT"
if [[ "$NO_SPILL" -eq 0 ]] && { [[ "$PROMPT" == *$'\n'* || "$PROMPT" == *$'\r'* ]] || [[ "${#PROMPT}" -gt "$MAX_SPILL_CHARS" ]]; }; then
  BRIEF_DIR="${TMPDIR:-/tmp}/hc-spawn-briefs"
  mkdir -p "$BRIEF_DIR"
  find "$BRIEF_DIR" -maxdepth 1 -type f -name '*.md' -mtime +7 -delete 2>/dev/null || true
  SAFE_NAME="$(printf '%s' "$NAME" | tr -c 'A-Za-z0-9._-' '_')"
  STAMP="$(date +%Y%m%d-%H%M%S)"
  BRIEF_FILE="$BRIEF_DIR/brief-${SAFE_NAME}-${STAMP}-$$.md"
  printf '%s' "$PROMPT" > "$BRIEF_FILE"
  EFFECTIVE_PROMPT="Read and strictly follow the full task brief at: $BRIEF_FILE"
fi

OUT="$(hc run --bg --name "$NAME" --cwd "$CWD" "$TEMPLATE" "$EFFECTIVE_PROMPT")"
JSON_LINE="$(printf '%s\n' "$OUT" | grep -E '^[[:space:]]*\{' | tail -n 1 || true)"

if [[ -z "$JSON_LINE" ]]; then
  printf '%s\n' "$OUT"
  exit 0
fi

ADDR="$(printf '%s' "$JSON_LINE" | sed -n 's/.*"address":"\([^"]*\)".*/\1/p')"
ADDR="${ADDR:-$NAME}"

# Surface blocked startup (e.g. new-folder trust dialog) explicitly
if printf '%s' "$JSON_LINE" | grep -q '"sent":false'; then
  printf '%s\n' "$JSON_LINE"
  echo "[BLOCKED] Pane '$ADDR' did not receive first_message (likely trust/permission dialog). Run 'hc read $ADDR' to resolve it first." >&2
  exit 9
fi

is_idle_zero() {
  local line="$1"
  printf '%s' "$line" | grep -q '"state":"idle"' && printf '%s' "$line" | grep -q '"turn":0'
}

# Auto-kick Enter if TUI swallowed trailing submit on template paste
if printf '%s' "$JSON_LINE" | grep -q '"started":false' || is_idle_zero "$JSON_LINE"; then
  STATE_OUT="$JSON_LINE"
  STARTED=0
  for delay in 0.6 1.0 1.5; do
    sleep "$delay"
    BEFORE="$(hc get "$ADDR" 2>/dev/null | grep -E '^[[:space:]]*\{' | tail -n 1 || true)"
    if [[ -n "$BEFORE" ]]; then
      STATE_OUT="$BEFORE"
      if ! is_idle_zero "$BEFORE"; then
        STARTED=1
        break
      fi
    fi

    hc keys "$ADDR" enter >/dev/null || true
    sleep 1.2

    AFTER="$(hc get "$ADDR" 2>/dev/null | grep -E '^[[:space:]]*\{' | tail -n 1 || true)"
    if [[ -n "$AFTER" ]]; then
      STATE_OUT="$AFTER"
      if ! is_idle_zero "$AFTER"; then
        STARTED=1
        break
      fi
    fi
  done

  printf '%s\n' "$STATE_OUT"
  if [[ "$STARTED" -eq 0 ]]; then
    echo "[STUCK] Pane '$ADDR' remained idle (turn=0) after 3 Enter retries. Run 'hc read $ADDR' to inspect, or 'hc keys $ADDR enter' to nudge." >&2
    exit 10
  fi
  exit 0
fi

printf '%s\n' "$JSON_LINE"
