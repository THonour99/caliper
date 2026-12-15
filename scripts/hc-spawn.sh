#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 4 ]]; then
  echo "Usage: hc-spawn.sh <name> <cwd> <template> <prompt>" >&2
  exit 2
fi

NAME="$1"
CWD="$2"
TEMPLATE="$3"
PROMPT="$4"

OUT="$(hc run --bg --name "$NAME" --cwd "$CWD" "$TEMPLATE" "$PROMPT")"
JSON_LINE="$(printf '%s\n' "$OUT" | grep -E '^[[:space:]]*\{' | tail -n 1 || true)"

if [[ -z "$JSON_LINE" ]]; then
  printf '%s\n' "$OUT"
  exit 0
fi

# Auto-kick Enter if TUI swallowed trailing submit on template paste
if printf '%s' "$JSON_LINE" | grep -q '"started":false'; then
  ADDR="$(printf '%s' "$JSON_LINE" | sed -n 's/.*"address":"\([^"]*\)".*/\1/p')"
  ADDR="${ADDR:-$NAME}"
  STATE_OUT="$JSON_LINE"
  for attempt in 1 2; do
    sleep 0.7
    hc keys "$ADDR" enter >/dev/null || true
    sleep 1.2
    STATE_OUT="$(hc get "$ADDR")"
    if ! printf '%s' "$STATE_OUT" | grep -q '"state":"idle"'; then
      break
    fi
  done
  printf '%s\n' "$STATE_OUT"
  exit 0
fi

printf '%s\n' "$JSON_LINE"
