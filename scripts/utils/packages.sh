#!/usr/bin/env bash

# Package list utility helpers.

# Read a package list file into an array, skipping blank lines and comments.
# Arguments: <file> <array name>
# Returns 1 if the file doesn't exist.
util_read_package_array() {
  local pkg_file="$1"
  local -n _util_packages="$2"

  if [[ ! -f "$pkg_file" ]]; then
    echo "Package list not found: $pkg_file" >&2
    return 1
  fi

  mapfile -t _util_packages < <(grep -vE '^\s*($|#)' "$pkg_file" | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')
}

# Print a package list file, one entry per line, skipping blank lines and
# comments. Kept for callers that split its output; prefer
# util_read_package_array.
util_read_package_list() {
  local -a _util_list

  util_read_package_array "$1" _util_list || exit 1
  printf '%s\n' "${_util_list[@]}"
}
