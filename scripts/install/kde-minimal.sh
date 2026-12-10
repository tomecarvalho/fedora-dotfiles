#!/usr/bin/env bash
# Installs a minimal KDE session for HDR content and gaming, with shortcuts mirroring niri.

set -euo pipefail

# Referenced by util_run_steps in the sourced steps.sh helper.
# shellcheck disable=SC2034
ALL_STEPS=(
  dnf_install
  shortcuts
)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKGS_DIR="$SCRIPT_DIR/../../packages"
KDE_MINIMAL_PKGS_DIR="$PKGS_DIR/kde-minimal"

# shellcheck source=../utils/packages.sh
source "$SCRIPT_DIR/../utils/packages.sh"
# shellcheck source=../utils/steps.sh
source "$SCRIPT_DIR/../utils/steps.sh"

dnf_install() {
  echo "[dnf_install] Install DNF packages"

  local pkg_file="$KDE_MINIMAL_PKGS_DIR/dnf.txt"
  local -a packages
  util_read_package_array "$pkg_file" packages || return 1

  echo "[dnf_install] Installing ${#packages[@]} package(s) with dnf..."
  sudo dnf in -y --setopt=install_weak_deps=False "${packages[@]}"
}

shortcuts() {
  echo "[shortcuts] Set KDE shortcuts from the niri binds"
  "$SCRIPT_DIR/../kde/niri-shortcuts/apply.sh"
}

usage() {
  cat <<EOF
Usage: $0 [-s "step1,step2" | -s "name1,name2"] [-l]

Options:
  -s, --steps   Comma-separated list of steps to run. Accepts either descriptive names or (deprecated) numbers.
                Steps run in the default order; duplicates are ignored.
                Examples: -s "dnf_install" or -s "1"
  -l, --list    List all available steps in order.
  -h, --help    Show this help message.

Available steps (in order):
EOF
  util_print_step_list
}

util_run_steps "$@"
