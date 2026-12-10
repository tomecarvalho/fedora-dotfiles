#!/usr/bin/env bash

# Shared helpers for the Obsidian vault scripts.

# Print the vault config: <base> (vaults.yaml) merged with the drop-ins in
# ${XDG_CONFIG_HOME:-~/.config}/obsidian-vaults/*.yaml (e.g. stowed by another
# dotfiles repo). The `vaults` lists are appended in order; `root` should only
# be set in <base>.
# Arguments: <base config>
vaults_merged_config() {
  local base=$1
  local dropin_dir="${XDG_CONFIG_HOME:-$HOME/.config}/obsidian-vaults"
  local -a dropins=()

  if [[ -d "$dropin_dir" ]]; then
    mapfile -t dropins < <(find -L "$dropin_dir" -maxdepth 1 -type f \( -name '*.yaml' -o -name '*.yml' \) | sort)
  fi

  # shellcheck disable=SC2016 # $i is a yq variable
  yq eval-all '. as $i ireduce ({}; . *+ $i)' "$base" "${dropins[@]}"
}
