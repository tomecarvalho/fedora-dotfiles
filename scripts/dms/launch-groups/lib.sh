#!/usr/bin/env bash

# Shared helpers for the launch-group scripts.

# Set $config to the launch-group config to read:
# - $LAUNCH_GROUPS_CONFIG, if set, as is;
# - otherwise <base> (config.yaml next to launch-group.sh) merged with the
#   drop-ins in ${XDG_CONFIG_HOME:-~/.config}/launch-groups/*.yaml
#   (e.g. stowed by another dotfiles repo). Later files win on conflicts.
# Arguments: <base config>
launch_groups_load_config() {
  local base=$1
  local dropin_dir="${XDG_CONFIG_HOME:-$HOME/.config}/launch-groups"
  local -a dropins=()

  if [ -n "${LAUNCH_GROUPS_CONFIG:-}" ]; then
    config=$LAUNCH_GROUPS_CONFIG
    return 0
  fi

  if [ -d "$dropin_dir" ]; then
    mapfile -t dropins < <(find -L "$dropin_dir" -maxdepth 1 -type f \( -name '*.yaml' -o -name '*.yml' \) | sort)
  fi

  if [ ${#dropins[@]} -eq 0 ]; then
    config=$base
    return 0
  fi

  [ -r "$base" ] || return 1

  config=$(mktemp "${TMPDIR:-/tmp}/launch-groups.XXXXXX.yaml") || return 1
  # shellcheck disable=SC2064 # expand now: $config is the file to remove
  trap "rm -f -- '$config'" EXIT

  # shellcheck disable=SC2016 # $i is a yq variable
  yq eval-all '. as $i ireduce ({}; . * $i)' "$base" "${dropins[@]}" >"$config"
}
