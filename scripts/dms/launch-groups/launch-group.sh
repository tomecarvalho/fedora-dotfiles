#!/usr/bin/env bash

# Launch a group of applications on monitor/workspace positions selected from
# the currently connected outputs. Supports Niri and Hyprland.
#
# Usage:
#   launch-group.sh <group>
#   launch-group.sh --list
#
# The group definitions live in config.yaml next to this script, merged with
# any drop-ins in ${XDG_CONFIG_HOME:-~/.config}/launch-groups/*.yaml.

set -u

script_dir=$(dirname "$(readlink -f "$0")")
poll_attempts=${LAUNCH_GROUPS_POLL_ATTEMPTS:-40}
poll_delay=${LAUNCH_GROUPS_POLL_DELAY:-0.25}

die() {
  printf 'launch-group: %s\n' "$*" >&2
  exit 1
}

command -v jq >/dev/null 2>&1 || die "jq is not available"
command -v yq >/dev/null 2>&1 || die "yq is not available (install the yq package)"

# shellcheck source=lib.sh
source "$script_dir/lib.sh"
# shellcheck source=../../utils/wm.sh
source "$script_dir/../../utils/wm.sh"
wm_name >/dev/null || die "no supported window manager is running (Niri or Hyprland)"
launch_groups_load_config "$script_dir/config.yaml" ||
  die "could not load config"
[ -r "$config" ] || die "missing config: $config"

profile=$(wm_outputs 2>/dev/null | jq -er 'join("+")') ||
  die "could not query the outputs"

list_groups() {
  yq -r '.groups | keys[]' "$config"
}

if [ "${1:-}" = "--list" ]; then
  list_groups
  exit 0
fi

group=${1:-}
[ -n "$group" ] || die "usage: $0 <group>"

matches=$(GROUP="$group" PROFILE="$profile" yq -r '
  .groups[strenv(GROUP)].displays[strenv(PROFILE)][] |
  [.app_id, .output, (.workspace | tostring), .command, (.reuse | tostring)] | join("\t")
' "$config" 2>/dev/null) ||
  die "could not read display profile '$profile' for group '$group' from $config"
[ -n "$matches" ] ||
  die "no definition for group '$group' on display profile '$profile'"

window_for_app() {
  local app_regex=$1
  wm_windows 2>/dev/null | jq -er --arg app "$app_regex" '
    first(.[] | select((.app_id // "") | test($app))) | .id // empty
  ' 2>/dev/null || true
}

window_for_new_app() {
  local app_regex=$1 existing_ids=$2
  wm_windows 2>/dev/null | jq -er --arg app "$app_regex" --arg existing "$existing_ids" '
    ($existing | split("\n") | map(select(length > 0))) as $old_ids |
    first(.[] | select(((.app_id // "") | test($app)) and
      (.id as $id | ($old_ids | index($id) | not)))) |
    .id // empty
  ' 2>/dev/null || true
}

launched=0
failed=0
while IFS=$'\t' read -r app_regex output workspace command reuse; do
  [ -n "${command:-}" ] || {
    printf 'launch-group: empty command for app %s\n' "$app_regex" >&2
    failed=1
    continue
  }

  case "$reuse" in
  true)
    window_id=$(window_for_app "$app_regex")
    ;;
  false)
    window_id=
    ;;
  *)
    printf 'launch-group: reuse must be true or false for app %s\n' "$app_regex" >&2
    failed=1
    continue
    ;;
  esac

  if [ -z "$window_id" ]; then
    existing_ids=$(wm_windows 2>/dev/null | jq -r '.[].id' 2>/dev/null || true)
    wm_spawn "$command" ||
      die "could not launch '$command'"

    for ((attempt = 0; attempt < poll_attempts; attempt++)); do
      sleep "$poll_delay"
      if [ "$reuse" = true ]; then
        window_id=$(window_for_app "$app_regex")
      else
        window_id=$(window_for_new_app "$app_regex" "$existing_ids")
      fi
      [ -n "$window_id" ] && break
    done
  fi

  if [ -z "$window_id" ]; then
    printf 'launch-group: timed out waiting for app matching %s\n' "$app_regex" >&2
    failed=1
    continue
  fi

  wm_move_window "$window_id" "$output" "$workspace" ||
    die "could not move window $window_id to workspace $workspace of output '$output'"
  launched=$((launched + 1))
done <<<"$matches"

[ "$failed" -eq 0 ] ||
  die "group '$group' completed with errors"

