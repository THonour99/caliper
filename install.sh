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
INSTALL_HERDR_UI="${CALIPER_HERDR_UI:-}"
INSTALL_HYDROGEN=0
NO_HERDR_UI=0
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
    --install-hydrogen-review)
      INSTALL_HYDROGEN=1
      shift
      ;;
    --install-herdr-ui)
      INSTALL_HERDR_UI=1
      shift
      ;;
    --no-herdr-ui)
      NO_HERDR_UI=1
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
      echo "Usage: ./install.sh [--profile auto|grok|claude|gemini-gpt|gpt-only] [--codex-main-model MODEL] [--codex-search-model MODEL] [--no-fast] [--setup-agy-title] [--setup-agy-allow-hc] [--setup-codex-allow-hc] [--setup-codex-agents] [--install-hydrogen-review] [--install-herdr-ui|--no-herdr-ui] [--reconfigure] [--ref BRANCH|TAG] [--uninstall] [--yes]"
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
AGY_DIR="$HOME/.gemini/antigravity-cli"
CONFIG_FILE="$SKILL_DST/.kit-config"
UI_RECEIPT="$HERDR_APP_HOME/.caliper-ui.sha256"
UI_HEADER='# Caliper UI SHA256 v1'
SAVED_INSTALL_HERDR_UI=0
if [[ -f "$CONFIG_FILE" ]] && grep -Eq '^INSTALL_HERDR_UI=1[[:space:]]*$' "$CONFIG_FILE"; then
  SAVED_INSTALL_HERDR_UI=1
fi

# Only these relative names can be written or removed. The first UI installer
# (0252c47) saved the choice but no hashes. Recognize its unmodified files too.
UI_FILES=(
  layouts/caliper.json
  mods/caliper-deck/{main.js,mod.json,summary.js,report.js}
  mods/caliper-status/{main.js,mod.json,summary.js,report.js}
  mods/caliper-links/{main.js,mod.json,link.js,paths.js}
)
legacy_ui_hash() {
  case "$1" in
    layouts/caliper.json) echo 856da9986d8a7666143048140bb5734609e0b243518752d773e6b33818ba8d06 ;;
    mods/caliper-deck/main.js) echo e4cd3abc1817db2a2153ca73a4eeb50903d4cb5ead932c688fca50e72667a287 ;;
    mods/caliper-deck/mod.json) echo 7ebf72e278646408b5ce529ba660dfdc359e437fcab09142f4e2bc8e2b15ccdb ;;
    mods/caliper-status/main.js) echo ac1424261b8dd7aeecaf647f83216f43b2e10c508b2ceb8cb89687b8b8d0a032 ;;
    mods/caliper-status/mod.json) echo 58d21b1522f57e9ad0b40d6b368ef6d4e86929371272b97cec3be9f681e523bb ;;
    mods/caliper-links/main.js) echo 343d4b7d0c15ce74dc96a6bee26442359427e5f3fe2ceea521c158d2fb90edd5 ;;
    mods/caliper-links/mod.json) echo b7cc1003091939ae120c5c367f34189222d24260b58b474c9ec6e9437963d17e ;;
    mods/caliper-links/link.js) echo 9b1b29baa6d53657a71c658056aa91b30d36b10ade42550caa2b86747c3bee19 ;;
  esac
}

ui_hash() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi | awk '{print $1}'
}

sync_herdr_ui() {
  local enabled=$1 rel dst src parent hash receipt='' legacy=0
  [[ $enabled == 1 || $SAVED_INSTALL_HERDR_UI == 1 || -f "$UI_RECEIPT" ]] || return 0
  if [[ $UNINSTALL == 0 ]]; then tx_check "$HERDR_APP_HOME" dir; fi
  if [[ -L "$UI_RECEIPT" || -L "${HERDR_APP_HOME%/}" || -L "$HERDR_APP_HOME/mods" || -L "$HERDR_APP_HOME/layouts" ]]; then
    echo '  [WARN] Skipping linked Herdr UI path.' >&2
    return 0
  fi
  if [[ $enabled == 1 && ! -f "$KIT_ROOT/herdr-ui/layouts/caliper.json" ]]; then
    echo '  [WARN] Herdr UI package missing. Keeping existing files.' >&2
    return 0
  fi
  # A missing receipt in a different app home is not a legacy installation.
  if [[ -e "$UI_RECEIPT" ]]; then
    if [[ ! -f "$UI_RECEIPT" || $(head -n 1 "$UI_RECEIPT") != "$UI_HEADER" ]]; then
      echo "  [WARN] Preserved unmanaged receipt path: $UI_RECEIPT" >&2
      return 0
    fi
  elif [[ $enabled == 0 ]]; then
    # A saved preference never proves ownership at the current app home.
    return 0
  elif [[ $SAVED_INSTALL_HERDR_UI == 1 && ( $INSTALL_HERDR_UI == 1 || $INSTALL_HERDR_UI == [Tt][Rr][Uu][Ee] ) ]]; then
    legacy=1
  elif [[ $SAVED_INSTALL_HERDR_UI == 1 && -f "$HERDR_APP_HOME/layouts/caliper.json" ]]; then
    echo '  [WARN] No UI receipt here. Use --install-herdr-ui in the original app home to migrate unmodified files.' >&2
    return 0
  fi
  for rel in "${UI_FILES[@]}"; do
    dst="$HERDR_APP_HOME/$rel"
    parent=${dst%/*}
    src="${KIT_ROOT:-}/herdr-ui/$rel"
    if [[ -L "$parent" || -L "$dst" || ( -e "$dst" && ! -f "$dst" ) ]]; then
      echo "  [WARN] Preserved non-regular UI path: $dst" >&2
      continue
    fi
    if [[ -f "$dst" ]]; then
      if [[ $legacy == 1 ]]; then
        hash=$(sed $'s/\r$//' < "$dst" | ui_hash)
        [[ $hash == "$(legacy_ui_hash "$rel")" ]] || hash=''
      else
        hash=$(ui_hash < "$dst")
        if [[ ! -f "$UI_RECEIPT" ]] || ! grep -Fqx "$hash  $rel" "$UI_RECEIPT"; then hash=''; fi
      fi
      if [[ -z $hash ]]; then
        echo "  [WARN] Preserved modified or unmanaged UI file: $dst" >&2
        continue
      fi
      if [[ $enabled == 0 || ! -f "$src" ]]; then
        if [[ $UNINSTALL == 1 ]]; then rm -f -- "$dst"; else tx_save "$dst" remove; fi
        echo "  [REMOVED] Herdr UI -> $dst"
        continue
      fi
    fi
    if [[ $enabled == 1 && -f "$src" ]]; then
      tx_mkdir "$parent"
      if ! cmp -s "$src" "$dst"; then
        tx_save "$dst"
        cp "$src" "$dst"
      fi
      hash=$(ui_hash < "$src")
      receipt+="$hash  $rel"$'\n'
    fi
  done
  if [[ $enabled == 1 ]]; then
    tx_save "$UI_RECEIPT"
    printf '%s\n%s' "$UI_HEADER" "$receipt" > "$UI_RECEIPT"
    echo "  [UI] Synced read-only Herdr UI -> $HERDR_APP_HOME"
    echo '       Switch layout anytime: herdr-app do layout.switch --name caliper'
  elif [[ -f "$UI_RECEIPT" ]]; then
    if [[ $UNINSTALL == 1 ]]; then rm -f -- "$UI_RECEIPT"; else tx_save "$UI_RECEIPT" remove; fi
  fi
}
MANAGED_TEMPLATES=(codex-impl.md codex-impl-high.md codex-review.md codex-review-high.md codex-arch.md codex-search.md codex-verify.md grok-review.md claude-review.md agy-hydrogen-review.md)
TPL_RECEIPT="$TPL_DST/.caliper-templates.sha256"
TPL_HEADER='# Caliper templates SHA256 v1'

if [[ -L $TPL_RECEIPT || ( -e $TPL_RECEIPT && ( ! -f $TPL_RECEIPT || $(head -n 1 "$TPL_RECEIPT") != "$TPL_HEADER" ) ) ]]; then
  echo "[ERROR] Preserved unmanaged template receipt: $TPL_RECEIPT" >&2
  exit 1
fi

# Resolve a local package even on uninstall. Never fetch an archive to uninstall.
KIT_ROOT=''
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  CANDIDATE_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  if [[ -f "$CANDIDATE_ROOT/skills/caliper/SKILL.md" ]]; then KIT_ROOT=$CANDIDATE_ROOT; fi
fi

# Only migrate known stock files from an existing pre-receipt installation.
# Reverse exactly the model and tier substitutions saved by that installer.
template_owned() {
  local file=$1 model=$SAVED_MAIN hash
  [[ -f $TPL_DST/$file && ! -L $TPL_DST/$file ]] || return 1
  if [[ -f $TPL_RECEIPT ]]; then
    hash=$(ui_hash < "$TPL_DST/$file") || return 1
    grep -Fqx "$hash  $file" "$TPL_RECEIPT"
    return
  fi
  [[ -n $KIT_ROOT && -f $KIT_ROOT/roles/legacy.sha256 && $OLD_INSTALL == 1 ]] || return 1
  case "$file" in
    codex-search.md) model=$SAVED_SEARCH ;;
    codex-review-high.md) [[ $SAVED_PROFILE == gpt-only || $SAVED_PROFILE == gemini-gpt ]] || return 1 ;;
    grok-review.md|claude-review.md) [[ $file == "$SAVED_PROFILE-review.md" ]] || return 1 ;;
    agy-hydrogen-review.md) [[ $SAVED_PROFILE != gpt-only ]] || return 1 ;;
    codex-verify.md) return 1 ;;
  esac
  if [[ $file == codex-* ]]; then
    [[ -n $model && ( $SAVED_FAST == 0 || $SAVED_FAST == 1 ) ]] || return 1
  else
    model=''
  fi
  # Reverse only substitutions that match the saved install, preserving local overrides.
  hash=$(awk -v model="$model" -v fast="$SAVED_FAST" '
    { sub(/\r$/, "") }
    model != "" && (NR==3 || NR==4) {
      pos=index($0,NR==3 ? "(" model "," : " -m " model " ")
      if (!pos) exit 1
      pos += (NR==3 ? 1 : 4)
      $0=substr($0,1,pos-1) "gpt-6.3-astra" substr($0,pos+length(model))
      if (fast=="0" && NR==3 && !sub(/, Standard,/, ", Fast,")) exit 1
      if (fast=="0" && NR==4) $0=$0 " -c service_tier=priority"
    }
    { print }
  ' "$TPL_DST/$file" | ui_hash) || return 1
  tr -d '\r' < "$KIT_ROOT/roles/legacy.sha256" | grep -Fx "$hash  $file" >/dev/null
}

SAVED_PROFILE='' SAVED_MAIN='' SAVED_SEARCH='' SAVED_FAST=''
SAVED_AGY_TITLE='' SAVED_AGY_ALLOW='' SAVED_CODEX_ALLOW='' SAVED_CODEX_AGENTS=''
OLD_INSTALL=0
if [[ -f $CONFIG_FILE ]]; then
  while IFS='=' read -r k v; do
    v=${v%$'\r'}
    case "$k" in
      PROFILE)              SAVED_PROFILE="$v" ;;
      CODEX_MAIN_MODEL)     SAVED_MAIN="$v" ;;
      CODEX_SEARCH_MODEL)   SAVED_SEARCH="$v" ;;
      ENABLE_FAST)          SAVED_FAST="$v" ;;
      SETUP_AGY_TITLE)      SAVED_AGY_TITLE="$v" ;;
      SETUP_AGY_ALLOW_HC)   SAVED_AGY_ALLOW="$v" ;;
      SETUP_CODEX_ALLOW_HC) SAVED_CODEX_ALLOW="$v" ;;
      SETUP_CODEX_AGENTS)   SAVED_CODEX_AGENTS="$v" ;;
    esac
  done < "$CONFIG_FILE"
  case "$SAVED_PROFILE" in
    grok|claude|gemini-gpt|gpt-only) [[ ! -f $SKILL_DST/.kit-version ]] || OLD_INSTALL=1 ;;
  esac
fi

if [[ "$UNINSTALL" -eq 1 ]]; then
  echo "=========================================================="
  echo "  Caliper - Uninstall (Unix)"
  echo "=========================================================="
  echo ""
  sync_herdr_ui 0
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
    if template_owned "$f"; then
      rm -f "$TPL_DST/$f"
      REMOVED+=("$f")
    fi
  done
  rm -f -- "$TPL_RECEIPT"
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
  echo ""
  echo "Uninstall complete (your personal config.toml and custom templates were untouched)."
  exit 0
fi

TEMP_DIR=""
# One compound assignment per record, so traps never see a partial entry.
# The sentinel also keeps the array nonempty under Bash 3.2 nounset.
TX_LOG=('start')
TX_PENDING=''
TX_TMP=''
TX_DONE=0

# Journal only actual writes. Keep originals on the same filesystem so that
# rollback restores the original inode, including permissions and metadata.
tx_check() {
  local path=$1 part=$1 kind=${2:-file} links
  while [[ -n $part && $part != / ]]; do
    if [[ -L $part ]]; then
      echo "[ERROR] Refusing linked path: $part" >&2
      return 1
    fi
    [[ $part == */* ]] || break
    part=${part%/*}
  done
  [[ -e $path ]] || return 0
  if [[ $kind != dir && $kind != tree && -f $path ]]; then
    if [[ $OSTYPE == darwin* || $OSTYPE == *bsd* ]]; then
      links=$(stat -f %l "$path") || return 1
    else
      links=$(stat -c %h -- "$path") || return 1
    fi
    [[ $links == 1 ]] && return 0
  elif [[ ( $kind == dir || $kind == tree ) && -d $path ]]; then
    return 0
  fi
  echo "[ERROR] Refusing unexpected type or hard link: $path" >&2
  return 1
}

tx_mkdir() {
  local path=$1
  tx_check "$path" dir
  [[ ! -d $path ]] || return 0
  [[ $path == */* && -n $path ]] || return 1
  if [[ -n ${path%/*} ]]; then tx_mkdir "${path%/*}"; fi
  mkdir -- "$path"
  TX_LOG+=(dir "$path" '')
}

tx_save() {
  local path=$1 kind=${2:-file}
  tx_check "$path" "$kind"
  if [[ -e $path ]]; then
    TX_PENDING=$(mktemp -d "${path%/*}/.caliper-rollback.XXXXXXXX")
  fi
  TX_LOG+=("$kind" "$path" "$TX_PENDING")
  if [[ -n $TX_PENDING ]]; then
    mv -- "$path" "$TX_PENDING/original"
    if [[ $kind == file ]]; then cp -p "$TX_PENDING/original" "$path"; fi
    TX_PENDING=''
  fi
}

tx_restore() {
  local path=$1 kind=$2 backup=$3
  tx_check "$path" "$kind" || return 1
  if [[ $kind == dir ]]; then
    [[ ! -d $path ]] || rmdir -- "$path"
  elif [[ -n $backup ]]; then
    tx_check "$backup" dir || return 1
    # A failed initial rename leaves the original in place.
    if [[ -e $backup/original ]]; then
      tx_check "$backup/original" "$kind" || return 1
      [[ $kind != tree || ! -e $path ]] || return 1
      mv -f -- "$backup/original" "$path" || return 1
    fi
    rmdir -- "$backup"
  elif [[ -f $path ]]; then
    rm -f -- "$path"
  fi
}

cleanup() {
  local status=$? i path backup
  trap '' HUP INT TERM
  set +e
  if [[ -n $TX_TMP ]]; then rm -f -- "$TX_TMP"; fi
  if [[ $TX_DONE == 0 && ${#TX_LOG[@]} -gt 1 ]]; then
    echo '[ROLLBACK] Restoring installer changes...' >&2
    [[ $status != 0 ]] || status=1
  fi
  for ((i=${#TX_LOG[@]}-1; i>0; i-=3)); do
    path=${TX_LOG[i-1]}
    backup=${TX_LOG[i]}
    if [[ $TX_DONE == 0 ]]; then
      tx_restore "$path" "${TX_LOG[i-2]}" "$backup" ||
        echo "[ERROR] Rollback incomplete: $path (backup: $backup)" >&2
    elif [[ -n $backup ]]; then
      tx_check "$backup" dir && rm -rf -- "$backup" || echo "[WARN] Backup retained: $backup" >&2
    fi
  done
  # A signal can arrive between mktemp and the journal append. Never remove a populated backup here.
  if [[ -n $TX_PENDING && -d $TX_PENDING ]]; then
    tx_check "$TX_PENDING" dir && rmdir -- "$TX_PENDING" 2>/dev/null
  fi
  if [[ -n $TEMP_DIR ]]; then rm -rf -- "$TEMP_DIR"; fi
  exit "$status"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

# Remote one-liner (`curl ... | bash`)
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
if [[ $OSTYPE == msys* || $OSTYPE == cygwin* ]]; then
  HERDR_APP_HOME=$(cygpath -u "$HERDR_APP_HOME")
fi
[[ $HERDR_APP_HOME == /* ]] || HERDR_APP_HOME="$PWD/$HERDR_APP_HOME"
UI_RECEIPT="$HERDR_APP_HOME/.caliper-ui.sha256"
tx_check "$CONFIG_FILE"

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
FAST_UPGRADE=0
if [[ "$RECONFIGURE" -eq 0 && -f "$CONFIG_FILE" ]]; then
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
    tx_save "$LEGACY_SKILL_DST" tree
    echo "  [MIGRATE] Removed legacy skill 'hc-multi-model-dev' ($PREV_VERSION) -> installing 'caliper' ($KIT_VERSION)."
  else
    echo "  [UPGRADE] Updating caliper ($PREV_VERSION -> $KIT_VERSION) with clean references/scripts sync."
  fi
fi

# Clean kit-managed subdirectories so deleted/renamed files from older versions never linger
for sub in references scripts; do
  tx_save "$SKILL_DST/$sub" tree
  tx_mkdir "$SKILL_DST/$sub"
done
tx_mkdir "$TPL_DST"
copy_references() {
  local src dst
  for src in "$1"/*; do
    dst="$2/${src##*/}"
    if [[ -L $src ]]; then
      echo "[ERROR] Linked reference: $src" >&2
      return 1
    elif [[ -d $src ]]; then
      tx_mkdir "$dst"
      copy_references "$src" "$dst"
    elif [[ -f $src && $src == *.md ]]; then
      tx_save "$dst"
      cp "$src" "$dst"
    fi
  done
}
[[ -d $SKILL_SRC/references ]] || { echo '[ERROR] Missing references' >&2; exit 1; }
copy_references "$SKILL_SRC/references" "$SKILL_DST/references"
for helper in hc-spawn.ps1 hc-spawn.sh hc-send.ps1 hc-send.sh hc-handoff.ps1 hc-handoff.sh hc-report.py hc-scope.py; do
  if [[ -f "$KIT_ROOT/scripts/$helper" ]]; then
    tx_save "$SKILL_DST/scripts/$helper"
    cp -f "$KIT_ROOT/scripts/$helper" "$SKILL_DST/scripts/$helper"
    [[ "$helper" == *.sh ]] && chmod +x "$SKILL_DST/scripts/$helper"
  fi
done

case "$SELECTED" in
  grok|claude) EXTRA="$SELECTED-review.md" ;;
  gemini-gpt|gpt-only) EXTRA=codex-review-high.md ;;
  *) echo "Unsupported profile: $SELECTED" >&2; exit 1 ;;
esac
for model in "$CODEX_MAIN_MODEL" "$CODEX_SEARCH_MODEL"; do
  [[ $model =~ ^[a-zA-Z0-9_][a-zA-Z0-9_./:+@-]*$ ]] || { echo '[ERROR] Invalid Codex model ID' >&2; exit 1; }
done

render_template() {
  local file=$1 role model=$CODEX_MAIN_MODEL
  case "$file" in
    codex-search.md) role=researcher; model=$CODEX_SEARCH_MODEL ;;
    codex-arch.md) role=architect ;;
    codex-impl*) role=engineer ;;
    codex-verify.md) role=verifier ;;
    codex-review*) role=reviewer ;;
    *) role=reviewer; model='' ;;
  esac
  awk -v marker="<!-- caliper-role: $role -->" -v model="$model" -v fast="$FAST_LABEL" '
    { sub(/\r$/, "") }
    NR==FNR {
      if (seen) exit 1
      if ($0==marker) { seen=1; next }
      if (model!="") {
        gsub(/gpt-6\.3-astra/, model)
        if (model=="gpt-6.2-sol") {
          sub(/model_reasoning_effort=(medium|high)/, "model_reasoning_effort=low")
          sub(/, (medium|high)/, ", low")
        }
        if (fast!="ON") { sub(/ -c service_tier=priority/, ""); sub(/, Fast,/, ", Standard,") }
      }
    }
    /caliper-role:/ { exit 1 }
    NR!=FNR && /[^[:space:]]/ { body=1 }
    { print }
    END { if (!seen || !body) exit 1 }
  ' "$TPL_SRC/$file" "$KIT_ROOT/roles/$role.md" || { echo "[ERROR] Invalid role or template: $file" >&2; return 1; }
}

NAMES='' RECEIPT="$TPL_HEADER" CLEANED=()
for f in "${MANAGED_TEMPLATES[@]}"; do
  dst="$TPL_DST/$f"
  if [[ -e $dst || -L $dst ]]; then
    if ! template_owned "$f"; then
      echo "  [WARN] Preserved modified or unmanaged template: $dst" >&2
      continue
    fi
  fi
  keep=0
  case "$f" in
    "$EXTRA"|codex-impl*|codex-search.md|codex-arch.md|codex-review.md|codex-verify.md) keep=1 ;;
    agy-hydrogen-review.md)
      if [[ $SELECTED != gpt-only && ( $INSTALL_HYDROGEN == 1 || -f $dst ) ]]; then keep=1; fi ;;
  esac
  if [[ $keep == 0 ]]; then
    if [[ -f $dst ]]; then tx_save "$dst" remove; CLEANED+=("$f"); fi
    continue
  fi
  tx_save "$dst"
  render_template "$f" > "$dst"
  hash=$(ui_hash < "$dst")
  RECEIPT+=$'\n'"$hash  $f"
  NAMES+="${NAMES:+, }${f%.md}"
done
tx_save "$TPL_RECEIPT"
printf '%s\n' "$RECEIPT" > "$TPL_RECEIPT"

tx_save "$SKILL_DST/SKILL.md"
tx_save "$SKILL_DST/.kit-version"
{
  cat "$SKILL_SRC/SKILL.md"
  printf '\n## Local Machine Profile Binding (Auto-Generated)\n\n'
  echo "Local profile ($SELECTED). Choose by goal and permissions from the managed templates ($NAMES)."
  echo 'Use verification only for authorized checks. Review stays read-only. For high-risk work, a fresh same-vendor review remains same-vendor. Only an actual review by a different provider counts as heterogeneous. Report any required check that is unavailable.'
} > "$SKILL_DST/SKILL.md"
printf "%s\n" "$KIT_VERSION" > "$SKILL_DST/.kit-version"

echo "  [OK] Skill     -> $SKILL_DST"
echo "  [OK] Templates -> $TPL_DST ($NAMES)"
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
# Do not touch Gemini while its profile is inactive. Keep an existing opt-in
# so the next active upgrade can replace the legacy Git permissions.
if [[ $SELECTED == gpt-only && $FAST_UPGRADE == 1 && $SAVED_AGY_ALLOW == 1 ]]; then
  echo '  [WARN] Antigravity settings unchanged. Legacy Git permissions may remain until the next Antigravity upgrade.' >&2
  if [[ $SETUP_AGY_ALLOW_HC == 1 || $SETUP_AGY_ALLOW_HC == true ]]; then WANT_ALLOW=1; fi
fi
if [[ "$HAS_AGY" -eq 1 && "$SELECTED" != "gpt-only" ]]; then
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
      tx_mkdir "$AGY_DIR"
      tx_save "$AGY_CFG"
      if [[ -f $AGY_CFG ]]; then tx_save "$AGY_CFG.bak"; fi
      TITLE_SCRIPT="$AGY_DIR/agy-title.js"
      if [[ "$WANT_TITLE" -eq 1 ]]; then
        tx_save "$TITLE_SCRIPT"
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
  ];
  // Migrate both exact variants emitted by the Node and Python installers.
  const oldGit = "^git(\\s+-C\\s+(\\S+|\"[^\"]+\"|'\''[^'\'']+'\''))?\\s+(status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag|worktree\\s+list)(\\s+[^;&|]+)?$";
  for (const p of [oldGit, oldGit.replace(/"/g, "\\\"")]) {
    legacyRules.add(`command(regex:${p})`);
    legacyRules.add(`unsandboxed(regex:${p})`);
  }
  legacyRules.add("command(regex:^git (status( --short)?|diff( --stat| --name-only)?|log -1|rev-parse (HEAD|--short HEAD)|branch --show-current|tag --list|worktree list)$)");
  const gitQuery = "^git( -C [A-Za-z0-9_./:~@][A-Za-z0-9_./:~@-]*)? (status( (--short|-s|-sb|--porcelain|--branch))*|diff( (--stat|--name-only|--name-status|--cached|--staged|--no-color|-U[0-9]+|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|log( (--oneline|--decorate|--stat|--graph|--no-merges|-n [0-9]+|-[0-9]+|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|show( (--stat|--name-only|--name-status|--oneline|--no-patch|-s|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|blame( (-L [0-9,+-]+|--line-porcelain|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|rev-parse( (--short|--abbrev-ref|--show-toplevel|--git-dir|--absolute-git-dir|--is-inside-work-tree|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|branch( (--show-current|--list|-a|--all|-v|-vv))*|tag( (--list|-l))*|ls-files( (-s|--stage|-m|-o|--exclude-standard|--|[A-Za-z0-9_./*?][A-Za-z0-9_./*?@-]*))*|worktree list( --porcelain)?)$";
  cfg.permissions = cfg.permissions || {};
  cfg.permissions.allow = Array.isArray(cfg.permissions.allow) ? cfg.permissions.allow : [];
  const beforeLen = cfg.permissions.allow.length;
  cfg.permissions.allow = cfg.permissions.allow.filter((r) => !legacyRules.has(r));
  const pruned = beforeLen - cfg.permissions.allow.length;
  let added = 0;
  for (const p of [...patterns, gitQuery]) {
    const rules = [`command(regex:${p})`];
    if (p !== gitQuery) rules.push(`unsandboxed(regex:${p})`);
    for (const r of rules) {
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
      tx_mkdir "$AGY_DIR"
      tx_save "$AGY_CFG"
      if [[ -f $AGY_CFG ]]; then tx_save "$AGY_CFG.bak"; fi
      TITLE_SCRIPT="$AGY_DIR/agy-title.py"
      if [[ "$WANT_TITLE" -eq 1 ]]; then
        tx_save "$TITLE_SCRIPT"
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
    ]
    old_git = r"^git(\s+-C\s+(\S+|\"[^\"]+\"|'\''[^'\'']+'\''))?\s+(status|diff|log|show|branch|rev-parse|describe|merge-base|ls-files|ls-tree|cat-file|blame|tag|worktree\s+list)(\s+[^;&|]+)?$"
    for p in (old_git, old_git.replace(r"\"", "\"")):
        legacy_rules.update((f"command(regex:{p})", f"unsandboxed(regex:{p})"))
    legacy_rules.add("command(regex:^git (status( --short)?|diff( --stat| --name-only)?|log -1|rev-parse (HEAD|--short HEAD)|branch --show-current|tag --list|worktree list)$)")
    git_query = "^git( -C [A-Za-z0-9_./:~@][A-Za-z0-9_./:~@-]*)? (status( (--short|-s|-sb|--porcelain|--branch))*|diff( (--stat|--name-only|--name-status|--cached|--staged|--no-color|-U[0-9]+|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|log( (--oneline|--decorate|--stat|--graph|--no-merges|-n [0-9]+|-[0-9]+|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|show( (--stat|--name-only|--name-status|--oneline|--no-patch|-s|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|blame( (-L [0-9,+-]+|--line-porcelain|--|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|rev-parse( (--short|--abbrev-ref|--show-toplevel|--git-dir|--absolute-git-dir|--is-inside-work-tree|[A-Za-z0-9_./:~^@][A-Za-z0-9_./:~^@-]*))*|branch( (--show-current|--list|-a|--all|-v|-vv))*|tag( (--list|-l))*|ls-files( (-s|--stage|-m|-o|--exclude-standard|--|[A-Za-z0-9_./*?][A-Za-z0-9_./*?@-]*))*|worktree list( --porcelain)?)$"
    perms = cfg.setdefault("permissions", {})
    allow = perms.setdefault("allow", [])
    if not isinstance(allow, list):
        allow = []
    before_len = len(allow)
    allow = [r for r in allow if r not in legacy_rules]
    perms["allow"] = allow
    pruned = before_len - len(allow)
    added = 0
    for p in patterns + [git_query]:
        rules = [f"command(regex:{p})"]
        if p != git_query:
            rules.append(f"unsandboxed(regex:{p})")
        for r in rules:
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
    tx_mkdir "$CODEX_RULES_DIR"
    tx_save "$CODEX_RULES_DIR/caliper.rules"
    if [[ -f "$CODEX_RULES_DIR/herdr-multi-model-kit.rules" ]]; then
      tx_save "$CODEX_RULES_DIR/herdr-multi-model-kit.rules" remove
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
    tx_mkdir "$CODEX_DIR"
    CODEX_AGENTS_PATH="$CODEX_DIR/AGENTS.md"
    tx_check "$CODEX_AGENTS_PATH"
    TMP_AGENTS="$(mktemp)"
    TX_TMP=$TMP_AGENTS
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
    elif [[ $AWK_RC != 0 ]]; then
      exit "$AWK_RC"
    else
      if [[ -s "$TMP_AGENTS" ]]; then
        printf '\n' >> "$TMP_AGENTS"
      fi
      cat >> "$TMP_AGENTS" <<'EOF'
<!-- caliper:start -->
In Herdr (`$HC_TERMINAL_ID` set), consult `~/.agents/skills/caliper/SKILL.md` for engineering changes, diagnosis, design, review or coordination. Choose assistance by goal, risk and project rules. Handle routine builds and simple questions directly.
<!-- caliper:end -->
EOF
      tx_save "$CODEX_AGENTS_PATH"
      cat "$TMP_AGENTS" > "$CODEX_AGENTS_PATH"
      echo "  [OK] Codex auto-trigger -> $CODEX_AGENTS_PATH"
    fi
  fi
fi

# UI is opt-in even in interactive mode. Reconfiguration resets an omitted choice.
WANT_HERDR_UI=0
case "$INSTALL_HERDR_UI" in
  1|[Tt][Rr][Uu][Ee]) WANT_HERDR_UI=1 ;;
  0|[Ff][Aa][Ll][Ss][Ee]) WANT_HERDR_UI=0 ;;
  *) if [[ $RECONFIGURE == 0 ]]; then WANT_HERDR_UI=$SAVED_INSTALL_HERDR_UI; fi ;;
esac
if [[ $NO_HERDR_UI == 1 ]]; then WANT_HERDR_UI=0; fi
sync_herdr_ui "$WANT_HERDR_UI"

# Save .kit-config so future upgrades run with zero interactive prompts (use --reconfigure to change)
tx_save "$CONFIG_FILE"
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
TX_DONE=1
echo "  Installation Complete! Next Step:"
echo "  Open any project in Herdr and tell your coordinator:"
echo '  "Generate AGENTS.md for this repo using caliper"'
echo "=========================================================="
