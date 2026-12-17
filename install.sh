#!/usr/bin/env bash
set -euo pipefail

REPO_SLUG="kovarit/caliper"
REF="${CALIPER_REF:-${HERDR_KIT_REF:-main}}"
PROFILE="${CALIPER_PROFILE:-${HERDR_KIT_PROFILE:-auto}}"
CODEX_MAIN_MODEL="${CALIPER_MAIN_MODEL:-${HERDR_KIT_MAIN_MODEL:-gpt-6.3-astra}}"
CODEX_SEARCH_MODEL="${CALIPER_SEARCH_MODEL:-${HERDR_KIT_SEARCH_MODEL:-gpt-6.3-astra}}"
EXPLICIT_SEARCH=0
[[ -n "${CALIPER_SEARCH_MODEL:-${HERDR_KIT_SEARCH_MODEL:-}}" ]] && EXPLICIT_SEARCH=1
ENABLE_FAST="${CALIPER_FAST:-${HERDR_KIT_FAST:-1}}"
SETUP_AGY_TITLE="${CALIPER_AGY_TITLE:-${HERDR_KIT_AGY_TITLE:-0}}"
SETUP_AGY_ALLOW_HC="${CALIPER_AGY_ALLOW_HC:-${HERDR_KIT_AGY_ALLOW_HC:-0}}"
SETUP_CODEX_ALLOW_HC="${CALIPER_CODEX_ALLOW_HC:-${HERDR_KIT_CODEX_ALLOW_HC:-0}}"
SETUP_CODEX_AGENTS="${CALIPER_CODEX_AGENTS:-0}"
INSTALL_HERDR_UI="${CALIPER_HERDR_UI:-0}"
EXPLICIT_PROFILE=0
[[ -n "${CALIPER_PROFILE:-${HERDR_KIT_PROFILE:-}}" ]] && EXPLICIT_PROFILE=1
EXPLICIT_MAIN=0
[[ -n "${CALIPER_MAIN_MODEL:-${HERDR_KIT_MAIN_MODEL:-}}" ]] && EXPLICIT_MAIN=1
EXPLICIT_FAST=0
[[ -n "${CALIPER_FAST:-${HERDR_KIT_FAST:-}}" ]] && EXPLICIT_FAST=1
EXPLICIT_AGY_TITLE=0
[[ -n "${CALIPER_AGY_TITLE:-${HERDR_KIT_AGY_TITLE:-}}" ]] && EXPLICIT_AGY_TITLE=1
EXPLICIT_AGY_ALLOW=0
[[ -n "${CALIPER_AGY_ALLOW_HC:-${HERDR_KIT_AGY_ALLOW_HC:-}}" ]] && EXPLICIT_AGY_ALLOW=1
EXPLICIT_CODEX_ALLOW=0
[[ -n "${CALIPER_CODEX_ALLOW_HC:-${HERDR_KIT_CODEX_ALLOW_HC:-}}" ]] && EXPLICIT_CODEX_ALLOW=1
EXPLICIT_CODEX_AGENTS=0
[[ -n "${CALIPER_CODEX_AGENTS:-}" ]] && EXPLICIT_CODEX_AGENTS=1
RECONFIGURE=0
NON_INTERACTIVE=0
UNINSTALL=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --profile)
      PROFILE="${2:?missing value for --profile}"
      EXPLICIT_PROFILE=1
      shift 2
      ;;
    --codex-main-model)
      CODEX_MAIN_MODEL="${2:?missing value}"
      EXPLICIT_MAIN=1
      shift 2
      ;;
    --codex-search-model)
      CODEX_SEARCH_MODEL="${2:?missing value}"
      EXPLICIT_SEARCH=1
      shift 2
      ;;
    --ref)
      REF="${2:?missing value}"
      shift 2
      ;;
    --no-fast)
      ENABLE_FAST=0
      EXPLICIT_FAST=1
      shift
      ;;
    --setup-agy-title)
      SETUP_AGY_TITLE=1
      EXPLICIT_AGY_TITLE=1
      shift
      ;;
    --setup-agy-allow-hc)
      SETUP_AGY_ALLOW_HC=1
      EXPLICIT_AGY_ALLOW=1
      shift
      ;;
    --setup-codex-allow-hc)
      SETUP_CODEX_ALLOW_HC=1
      EXPLICIT_CODEX_ALLOW=1
      shift
      ;;
    --setup-codex-agents)
      SETUP_CODEX_AGENTS=1
      EXPLICIT_CODEX_AGENTS=1
      shift
      ;;
    --install-herdr-ui)
      INSTALL_HERDR_UI=1
      shift
      ;;
    --reconfigure)
      RECONFIGURE=1
      shift
      ;;
    --uninstall)
      UNINSTALL=1
      shift
      ;;
    --yes|--non-interactive)
      NON_INTERACTIVE=1
      shift
      ;;
    -h|--help)
      echo "Usage: ./install.sh [--profile auto|grok|claude|gemini-gpt|gpt-only] [--codex-main-model MODEL] [--codex-search-model MODEL] [--no-fast] [--setup-agy-title] [--setup-agy-allow-hc] [--setup-codex-allow-hc] [--setup-codex-agents] [--reconfigure] [--ref BRANCH|TAG] [--uninstall] [--yes]"
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

SKILL_DST="$HOME/.agents/skills/caliper"
LEGACY_SKILL_DST="$HOME/.agents/skills/hc-multi-model-dev"
TPL_DST="$HOME/.config/herdr-core/templates"
HERDR_APP_HOME="${HERDR_APP_HOME:-$HOME/.config/herdr-app}"
MANAGED_HERDR_MODS=(caliper-deck caliper-status caliper-links)
MANAGED_TEMPLATES=(codex-impl.md codex-impl-high.md codex-review.md codex-review-high.md codex-arch.md codex-search.md grok-review.md claude-review.md agy-hydrogen-review.md)

if [[ "$UNINSTALL" -eq 1 ]]; then
  echo "=========================================================="
  echo "  Caliper - Uninstall (Unix)"
  echo "=========================================================="
  echo ""
  if [[ -d "$SKILL_DST" ]]; then
    rm -rf "$SKILL_DST"
    echo "  [REMOVED] Skill -> $SKILL_DST"
  else
    echo "  [SKIP]    Skill not installed ($SKILL_DST)"
  fi
  if [[ -d "$LEGACY_SKILL_DST" ]]; then
    rm -rf "$LEGACY_SKILL_DST"
    echo "  [REMOVED] Legacy skill -> $LEGACY_SKILL_DST"
  fi
  REMOVED=()
  for f in "${MANAGED_TEMPLATES[@]}"; do
    if [[ -f "$TPL_DST/$f" ]]; then
      rm -f "$TPL_DST/$f"
      REMOVED+=("$f")
    fi
  done
  if [[ "${#REMOVED[@]}" -gt 0 ]]; then
    echo "  [REMOVED] Templates -> ${REMOVED[*]}"
  else
    echo "  [SKIP]    No Caliper-managed templates found in $TPL_DST"
  fi
  for rule_name in caliper.rules herdr-multi-model-kit.rules; do
    if [[ -f "$HOME/.codex/rules/$rule_name" ]]; then
      rm -f "$HOME/.codex/rules/$rule_name"
      echo "  [REMOVED] Codex rule -> $HOME/.codex/rules/$rule_name"
    fi
  done
  CODEX_AGENTS_FILE="$HOME/.codex/AGENTS.md"
  if [[ -f "$CODEX_AGENTS_FILE" ]]; then
    TMP_AGENTS="$(mktemp)"
    set +e
    awk '
      /^[[:space:]]*<!-- caliper:start -->[[:space:]]*$/ { if (in_blk) { bad=1; exit 2 } in_blk=1; found=1; next }
      /^[[:space:]]*<!-- caliper:end -->[[:space:]]*$/   { if (!in_blk) { bad=1; exit 2 } in_blk=0; next }
      !in_blk { lines[++n]=$0 }
      END {
        if (bad || in_blk) exit 2
        if (!found) exit 3
        while (n>0 && lines[n] ~ /^[[:space:]]*$/) n--
        for (i=1; i<=n; i++) print lines[i]
      }
    ' "$CODEX_AGENTS_FILE" > "$TMP_AGENTS"
    AWK_RC=$?
    set -e
    if [[ "$AWK_RC" -eq 2 ]]; then
      rm -f "$TMP_AGENTS"
      echo "  [WARN] Unpaired caliper markers in $CODEX_AGENTS_FILE; left untouched to preserve user content."
    elif [[ "$AWK_RC" -eq 3 ]]; then
      rm -f "$TMP_AGENTS"
    elif [[ "$AWK_RC" -eq 0 ]]; then
      if [[ ! -s "$TMP_AGENTS" ]]; then
        rm -f "$CODEX_AGENTS_FILE" "$TMP_AGENTS"
        echo "  [REMOVED] Codex trigger file -> $CODEX_AGENTS_FILE"
      else
        mv "$TMP_AGENTS" "$CODEX_AGENTS_FILE"
        echo "  [REMOVED] Caliper block from -> $CODEX_AGENTS_FILE (user content preserved)"
      fi
    else
      rm -f "$TMP_AGENTS"
    fi
  fi
  if [[ -f "$HERDR_APP_HOME/layouts/caliper.json" ]]; then
    rm -f "$HERDR_APP_HOME/layouts/caliper.json"
    echo "  [REMOVED] Herdr layout -> $HERDR_APP_HOME/layouts/caliper.json"
  fi
  for mod_name in "${MANAGED_HERDR_MODS[@]}"; do
    if [[ -d "$HERDR_APP_HOME/mods/$mod_name" ]]; then
      rm -rf "$HERDR_APP_HOME/mods/$mod_name"
      echo "  [REMOVED] Herdr mod -> $HERDR_APP_HOME/mods/$mod_name"
    fi
  done
  echo ""
  echo "Uninstall complete (your personal config.toml and custom templates were untouched)."
  exit 0
fi

TEMP_DIR=""
cleanup() {
  if [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" ]]; then
    rm -rf "$TEMP_DIR"
  fi
}
trap cleanup EXIT

# Support both local clone (`./install.sh`) and remote one-liner (`curl ... | bash`)
KIT_ROOT=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  CANDIDATE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [[ -f "$CANDIDATE_ROOT/skills/caliper/SKILL.md" ]]; then
    KIT_ROOT="$CANDIDATE_ROOT"
  fi
fi

if [[ -z "$KIT_ROOT" ]]; then
  TEMP_DIR="$(mktemp -d)"
  if [[ "$REF" == refs/* ]]; then
    TAR_URL="https://github.com/$REPO_SLUG/archive/$REF.tar.gz"
  elif [[ "$REF" =~ ^v[0-9]+\.[0-9]+\.[0-9]+ ]]; then
    TAR_URL="https://github.com/$REPO_SLUG/archive/refs/tags/$REF.tar.gz"
  else
    TAR_URL="https://github.com/$REPO_SLUG/archive/$REF.tar.gz"
  fi
  echo "[Bootstrap] Downloading $REPO_SLUG ($REF)..."
  curl -fsSL "$TAR_URL" | tar -xz -C "$TEMP_DIR"
  KIT_ROOT="$(find "$TEMP_DIR" -maxdepth 4 -name SKILL.md -path '*/skills/caliper/SKILL.md' -exec dirname {} \; | head -n 1)"
  if [[ -z "$KIT_ROOT" ]]; then
    echo "[ERROR] Downloaded archive did not contain skills/caliper/SKILL.md" >&2
    exit 1
  fi
  KIT_ROOT="$(cd "$KIT_ROOT/../.." && pwd)"
fi

SKILL_SRC="$KIT_ROOT/skills/caliper"
TPL_SRC="$KIT_ROOT/herdr-templates"

echo "=========================================================="
echo "  Caliper - Guided Installer (Unix)"
echo "=========================================================="
echo ""

has_cmd() { command -v "$1" >/dev/null 2>&1; }

HAS_HC=0;     has_cmd hc && HAS_HC=1
HAS_CODEX=0;  has_cmd codex && HAS_CODEX=1
HAS_GROK=0;   has_cmd grok && HAS_GROK=1
HAS_CLAUDE=0; has_cmd claude && HAS_CLAUDE=1
HAS_AGY=0;    (has_cmd agy || has_cmd antigravity || [[ -d "$HOME/.gemini/antigravity-cli" ]]) && HAS_AGY=1

echo "[Step 1/4] Local CLI Environment Check"
print_status() {
  if [[ "$2" -eq 1 ]]; then
    printf "  [FOUND]   %-18s (%s)\n" "$1" "$3"
  else
    printf "  [MISSING] %-18s (%s)\n" "$1" "$3"
  fi
}
print_status "Herdr (hc)"      "$HAS_HC"     "Required for multi-pane orchestration"
print_status "Codex CLI (GPT)" "$HAS_CODEX"  "Required for codex-* panes"
print_status "Antigravity"     "$HAS_AGY"    "Recommended coordinator (Gemini)"
print_status "Grok CLI"        "$HAS_GROK"   "Optional high-risk reviewer"
print_status "Claude Code CLI" "$HAS_CLAUDE" "Optional high-risk reviewer"
if [[ "$HAS_HC" -eq 0 ]]; then
  echo "  [HINT] Install Herdr APP / herdr-core so 'hc' is available on PATH."
fi
if [[ "$HAS_CODEX" -eq 0 ]]; then
  echo "  [HINT] Install Codex CLI (e.g. 'npm install -g @openai/codex') for codex-* templates."
fi

if [[ "$HAS_AGY" -eq 1 && "$HAS_CODEX" -eq 1 && "$HAS_CLAUDE" -eq 1 ]]; then
  RECOMMENDED="claude"
elif [[ "$HAS_AGY" -eq 1 && "$HAS_CODEX" -eq 1 ]]; then
  RECOMMENDED="gemini-gpt"
elif [[ "$HAS_CODEX" -eq 1 ]]; then
  RECOMMENDED="gpt-only"
else
  RECOMMENDED="gemini-gpt"
fi

# Load saved .kit-config for zero-prompt returning-user upgrades (unless --reconfigure is passed)
CONFIG_FILE="$SKILL_DST/.kit-config"
FAST_UPGRADE=0
SAVED_PROFILE=""
SAVED_MAIN=""
SAVED_SEARCH=""
SAVED_FAST=""
SAVED_AGY_TITLE=""
SAVED_AGY_ALLOW=""
SAVED_CODEX_ALLOW=""
SAVED_CODEX_AGENTS=""
SAVED_INSTALL_HERDR_UI=""
if [[ "$RECONFIGURE" -eq 0 && -f "$CONFIG_FILE" ]]; then
  while IFS='=' read -r k v; do
    v="$(printf '%s' "${v:-}" | tr -d '\r')"
    case "$k" in
      PROFILE)              SAVED_PROFILE="$v" ;;
      CODEX_MAIN_MODEL)     SAVED_MAIN="$v" ;;
      CODEX_SEARCH_MODEL)   SAVED_SEARCH="$v" ;;
      ENABLE_FAST)          SAVED_FAST="$v" ;;
      SETUP_AGY_TITLE)      SAVED_AGY_TITLE="$v" ;;
      SETUP_AGY_ALLOW_HC)   SAVED_AGY_ALLOW="$v" ;;
      SETUP_CODEX_ALLOW_HC) SAVED_CODEX_ALLOW="$v" ;;
      SETUP_CODEX_AGENTS)   SAVED_CODEX_AGENTS="$v" ;;
      INSTALL_HERDR_UI)     SAVED_INSTALL_HERDR_UI="$v" ;;
    esac
  done < "$CONFIG_FILE"
  case "$SAVED_PROFILE" in
    grok|claude|gemini-gpt|gpt-only)
      FAST_UPGRADE=1
      [[ "$EXPLICIT_PROFILE" -eq 0 ]] && PROFILE="$SAVED_PROFILE"
      [[ "$EXPLICIT_MAIN" -eq 0 && -n "$SAVED_MAIN" ]] && CODEX_MAIN_MODEL="$SAVED_MAIN"
      [[ "$EXPLICIT_SEARCH" -eq 0 && -n "$SAVED_SEARCH" ]] && CODEX_SEARCH_MODEL="$SAVED_SEARCH"
      [[ "$EXPLICIT_FAST" -eq 0 && -n "$SAVED_FAST" ]] && ENABLE_FAST="$SAVED_FAST"
      [[ "$EXPLICIT_AGY_TITLE" -eq 0 && -n "$SAVED_AGY_TITLE" ]] && SETUP_AGY_TITLE="$SAVED_AGY_TITLE"
      [[ "$EXPLICIT_AGY_ALLOW" -eq 0 && -n "$SAVED_AGY_ALLOW" ]] && SETUP_AGY_ALLOW_HC="$SAVED_AGY_ALLOW"
      [[ "$EXPLICIT_CODEX_ALLOW" -eq 0 && -n "$SAVED_CODEX_ALLOW" ]] && SETUP_CODEX_ALLOW_HC="$SAVED_CODEX_ALLOW"
      [[ "$EXPLICIT_CODEX_AGENTS" -eq 0 && -n "$SAVED_CODEX_AGENTS" ]] && SETUP_CODEX_AGENTS="$SAVED_CODEX_AGENTS"
      echo ""
      echo "[Fast Upgrade] Reusing saved config (profile=$PROFILE, main=$CODEX_MAIN_MODEL, fast=$( [[ "$ENABLE_FAST" == "0" || "$ENABLE_FAST" == "false" ]] && echo OFF || echo ON )). Pass --reconfigure to change options."
      ;;
  esac
fi

SKIP_PROMPTS=0
[[ "$NON_INTERACTIVE" -eq 1 || "$FAST_UPGRADE" -eq 1 ]] && SKIP_PROMPTS=1

SELECTED="$PROFILE"
if [[ "$SELECTED" == "auto" ]]; then
  if [[ "$SKIP_PROMPTS" -eq 1 || ! -r /dev/tty ]]; then
    SELECTED="$RECOMMENDED"
  else
    echo ""
    echo "[Step 2/4] Select Collaboration Profile (press Enter for recommended)"
    case "$RECOMMENDED" in
      gemini-gpt) DEFAULT_KEY=1 ;;
      claude)     DEFAULT_KEY=2 ;;
      gpt-only)   DEFAULT_KEY=3 ;;
      grok)       DEFAULT_KEY=4 ;;
    esac
    echo "  [1] Antigravity (Gemini) + Codex (GPT)              $( [[ "$RECOMMENDED" == "gemini-gpt" ]] && echo "(Recommended)" )"
    echo "  [2] Antigravity (Gemini) + Codex (GPT) + Claude     $( [[ "$RECOMMENDED" == "claude" ]] && echo "(Recommended)" )"
    echo "  [3] Codex (GPT) only                                $( [[ "$RECOMMENDED" == "gpt-only" ]] && echo "(Recommended)" )"
    echo "  [4] Antigravity (Gemini) + Codex (GPT) + Grok       [Optional compat; grok low ~2-3m]"
    read -r -p "Choose [1-4] (default $DEFAULT_KEY): " CHOICE </dev/tty
    CHOICE="${CHOICE:-$DEFAULT_KEY}"
    case "$CHOICE" in
      1) SELECTED="gemini-gpt" ;;
      2) SELECTED="claude" ;;
      3) SELECTED="gpt-only" ;;
      4) SELECTED="grok" ;;
      *) echo "  Invalid choice '$CHOICE', using recommended: $RECOMMENDED"; SELECTED="$RECOMMENDED" ;;
    esac

    read -r -p "Enable Codex Fast mode (-c service_tier=priority, ~2x quota)? [Y/n]: " FAST_ANS </dev/tty
    if [[ "$FAST_ANS" =~ ^[Nn] ]]; then
      ENABLE_FAST=0
    fi

    read -r -p "Codex main model (default: $CODEX_MAIN_MODEL): " CUSTOM_MAIN </dev/tty
    if [[ -n "$CUSTOM_MAIN" ]]; then
      CODEX_MAIN_MODEL="$CUSTOM_MAIN"
      [[ "$EXPLICIT_SEARCH" -eq 0 ]] && CODEX_SEARCH_MODEL="$CODEX_MAIN_MODEL"
    fi
    read -r -p "Codex fast-search model (default: $CODEX_SEARCH_MODEL): " CUSTOM_SEARCH </dev/tty
    [[ -n "$CUSTOM_SEARCH" ]] && CODEX_SEARCH_MODEL="$CUSTOM_SEARCH"
  fi
fi

FAST_LABEL="ON"
[[ "$ENABLE_FAST" == "0" || "$ENABLE_FAST" == "false" ]] && FAST_LABEL="OFF (Standard)"
echo ""
echo "  -> Selected profile : $SELECTED"
echo "  -> Codex models     : main=$CODEX_MAIN_MODEL, search=$CODEX_SEARCH_MODEL, fast=$FAST_LABEL"

echo ""
echo "[Step 3/4] Installing Global Skill & Herdr Templates..."
KIT_VERSION="unknown"
[[ -f "$KIT_ROOT/VERSION" ]] && KIT_VERSION="$(tr -d '\r\n' < "$KIT_ROOT/VERSION")"
IS_UPGRADE=0
PREV_VERSION=""
if [[ -f "$SKILL_DST/SKILL.md" || -d "$LEGACY_SKILL_DST" ]]; then
  IS_UPGRADE=1
  if [[ -f "$SKILL_DST/.kit-version" ]]; then
    PREV_VERSION="$(tr -d '\r\n' < "$SKILL_DST/.kit-version")"
  elif [[ -f "$LEGACY_SKILL_DST/.kit-version" ]]; then
    PREV_VERSION="$(tr -d '\r\n' < "$LEGACY_SKILL_DST/.kit-version")"
  else
    PREV_VERSION="pre-1.0.2"
  fi
  if [[ -d "$LEGACY_SKILL_DST" ]]; then
    rm -rf "$LEGACY_SKILL_DST"
    echo "  [MIGRATE] Removed legacy skill 'hc-multi-model-dev' ($PREV_VERSION) -> installing 'caliper' ($KIT_VERSION)."
  else
    echo "  [UPGRADE] Updating caliper ($PREV_VERSION -> $KIT_VERSION) with clean references/scripts sync."
  fi
fi

# Clean kit-managed subdirectories so deleted/renamed files from older versions never linger
rm -rf "$SKILL_DST/references" "$SKILL_DST/scripts"
mkdir -p "$SKILL_DST/references" "$SKILL_DST/scripts" "$TPL_DST"
cp -f "$SKILL_SRC/references/"*.md "$SKILL_DST/references/"
for helper in hc-spawn.ps1 hc-spawn.sh hc-send.ps1 hc-send.sh hc-handoff.ps1 hc-handoff.sh; do
  if [[ -f "$KIT_ROOT/scripts/$helper" ]]; then
    cp -f "$KIT_ROOT/scripts/$helper" "$SKILL_DST/scripts/$helper"
    [[ "$helper" == *.sh ]] && chmod +x "$SKILL_DST/scripts/$helper"
  fi
done

case "$SELECTED" in
  grok)
    PROFILE_NOTE='- **Local profile (`grok` optional 3-vendor)**: impl `codex-impl` / `codex-impl-high`, regular review `codex-review`, high-risk review `grok-review` (`low` no-memory `plan`), arch `codex-arch`, search `codex-search` / native read-only research.'
    EXTRA_TPLS=(grok-review.md)
    ;;
  claude)
    PROFILE_NOTE='- **Local profile (`claude` 3-vendor)**: impl `codex-impl` / `codex-impl-high`, regular review `codex-review`, high-risk cross-review `claude-review` (`plan` mode), arch `codex-arch`, search `codex-search` / native read-only research.'
    EXTRA_TPLS=(claude-review.md)
    ;;
  gemini-gpt)
    PROFILE_NOTE='- **Local profile (`gemini-gpt` 2-vendor)**: impl `codex-impl` / `codex-impl-high`, regular review `codex-review`, **high-risk review `codex-review-high` (GPT `high`, no `xhigh`) + coordinator Gemini final check**, arch `codex-arch`, search `codex-search` / native read-only research.'
    EXTRA_TPLS=(codex-review-high.md)
    ;;
  gpt-only)
    PROFILE_NOTE='- **Local profile (`gpt-only` clean-room Codex)**: impl `codex-impl` / `codex-impl-high`, regular review `codex-review`, **high-risk review `codex-review-high` (`high`, no `xhigh`)**, arch `codex-arch`, search `codex-search`.'
    EXTRA_TPLS=(codex-review-high.md)
    ;;
  *)
    echo "Unsupported profile: $SELECTED" >&2
    exit 1
    ;;
esac

{
  cat "$SKILL_SRC/SKILL.md"
  printf "\n## 5. Local Machine Profile Binding (Auto-Generated)\n\n%s\n" "$PROFILE_NOTE"
} > "$SKILL_DST/SKILL.md"
printf "%s\n" "$KIT_VERSION" > "$SKILL_DST/.kit-version"

TEMPLATES=(codex-impl.md codex-impl-high.md codex-review.md codex-arch.md codex-search.md "${EXTRA_TPLS[@]}")
# Preserve and refresh opt-in agy-hydrogen-review.md if user already enabled it on an Antigravity profile
if [[ "$SELECTED" != "gpt-only" && -f "$TPL_DST/agy-hydrogen-review.md" && -f "$TPL_SRC/agy-hydrogen-review.md" ]]; then
  TEMPLATES+=(agy-hydrogen-review.md)
fi
CLEANED=()
for m in "${MANAGED_TEMPLATES[@]}"; do
  keep=0
  for t in "${TEMPLATES[@]}"; do
    [[ "$m" == "$t" ]] && keep=1 && break
  done
  if [[ "$keep" -eq 0 && -f "$TPL_DST/$m" ]]; then
    rm -f "$TPL_DST/$m"
    CLEANED+=("$m")
  fi
done

for f in "${TEMPLATES[@]}"; do
  TARGET_MODEL="$CODEX_MAIN_MODEL"
  [[ "$f" == "codex-search.md" ]] && TARGET_MODEL="$CODEX_SEARCH_MODEL"
  if [[ "$FAST_LABEL" != "ON" && "$f" == codex-* ]]; then
    sed -e "s/gpt-6\.3-astra/$TARGET_MODEL/g" \
        -e "s/ -c service_tier=priority//g" -e "s/, Fast,/, Standard,/g" \
      "$TPL_SRC/$f" > "$TPL_DST/$f"
  elif [[ "$f" == codex-* ]]; then
    sed -e "s/gpt-6\.3-astra/$TARGET_MODEL/g" \
      "$TPL_SRC/$f" > "$TPL_DST/$f"
  else
    cp -f "$TPL_SRC/$f" "$TPL_DST/$f"
  fi
done

echo "  [OK] Skill     -> $SKILL_DST"
echo "  [OK] Templates -> $TPL_DST (${TEMPLATES[*]})"
if [[ "${#CLEANED[@]}" -gt 0 ]]; then
  echo "  [CLEAN] Removed stale profile template(s): ${CLEANED[*]}"
fi

echo ""
echo "[Step 4/4] Environment Checks & Verification"
if [[ "$FAST_LABEL" == "ON" ]]; then
  echo '  [OK] Codex Fast mode (-c service_tier=priority) enabled in codex-* templates (re-run with --no-fast to switch to Standard).'
else
  echo '  [OK] Codex Standard mode enabled in codex-* templates (Fast disabled by user).'
  if [[ -f "$HOME/.codex/config.toml" ]] && grep -Eq 'service_tier[[:space:]]*=[[:space:]]*"priority"' "$HOME/.codex/config.toml"; then
    echo '  [TIP] Your ~/.codex/config.toml still sets `service_tier = "priority"`; comment it out if you want Standard tier globally.'
  fi
fi

# Optional Antigravity CLI integrations (only when Antigravity is detected and profile != gpt-only)
WANT_TITLE=0
WANT_ALLOW=0
if [[ "$HAS_AGY" -eq 1 && "$SELECTED" != "gpt-only" ]]; then
  AGY_DIR="$HOME/.gemini/antigravity-cli"
  AGY_CFG="$AGY_DIR/settings.json"
  [[ "$SETUP_AGY_TITLE" == "1" || "$SETUP_AGY_TITLE" == "true" ]] && WANT_TITLE=1
  [[ "$SETUP_AGY_ALLOW_HC" == "1" || "$SETUP_AGY_ALLOW_HC" == "true" ]] && WANT_ALLOW=1

  if [[ "$SKIP_PROMPTS" -eq 0 && -r /dev/tty ]]; then
    if [[ "$WANT_TITLE" -eq 0 ]]; then
      read -r -p "  Configure Antigravity -> Herdr dynamic session titles (replaces '1/2/3' tabs)? [Y/n]: " ANS_TITLE </dev/tty
      [[ -z "$ANS_TITLE" || "$ANS_TITLE" =~ ^[Yy] ]] && WANT_TITLE=1
    fi
    if [[ "$WANT_ALLOW" -eq 0 ]]; then
      echo "  Antigravity allowlist option adds minimal cross-project rules for:"
      echo "    - hc collaboration subcommands (excludes 'hc server' and 'hc exec')"
      echo "    - hc-spawn/hc-send/hc-handoff scripts and read-only git queries (excludes add/commit/push)"
      read -r -p "  Add minimal hc + read-only git allowlist to Antigravity settings.json? [Y/n]: " ANS_ALLOW </dev/tty
      [[ -z "$ANS_ALLOW" || "$ANS_ALLOW" =~ ^[Yy] ]] && WANT_ALLOW=1
    fi
  fi

  if [[ "$WANT_TITLE" -eq 1 || "$WANT_ALLOW" -eq 1 ]]; then
    if has_cmd node; then
      mkdir -p "$AGY_DIR"
      TITLE_SCRIPT="$AGY_DIR/agy-title.js"
      if [[ "$WANT_TITLE" -eq 1 ]]; then
        cat > "$TITLE_SCRIPT" <<'EOF'
let raw = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (c) => { raw += c; });
process.stdin.on("end", () => {
  try {
    const t = (JSON.parse(raw).conversation_title || "").trim();
    process.stdout.write(t || "Antigravity");
  } catch {
    process.stdout.write("Antigravity");
  }
});
EOF
      fi
      RES="$(node -e '
const fs = require("fs");
const [cfgPath, titleScript, wantTitle, wantAllow] = process.argv.slice(1);
let cfg = {};
if (fs.existsSync(cfgPath)) {
  fs.copyFileSync(cfgPath, cfgPath + ".bak");
  cfg = JSON.parse(fs.readFileSync(cfgPath, "utf8"));
}
const changed = [];
if (wantTitle === "1") {
  if (!cfg.title) {
    cfg.title = { type: "command", command: "node " + titleScript, enabled: true };
    changed.push("title-hook");
  } else {
    changed.push("title-kept-existing");
  }
}
if (wantAllow === "1") {
  const legacyRules = new Set([
    "command(regex:hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events))",
    "unsandboxed(regex:hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events))",
    "command(regex:.*hc-spawn\\.sh)",
    "unsandboxed(regex:.*hc-spawn\\.sh)",
    "command(regex:.*(hc-spawn|hc-send|hc-handoff)\\.sh)",
    "unsandboxed(regex:.*(hc-spawn|hc-send|hc-handoff)\\.sh)",
    "command(regex:git (status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag))",
    "unsandboxed(regex:git (status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag))",
    "command(git worktree list)",
    "unsandboxed(git worktree list)"
  ]);
  const patterns = [
    "^hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events)(\\s+.*)?$",
    "^(bash\\s+)?[\"'\'']?([^\"'\''\\s]*/)?(hc-spawn|hc-send|hc-handoff)\\.sh[\"'\'']?(\\s+[^;&|]+)?$",
    "^git(\\s+-C\\s+(\\S+|\"[^\"]+\"|'\''[^'\'']+'\''))?\\s+(status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag|worktree\\s+list)(\\s+[^;&|]+)?$"
  ];
  cfg.permissions = cfg.permissions || {};
  cfg.permissions.allow = Array.isArray(cfg.permissions.allow) ? cfg.permissions.allow : [];
  const beforeLen = cfg.permissions.allow.length;
  cfg.permissions.allow = cfg.permissions.allow.filter((r) => !legacyRules.has(r));
  const pruned = beforeLen - cfg.permissions.allow.length;
  let added = 0;
  for (const p of patterns) {
    for (const r of [`command(regex:${p})`, `unsandboxed(regex:${p})`]) {
      if (!cfg.permissions.allow.includes(r)) {
        cfg.permissions.allow.push(r);
        added++;
      }
    }
  }
  changed.push("allowlist(+" + added + (pruned > 0 ? ",-" + pruned + " legacy" : "") + ")");
}
fs.writeFileSync(cfgPath, JSON.stringify(cfg, null, 2) + "\n", "utf8");
console.log(changed.join(", "));
' "$AGY_CFG" "$TITLE_SCRIPT" "$WANT_TITLE" "$WANT_ALLOW")"
      echo "  [OK] Antigravity settings updated ($RES) -> $AGY_CFG (backup: settings.json.bak)"
      echo "  [NOTE] Restart any already-running 'agy' sessions for settings.json changes to take effect."
    elif has_cmd python3; then
      mkdir -p "$AGY_DIR"
      TITLE_SCRIPT="$AGY_DIR/agy-title.py"
      if [[ "$WANT_TITLE" -eq 1 ]]; then
        cat > "$TITLE_SCRIPT" <<'EOF'
import json, sys
try:
    d = json.loads(sys.stdin.read() or "{}")
    t = (d.get("conversation_title") or "").strip()
    sys.stdout.write(t or "Antigravity")
except Exception:
    sys.stdout.write("Antigravity")
EOF
      fi
      RES="$(python3 -c '
import json, os, shutil, sys
cfg_path, title_script, want_title, want_allow = sys.argv[1], sys.argv[2], sys.argv[3] == "1", sys.argv[4] == "1"
cfg = {}
if os.path.exists(cfg_path):
    shutil.copy2(cfg_path, cfg_path + ".bak")
    with open(cfg_path, "r", encoding="utf-8") as f:
        cfg = json.load(f)
changed = []
if want_title:
    if "title" not in cfg:
        cfg["title"] = {"type": "command", "command": "python3 " + title_script, "enabled": True}
        changed.append("title-hook")
    else:
        changed.append("title-kept-existing")
if want_allow:
    legacy_rules = {
        "command(regex:hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events))",
        "unsandboxed(regex:hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events))",
        r"command(regex:.*hc-spawn\.sh)",
        r"unsandboxed(regex:.*hc-spawn\.sh)",
        r"command(regex:.*(hc-spawn|hc-send|hc-handoff)\.sh)",
        r"unsandboxed(regex:.*(hc-spawn|hc-send|hc-handoff)\.sh)",
        "command(regex:git (status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag))",
        "unsandboxed(regex:git (status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag))",
        "command(git worktree list)",
        "unsandboxed(git worktree list)",
    }
    patterns = [
        r"^hc (ls|get|read|wait|send|keys|interrupt|run|kill|rm|label|templates|events)(\s+.*)?$",
        r"^(bash\s+)?[\"'\'']?([^\"'\''\s]*/)?(hc-spawn|hc-send|hc-handoff)\.sh[\"'\'']?(\s+[^;&|]+)?$",
        r"^git(\s+-C\s+(\S+|\"[^\"]+\"|'\''[^'\'']+'\''))?\s+(status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag|worktree\s+list)(\s+[^;&|]+)?$",
    ]
    perms = cfg.setdefault("permissions", {})
    allow = perms.setdefault("allow", [])
    if not isinstance(allow, list):
        allow = []
    before_len = len(allow)
    allow = [r for r in allow if r not in legacy_rules]
    perms["allow"] = allow
    pruned = before_len - len(allow)
    added = 0
    for p in patterns:
        for r in (f"command(regex:{p})", f"unsandboxed(regex:{p})"):
            if r not in allow:
                allow.append(r)
                added += 1
    suffix = f",-{pruned} legacy" if pruned > 0 else ""
    changed.append(f"allowlist(+{added}{suffix})")
with open(cfg_path, "w", encoding="utf-8", newline="\n") as f:
    json.dump(cfg, f, ensure_ascii=False, indent=2)
    f.write("\n")
print(", ".join(changed))
' "$AGY_CFG" "$TITLE_SCRIPT" "$WANT_TITLE" "$WANT_ALLOW")"
      echo "  [OK] Antigravity settings updated ($RES) -> $AGY_CFG (backup: settings.json.bak)"
      echo "  [NOTE] Restart any already-running 'agy' sessions for settings.json changes to take effect."
    else
      echo "  [SKIP] Neither 'node' nor 'python3' found; skipped Antigravity settings.json update."
    fi
  fi
fi

# Optional Codex execpolicy rule for gpt-only / Codex coordinators (excludes hc server/exec/file)
WANT_CODEX_ALLOW=0
[[ "$SETUP_CODEX_ALLOW_HC" == "1" || "$SETUP_CODEX_ALLOW_HC" == "true" ]] && WANT_CODEX_ALLOW=1
if [[ "$HAS_CODEX" -eq 1 && ( "$SELECTED" == "gpt-only" || "$WANT_CODEX_ALLOW" -eq 1 ) ]]; then
  if [[ "$SKIP_PROMPTS" -eq 0 && "$WANT_CODEX_ALLOW" -eq 0 && -r /dev/tty ]]; then
    read -r -p "  Add minimal hc collaboration rule to ~/.codex/rules/caliper.rules (for Codex coordinator)? [Y/n]: " ANS_CODEX </dev/tty
    [[ -z "$ANS_CODEX" || "$ANS_CODEX" =~ ^[Yy] ]] && WANT_CODEX_ALLOW=1
  fi
  if [[ "$WANT_CODEX_ALLOW" -eq 1 ]]; then
    CODEX_RULES_DIR="$HOME/.codex/rules"
    mkdir -p "$CODEX_RULES_DIR"
    if [[ -f "$CODEX_RULES_DIR/herdr-multi-model-kit.rules" ]]; then
      rm -f "$CODEX_RULES_DIR/herdr-multi-model-kit.rules"
      echo "  [MIGRATE] Removed legacy Codex rule -> $CODEX_RULES_DIR/herdr-multi-model-kit.rules"
    fi
    CODEX_RULE_PATH="$CODEX_RULES_DIR/caliper.rules"
    HC_BIN="$(command -v hc 2>/dev/null || true)"
    if [[ -n "$HC_BIN" && "$HC_BIN" != "hc" ]]; then
      HC_LIST="\"hc\", \"$HC_BIN\""
    else
      HC_LIST="\"hc\""
    fi
    cat > "$CODEX_RULE_PATH" <<EOF
# Managed by caliper (safe to remove via ./install.sh --uninstall).
# Allows Herdr multi-pane collaboration subcommands outside sandbox, excluding
# destructive/host-wide subcommands like hc server, hc exec, and hc file.
prefix_rule(
    pattern = [
        [$HC_LIST],
        ["ls", "get", "read", "wait", "send", "keys", "interrupt", "run", "kill", "rm", "label", "templates", "events"],
    ],
    decision = "allow",
    justification = "Allow Herdr multi-pane collaboration subcommands outside sandbox (excludes server/exec/file).",
)
EOF
    echo "  [OK] Codex rule -> $CODEX_RULE_PATH"
  fi
fi

# Optional Codex >= 0.176.0 auto-trigger block in ~/.codex/AGENTS.md (since Codex omits skill descriptions at startup)
WANT_CODEX_AGENTS=0
[[ "$SETUP_CODEX_AGENTS" == "1" || "$SETUP_CODEX_AGENTS" == "true" ]] && WANT_CODEX_AGENTS=1
if [[ "$HAS_CODEX" -eq 1 && ( "$SELECTED" == "gpt-only" || "$WANT_CODEX_AGENTS" -eq 1 ) ]]; then
  if [[ "$SKIP_PROMPTS" -eq 0 && "$WANT_CODEX_AGENTS" -eq 0 && -r /dev/tty ]]; then
    read -r -p "  Add 3-line caliper auto-trigger block to ~/.codex/AGENTS.md (needed for Codex >= 0.176.0)? [Y/n]: " ANS_AGENTS </dev/tty
    [[ -z "$ANS_AGENTS" || "$ANS_AGENTS" =~ ^[Yy] ]] && WANT_CODEX_AGENTS=1
  fi
  if [[ "$WANT_CODEX_AGENTS" -eq 1 ]]; then
    CODEX_DIR="$HOME/.codex"
    mkdir -p "$CODEX_DIR"
    CODEX_AGENTS_PATH="$CODEX_DIR/AGENTS.md"
    TMP_AGENTS="$(mktemp)"
    AWK_RC=0
    if [[ -f "$CODEX_AGENTS_PATH" ]]; then
      set +e
      awk '
        /^[[:space:]]*<!-- caliper:start -->[[:space:]]*$/ { if (in_blk) { bad=1; exit 2 } in_blk=1; next }
        /^[[:space:]]*<!-- caliper:end -->[[:space:]]*$/   { if (!in_blk) { bad=1; exit 2 } in_blk=0; next }
        !in_blk { lines[++n]=$0 }
        END {
          if (bad || in_blk) exit 2
          while (n>0 && lines[n] ~ /^[[:space:]]*$/) n--
          for (i=1; i<=n; i++) print lines[i]
        }
      ' "$CODEX_AGENTS_PATH" > "$TMP_AGENTS"
      AWK_RC=$?
      set -e
    fi
    if [[ "$AWK_RC" -eq 2 ]]; then
      rm -f "$TMP_AGENTS"
      echo "  [WARN] Unpaired caliper markers in $CODEX_AGENTS_PATH; skipped update to preserve user content."
    else
      if [[ -s "$TMP_AGENTS" ]]; then
        printf '\n' >> "$TMP_AGENTS"
      fi
      cat >> "$TMP_AGENTS" <<'EOF'
<!-- caliper:start -->
In Herdr (`$HC_TERMINAL_ID` set), for multi-file features, refactors, tricky bug debugging, perf optimizations, architecture design, or code reviews, read and follow `~/.agents/skills/caliper/SKILL.md` first (skip for trivial 1-2 line edits, routine builds, and read-only Q&A).
<!-- caliper:end -->
EOF
      mv "$TMP_AGENTS" "$CODEX_AGENTS_PATH"
      echo "  [OK] Codex auto-trigger -> $CODEX_AGENTS_PATH"
    fi
  fi
fi

# Optional Herdr App UI (caliper layout + caliper-deck / caliper-status / caliper-links mods)
WANT_HERDR_UI=0
[[ "$INSTALL_HERDR_UI" == "1" || "$INSTALL_HERDR_UI" == "true" ]] && WANT_HERDR_UI=1
if [[ "$WANT_HERDR_UI" -eq 0 && "${SAVED_INSTALL_HERDR_UI:-0}" == "1" ]]; then
  WANT_HERDR_UI=1
fi
if [[ -d "$KIT_ROOT/herdr-ui" && -d "$HERDR_APP_HOME" ]]; then
  if [[ "$SKIP_PROMPTS" -eq 0 && "$WANT_HERDR_UI" -eq 0 && -r /dev/tty ]]; then
    read -r -p "  Install Caliper Herdr UI (caliper layout + caliper-deck / status / links mods)? [Y/n]: " ANS_UI </dev/tty
    [[ -z "$ANS_UI" || "$ANS_UI" =~ ^[Yy] ]] && WANT_HERDR_UI=1
  fi
  if [[ "$WANT_HERDR_UI" -eq 1 ]]; then
    mkdir -p "$HERDR_APP_HOME/layouts"
    cp -f "$KIT_ROOT/herdr-ui/layouts/caliper.json" "$HERDR_APP_HOME/layouts/caliper.json"
    for mod_name in "${MANAGED_HERDR_MODS[@]}"; do
      if [[ -d "$KIT_ROOT/herdr-ui/mods/$mod_name" ]]; then
        rm -rf "$HERDR_APP_HOME/mods/$mod_name"
        mkdir -p "$HERDR_APP_HOME/mods/$mod_name"
        cp -R "$KIT_ROOT/herdr-ui/mods/$mod_name/." "$HERDR_APP_HOME/mods/$mod_name/"
      fi
    done
    echo "  [OK] Herdr UI (caliper layout + 3 mods) -> $HERDR_APP_HOME"
    echo "       Switch layout anytime: herdr-app do layout.switch --name caliper"
  fi
fi

# Save .kit-config so future upgrades run with zero interactive prompts (use --reconfigure to change)
cat > "$CONFIG_FILE" <<EOF
PROFILE=$SELECTED
CODEX_MAIN_MODEL=$CODEX_MAIN_MODEL
CODEX_SEARCH_MODEL=$CODEX_SEARCH_MODEL
ENABLE_FAST=$( [[ "$FAST_LABEL" == "ON" ]] && echo 1 || echo 0 )
SETUP_AGY_TITLE=$WANT_TITLE
SETUP_AGY_ALLOW_HC=$WANT_ALLOW
SETUP_CODEX_ALLOW_HC=$WANT_CODEX_ALLOW
SETUP_CODEX_AGENTS=$WANT_CODEX_AGENTS
INSTALL_HERDR_UI=$WANT_HERDR_UI
EOF

if [[ "$HAS_HC" -eq 1 ]]; then
  echo ""
  echo "  Verifying 'hc templates'..."
  hc templates || echo "  [WARN] Herdr Core not running yet; open Herdr APP and run 'hc templates' to verify."
fi

if [[ "$IS_UPGRADE" -eq 1 ]]; then
  echo ""
  echo "  [UPGRADE NOTE] Restart any running 'agy' / 'codex' sessions to load the updated skill & templates."
  echo "  [UPGRADE NOTE] Project AGENTS.md overrides global SKILL.md: check existing repos for outdated skill/model names."
fi

echo ""
echo "=========================================================="
echo "  Installation Complete! Next Step:"
echo "  Open any project in Herdr and tell your coordinator:"
echo '  "Generate AGENTS.md for this repo using caliper"'
echo "=========================================================="
