#!/usr/bin/env bash
# Sets KDE global shortcuts from the versioned niri binds.
# Binds whose action matches an entry in actions.yaml set that KDE action; other app spawns become command shortcuts.
# KDE defaults stay unless a niri bind takes their key.
# Usage: apply.sh [binds.kdl]

set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BINDS_FILE="${1:-"$DIR/../../../stow/.config/niri/dms/binds.kdl"}"
ACTIONS_FILE="$DIR/actions.yaml"
APPLICATIONS_DIR="${XDG_DATA_HOME:-"$HOME/.local/share"}/applications"
# Marks command shortcut desktop files created here, so stale ones can be removed
GENERATED_MARKER="X-Dotfiles-Generated=niri-binds"

# KWin consumes Shift on non-letter keys, so Shift+<key> triggers as its US-layout symbol
declare -A SHIFTED=(
  ['1']='!' ['2']='@' ['3']='#' ['4']='$' ['5']='%' ['6']='^' ['7']='&' ['8']='*' ['9']='(' ['0']=')'
  ['-']='_' ['=']='+' ['[']='{' [']']='}' ['\']='|' [';']=':' ["'"]='"' [',']='<' ['.']='>' ['/']='?' ['`']='~'
)

# Prints the KDE (Qt) form of a niri key combination. Fails for keys KDE can't bind.
to_kde_key() {
  local -a parts
  IFS=+ read -ra parts <<<"$1"
  local key="${parts[-1]}"
  local meta="" ctrl="" alt="" shift_mod="" mod

  for mod in "${parts[@]:0:${#parts[@]}-1}"; do
    case "${mod,,}" in
    mod | super | win) meta=1 ;;
    ctrl | control) ctrl=1 ;;
    alt) alt=1 ;;
    shift) shift_mod=1 ;;
    *) return 1 ;;
    esac
  done

  case "${key,,}" in
  [a-z] | f[1-9] | f1[0-9] | f2[0-4]) key="${key^^}" ;;
  [0-9]) ;;
  up | down | left | right | home | end | print | tab | return | space) key="${key^}" ;;
  backspace) key=Backspace ;;
  escape) key=Esc ;;
  delete) key=Del ;;
  insert) key=Ins ;;
  page_up) key=PgUp ;;
  page_down) key=PgDown ;;
  comma) key=',' ;;
  period) key='.' ;;
  slash) key='/' ;;
  backslash) key='\' ;;
  minus) key='-' ;;
  equal) key='=' ;;
  bracketleft) key='[' ;;
  bracketright) key=']' ;;
  semicolon) key=';' ;;
  apostrophe) key="'" ;;
  grave) key='`' ;;
  xf86audioraisevolume) key="Volume Up" ;;
  xf86audiolowervolume) key="Volume Down" ;;
  xf86audiomute) key="Volume Mute" ;;
  xf86audiomicmute) key="Microphone Mute" ;;
  xf86audioplay) key="Media Play" ;;
  xf86audiopause) key="Media Pause" ;;
  xf86audionext) key="Media Next" ;;
  xf86audioprev) key="Media Previous" ;;
  xf86audiostop) key="Media Stop" ;;
  xf86monbrightnessup) key="Monitor Brightness Up" ;;
  xf86monbrightnessdown) key="Monitor Brightness Down" ;;
  *) return 1 ;;
  esac

  if [[ -n "$shift_mod" && -n "${SHIFTED[$key]-}" ]]; then
    key="${SHIFTED[$key]}"
    shift_mod=""
  fi

  printf '%s' "${meta:+Meta+}${ctrl:+Ctrl+}${alt:+Alt+}${shift_mod:+Shift+}$key"
}

# Quotes a desktop entry Exec argument when needed.
quote_exec_arg() {
  if [[ "$1" =~ ^[A-Za-z0-9_./:=+,@%-]+$ ]]; then
    printf '%s' "$1"
  else
    local arg="${1//\\/\\\\}"
    arg="${arg//\"/\\\"}"
    arg="${arg//\`/\\\`}"
    arg="${arg//\$/\\\$}"
    printf '"%s"' "$arg"
  fi
}

# Appends a key to a tab-separated key list, skipping duplicates.
add_key() {
  local -n list="$1"
  [[ $'\t'"${list-}"$'\t' == *$'\t'"$2"$'\t'* ]] && return
  list="${list:+$list$'\t'}$2"
}

command -v yq >/dev/null || {
  echo "yq is required to read $ACTIONS_FILE" >&2
  exit 1
}

[[ -f "$BINDS_FILE" ]] || {
  echo "Binds file not found: $BINDS_FILE" >&2
  exit 1
}

if [[ "${XDG_CURRENT_DESKTOP-}" == *KDE* ]]; then
  echo "Warning: Plasma is running and may overwrite these changes. Run this from another session." >&2
fi

# Load KDE actions as rows of: component, action, tab-separated default keys, description, niri patterns
FIELD_SEP=$'\x1f'
PATTERN_SEP=$'\x1e'
declare -a row_component=() row_action=() row_defaults=() row_description=() row_patterns=() row_keys=()
while IFS="$FIELD_SEP" read -r component action defaults description patterns; do
  row_component+=("$component")
  row_action+=("$action")
  row_defaults+=("$defaults")
  row_description+=("$description")
  row_patterns+=("$patterns")
  row_keys+=("")
done < <(
  TAB=$'\t' FIELD_SEP="$FIELD_SEP" PATTERN_SEP="$PATTERN_SEP" yq -r '
    (
      ((.services // {}) | to_entries[] | .key as $file | .value | to_entries[]
        | {"component": "services/" + $file, "action": .key, "value": .value}),
      (del(.services) | to_entries[] | .key as $component | .value | to_entries[]
        | {"component": $component, "action": .key, "value": .value})
    )
    | [
        .component,
        .action,
        ((.value.default // ["none"]) | join(strenv(TAB))),
        (.value.description // ""),
        ((.value.niri // []) | join(strenv(PATTERN_SEP)))
      ]
    | join(strenv(FIELD_SEP))' "$ACTIONS_FILE"
)

# Read niri binds
declare -A claimed=() command_keys=() command_names=()
declare -a skipped=()
max_workspace=0
bind_re='^[[:space:]]*([^[:space:]{]+)([^{]*)\{(.*)\}[[:space:]]*$'
token_re='^[[:space:]]*("([^"]*)"|([^[:space:]";]+))'
title_re='hotkey-overlay-title="([^"]*)"'

while IFS= read -r line; do
  [[ "$line" =~ $bind_re ]] || continue
  niri_key="${BASH_REMATCH[1]}"
  props="${BASH_REMATCH[2]}"
  body="${BASH_REMATCH[3]}"

  tokens=()
  while [[ "$body" =~ $token_re ]]; do
    if [[ "${BASH_REMATCH[1]}" == \"* ]]; then
      tokens+=("${BASH_REMATCH[2]}")
    else
      tokens+=("${BASH_REMATCH[3]}")
    fi
    body="${body:${#BASH_REMATCH[0]}}"
  done
  ((${#tokens[@]})) || continue
  niri_action="${tokens[*]}"

  if ! kde_key="$(to_kde_key "$niri_key")"; then
    skipped+=("$niri_key ($niri_action)")
    continue
  fi

  matched=false
  for i in "${!row_component[@]}"; do
    IFS="$PATTERN_SEP" read -ra patterns <<<"${row_patterns[i]}"
    for pattern in "${patterns[@]}"; do
      # shellcheck disable=SC2053 # Patterns are globs
      if [[ -n "$pattern" && "$niri_action" == $pattern ]]; then
        add_key "row_keys[$i]" "$kde_key"
        matched=true
        break 2
      fi
    done
  done

  if [[ "$matched" == false && "${tokens[0]}" == spawn && ! "${tokens[1]-}" =~ ^(dms|sh|bash|niri)$ ]]; then
    exec_line=""
    for arg in "${tokens[@]:1}"; do
      exec_line+="${exec_line:+ }$(quote_exec_arg "$arg")"
    done
    add_key "command_keys[$exec_line]" "$kde_key"
    [[ "$props" =~ $title_re ]] && command_names["$exec_line"]="${BASH_REMATCH[1]}"
    matched=true
  fi

  if [[ "$matched" == true ]]; then
    claimed["$kde_key"]=1
    if [[ "$niri_action" =~ workspace\ ([0-9]+)$ ]] && ((BASH_REMATCH[1] > max_workspace)); then
      max_workspace="${BASH_REMATCH[1]}"
    fi
  else
    skipped+=("$niri_key ($niri_action)")
  fi
done <"$BINDS_FILE"

# Workspaces become virtual desktops in a single row
if ((max_workspace > 0)); then
  kwriteconfig6 --file kwinrc --group Desktops --key Number "$max_workspace"
  kwriteconfig6 --file kwinrc --group Desktops --key Rows 1
fi

# KDE actions: niri keys, then defaults no niri bind took
for i in "${!row_component[@]}"; do
  keys="${row_keys[i]}"
  IFS=$'\t' read -ra defaults <<<"${row_defaults[i]}"
  for key in "${defaults[@]}"; do
    [[ "$key" == none || -n "${claimed[$key]-}" ]] || add_key keys "$key"
  done
  keys="${keys:-none}"

  if [[ "${row_component[i]}" == services/* ]]; then
    kwriteconfig6 --file kglobalshortcutsrc --group services --group "${row_component[i]#services/}" \
      --key "${row_action[i]}" "$keys"
  else
    kwriteconfig6 --file kglobalshortcutsrc --group "${row_component[i]}" \
      --key "${row_action[i]}" "$keys,${row_defaults[i]},${row_description[i]}"
  fi
done

# Command shortcuts: hidden desktop files with a _launch shortcut, as System Settings' "Add Command" makes
mkdir -p "$APPLICATIONS_DIR"
shopt -s nullglob
for desktop_path in "$APPLICATIONS_DIR"/net.local.*.desktop; do
  grep -qxF "$GENERATED_MARKER" "$desktop_path" || continue
  kwriteconfig6 --file kglobalshortcutsrc --group services --group "$(basename "$desktop_path")" --key _launch --delete
  rm "$desktop_path"
done

for exec_line in "${!command_keys[@]}"; do
  id="$(tr -cs '[:alnum:]' '-' <<<"${exec_line,,}")"
  id="${id#-}"
  desktop_file="net.local.${id%-}.desktop"

  cat >"$APPLICATIONS_DIR/$desktop_file" <<EOF
[Desktop Entry]
Type=Application
Name=${command_names[$exec_line]:-$exec_line}
Exec=$exec_line
NoDisplay=true
StartupNotify=false
X-KDE-GlobalAccel-CommandShortcut=true
$GENERATED_MARKER
EOF
  kwriteconfig6 --file kglobalshortcutsrc --group services --group "$desktop_file" --key _launch "${command_keys[$exec_line]}"
done

echo "Set ${#command_keys[@]} command shortcut(s) and ${#row_component[@]} KDE action(s); $((max_workspace)) virtual desktop(s)."
if ((${#skipped[@]})); then
  echo "Skipped ${#skipped[@]} bind(s) without a KDE equivalent:"
  printf '  %s\n' "${skipped[@]}"
fi
echo "Takes effect on the next Plasma login."
