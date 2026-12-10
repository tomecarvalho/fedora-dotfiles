#!/usr/bin/env bash

# Stow helpers shared by this repository and repositories that extend it.

# Symlink every package in a stow directory into its target.
# Package targets:
#   .<name>  -> ~/.<name> (and .agents also -> ~/.claude)
#   system   -> / (with sudo)
#   other    -> ~
# Arguments: <stow_dir> [-n|--no|--simulate] [--adopt] [--skip-system]
util_stow_dir() {
  local prefix="[stow_apply]"
  local stow_dir="${1-}"
  local -a stow_flags=(--restow --no-folding)
  local dry_run=0
  local skip_system=0

  if [[ -z "$stow_dir" ]]; then
    echo "$prefix Usage: util_stow_dir <stow_dir> [options]" >&2
    return 2
  fi
  shift

  while [[ $# -gt 0 ]]; do
    case "$1" in
    -n | --no | --simulate)
      dry_run=1
      stow_flags+=(--simulate --verbose)
      ;;
    --adopt)
      stow_flags+=(--adopt)
      ;;
    --skip-system)
      skip_system=1
      ;;
    *)
      echo "$prefix Unknown option: $1 (supported: -n, --no, --simulate, --adopt, --skip-system)" >&2
      return 2
      ;;
    esac
    shift
  done

  if ((dry_run)); then
    echo "$prefix DRY RUN: no changes will be made"
  fi

  echo "$prefix Symlink stow-managed files into their target directories"

  local stow_bin
  stow_bin="$(type -P stow || true)"

  if [[ -z "$stow_bin" ]]; then
    echo "$prefix GNU Stow is not installed. Install it first and re-run this step." >&2
    return 1
  fi

  if [[ ! -d "$stow_dir" ]]; then
    echo "$prefix Stow directory not found at $stow_dir" >&2
    return 1
  fi

  local -a packages=()
  local package

  while IFS= read -r package; do
    [[ -n "$package" ]] && packages+=("$package")
  done < <(find "$stow_dir" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort)

  if [[ ${#packages[@]} -eq 0 ]]; then
    echo "$prefix No stow packages found in $stow_dir"
    return 0
  fi

  # Same stow package, additional install roots
  # E.g. Claude Code needs ~/.claude/skills - it doesn't read from ~/.agents
  local -A alternate_targets=(
    [.agents]="$HOME/.claude"
  )

  # Files stow can't rename: symlink [link under $HOME] -> [source under $HOME]
  # Claude Code reads ~/.claude/CLAUDE.md, not AGENTS.md.
  local -A extra_links=()
  if [[ -f "$stow_dir/.agents/AGENTS.md" ]]; then
    extra_links[".claude/CLAUDE.md"]=".agents/AGENTS.md"
  fi

  echo "$prefix Stowing ${#packages[@]} package(s) from $stow_dir"

  local failed=0
  local package_target
  local -a targets
  local -a stow_command
  local -a extra_flags

  for package in "${packages[@]}"; do
    package_target="$HOME"

    if [[ "$package" == .* ]]; then
      package_target="$HOME/$package"
    elif [[ "$package" == system ]]; then
      if ((skip_system)); then
        echo "$prefix Skipping package: $package"
        continue
      fi
      package_target="/"
    fi

    targets=("$package_target")
    if [[ -n "${alternate_targets[$package]+x}" ]]; then
      targets+=("${alternate_targets[$package]}")
    fi

    for package_target in "${targets[@]}"; do
      stow_command=("$stow_bin")
      extra_flags=()

      # AGENTS.md is exposed as CLAUDE.md in the alternate target (see extra_links)
      if [[ "$package" == .agents && "$package_target" == "$HOME/.claude" ]]; then
        extra_flags+=(--ignore='^AGENTS\.md$')
      fi

      if [[ "$package" == system ]] && ((!dry_run)); then
        stow_command=(sudo "$stow_bin")
      fi

      echo "$prefix Stowing package: $package (target: $package_target)"
      ((dry_run)) || mkdir -p "$package_target"
      "${stow_command[@]}" "${stow_flags[@]}" "${extra_flags[@]}" --dir "$stow_dir" --target "$package_target" "$package" ||
        {
          echo "$prefix Failed to stow package: $package" >&2
          failed=1
        }
    done
  done

  local link_path link_target
  for link_path in "${!extra_links[@]}"; do
    link_target="$HOME/${extra_links[$link_path]}"
    link_path="$HOME/$link_path"

    if ((dry_run)); then
      echo "$prefix Would link $link_path -> $link_target"
      continue
    fi

    mkdir -p "$(dirname "$link_path")"
    ln -sfn "$link_target" "$link_path" || {
      echo "$prefix Failed to link $link_path" >&2
      failed=1
      continue
    }
    echo "$prefix Linked $link_path -> $link_target"
  done

  return "$failed"
}
