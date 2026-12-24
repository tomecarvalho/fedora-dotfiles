#!/usr/bin/env bash

# Window manager helpers for Niri and Hyprland, with the same interface for both.
#
# Windows are JSON objects: { id: string, app_id: string, title: string, pid: number }.
# Workspaces are 1-based positions on an output, as in Niri.

# Print the running window manager: niri or hyprland.
wm_name() {
  if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    echo hyprland
  elif [ -n "${NIRI_SOCKET:-}" ]; then
    echo niri
  else
    return 1
  fi
}

# Print the names of the active outputs as a sorted JSON array.
wm_outputs() {
  case "$(wm_name)" in
  hyprland) hyprctl monitors -j | jq -e 'map(.name) | sort' ;;
  niri) niri msg -j outputs | jq -e 'keys | sort' ;;
  *) return 1 ;;
  esac
}

# Print all windows as a JSON array.
wm_windows() {
  case "$(wm_name)" in
  hyprland) hyprctl clients -j | jq 'map({ id: .address, app_id: .class, title, pid })' ;;
  niri) niri msg -j windows | jq 'map({ id: (.id | tostring), app_id, title, pid })' ;;
  *) return 1 ;;
  esac
}

# Print the focused window. Fails if there is none.
wm_focused_window() {
  case "$(wm_name)" in
  hyprland)
    hyprctl activewindow -j |
      jq -e 'select(.address) | { id: .address, app_id: .class, title, pid }'
    ;;
  niri)
    niri msg -j focused-window |
      jq -e 'select(.) | { id: (.id | tostring), app_id, title, pid }'
    ;;
  *) return 1 ;;
  esac
}

# Run a shell command as a child of the window manager.
# Arguments: <command>
wm_spawn() {
  case "$(wm_name)" in
  hyprland) _wm_hyprland_dispatch "hl.dsp.exec_cmd($(_wm_lua_string "$1"))" ;;
  niri) niri msg action spawn-sh -- "$1" >/dev/null ;;
  *) return 1 ;;
  esac
}

# Move a window to a workspace of an output, without focusing it.
# Arguments: <window id> <output> <workspace>
wm_move_window() {
  local window=$1 output=$2 workspace=$3 id

  case "$(wm_name)" in
  hyprland)
    id=$(_wm_hyprland_workspace_id "$output" "$workspace") || return 1
    _wm_hyprland_dispatch "hl.dsp.window.move({ window = \"address:$window\", workspace = \"$id\", follow = false })" ||
      return 1
    # A workspace that didn't exist yet is created on the focused output
    if ! _wm_hyprland_is_on "$window" "$id" "$output"; then
      _wm_hyprland_dispatch "hl.dsp.workspace.move({ workspace = \"$id\", monitor = $(_wm_lua_string "$output") })"
      # Dispatchers also report success for windows that don't exist
      _wm_hyprland_is_on "$window" "$id" "$output"
    fi
    ;;
  niri)
    niri msg action move-window-to-monitor --id "$window" "$output" >/dev/null &&
      niri msg action move-window-to-workspace --window-id "$window" "$workspace" >/dev/null
    ;;
  *) return 1 ;;
  esac
}

# Hyprland's workspace IDs are shared by all outputs: print the nth one that isn't on another output.
# Arguments: <output> <workspace>
_wm_hyprland_workspace_id() {
  hyprctl workspaces -j | jq -er --arg output "$1" --argjson n "$2" '
    map(select(.monitor != $output) | .id) as $taken |
    [range(1; $n + ($taken | length) + 1)] - $taken | .[$n - 1]
  '
}

# Arguments: <window address> <workspace ID> <output>
_wm_hyprland_is_on() {
  local windows workspaces
  windows=$(hyprctl clients -j) && workspaces=$(hyprctl workspaces -j) || return 1
  jq -en --arg window "$1" --argjson id "$2" --arg output "$3" \
    --argjson windows "$windows" --argjson workspaces "$workspaces" '
      any($windows[]; .address == $window and .workspace.id == $id) and
      any($workspaces[]; .id == $id and .monitor == $output)
    ' >/dev/null
}

# hyprctl reports some failures only through its output.
_wm_hyprland_dispatch() {
  local output
  output=$(hyprctl dispatch "$1") && [ "$output" = ok ] && return 0
  printf 'hyprctl dispatch: %s\n' "$output" >&2
  return 1
}

# JSON strings are valid Lua ones, except for \u escapes (control characters) and \/ (not output by jq).
_wm_lua_string() {
  jq -n --arg value "$1" '$value'
}
