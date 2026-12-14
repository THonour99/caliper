#!/usr/bin/env bash
set -euo pipefail

KIT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_SRC="$KIT_ROOT/skills/hc-multi-model-dev"
TPL_SRC="$KIT_ROOT/herdr-templates"

SKILL_DST="$HOME/.agents/skills/hc-multi-model-dev"
TPL_DST="$HOME/.config/herdr-core/templates"

mkdir -p "$SKILL_DST/references" "$TPL_DST"

cp -f "$SKILL_SRC/SKILL.md" "$SKILL_DST/SKILL.md"
cp -f "$SKILL_SRC/references/"*.md "$SKILL_DST/references/"
cp -f "$TPL_SRC/"*.md "$TPL_DST/"

echo "[OK] Installed global skill    -> $SKILL_DST"
echo "[OK] Installed Herdr templates -> $TPL_DST"

for cli in hc codex grok; do
  if command -v "$cli" >/dev/null 2>&1; then
    echo "[OK] CLI $cli -> $(command -v "$cli")"
  else
    echo "[INFO] CLI $cli not found in PATH (optional for grok if using another reviewer)."
  fi
done

if command -v hc >/dev/null 2>&1; then
  echo ""
  echo "Verifying 'hc templates'..."
  hc templates || echo "[WARN] Herdr Core not running yet; open Herdr APP and run 'hc templates' to verify."
fi

echo ""
echo "Done! Open any project in Herdr and ask Antigravity to generate AGENTS.md from hc-multi-model-dev."
