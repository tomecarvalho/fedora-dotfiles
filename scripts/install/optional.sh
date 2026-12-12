#!/usr/bin/env bash
# Installs optional software and services.

set -euo pipefail

# Default, ordered list of descriptive step names
ALL_STEPS=(
  jellyfin
  vscode_install
  vm_install
)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKGS_DIR="$SCRIPT_DIR/../../packages"
VM_PKGS_DIR="$PKGS_DIR/vm"

# shellcheck source=../utils/packages.sh
source "$SCRIPT_DIR/../utils/packages.sh"
# shellcheck source=../utils/steps.sh
source "$SCRIPT_DIR/../utils/steps.sh"

VIDEOS_DIR="$HOME/Videos"
SHOWS_DIR="$VIDEOS_DIR/shows"
FILMS_DIR="$VIDEOS_DIR/films"
JELLYFIN_MEDIA_DIR="/mnt/media"
JELLYFIN_SHOWS_DIR="$JELLYFIN_MEDIA_DIR/shows"
JELLYFIN_FILMS_DIR="$JELLYFIN_MEDIA_DIR/films"

jellyfin() {
  echo "[jellyfin] Set up Jellyfin media server"

  mkdir -p "$SHOWS_DIR"
  mkdir -p "$FILMS_DIR"

  sudo mkdir -p "$JELLYFIN_SHOWS_DIR"
  sudo mkdir -p "$JELLYFIN_FILMS_DIR"

  FSTAB_LINE_SHOWS="$SHOWS_DIR $JELLYFIN_SHOWS_DIR none bind 0 0"
  FSTAB_LINE_FILMS="$FILMS_DIR $JELLYFIN_FILMS_DIR none bind 0 0"

  grep -qsF "$FSTAB_LINE_SHOWS" /etc/fstab ||
    echo "$FSTAB_LINE_SHOWS" | sudo tee -a /etc/fstab

  grep -qsF "$FSTAB_LINE_FILMS" /etc/fstab ||
    echo "$FSTAB_LINE_FILMS" | sudo tee -a /etc/fstab

  sudo mount -a

  if id jellyfin &>/dev/null; then
    sudo setfacl -R -m u:jellyfin:rx "$SHOWS_DIR" "$FILMS_DIR"
    sudo setfacl -m u:jellyfin:x "$VIDEOS_DIR" "$HOME"
  else
    echo "[jellyfin] Warning: jellyfin user not found, skipping ACL setup"
  fi

  echo "[jellyfin] Done"
}

vscode_install() {
  local prefix="[vscode_install]"

  if command -v code &>/dev/null; then
    echo "$prefix VS Code is already installed"
    return
  fi

  echo "$prefix Add VS Code repository and install Code"
  sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc
  echo -e "[code]\nname=Visual Studio Code\nbaseurl=https://packages.microsoft.com/yumrepos/vscode\nenabled=1\nautorefresh=1\ntype=rpm-md\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc" | sudo tee /etc/yum.repos.d/vscode.repo >/dev/null
  echo "$prefix Install VS Code"
  sudo dnf in -y code
}

vm_install() {
  local prefix="[vm_install]"

  echo "$prefix Install VM packages"

  local pkg_file="$VM_PKGS_DIR/dnf.txt"
  local -a packages
  util_read_package_array "$pkg_file" packages || return 1

  echo "$prefix Installing ${#packages[@]} package(s) with dnf..."
  sudo dnf in -y "${packages[@]}"

  echo "$prefix Enable and start libvirt"
  sudo systemctl enable --now libvirtd
}

usage() {
  cat <<EOF
Usage: $0 [-s "step1,step2" | -s "name1,name2"] [-l]

Options:
  -s, --steps   Comma-separated list of steps to run. Accepts either descriptive names or (deprecated) numbers.
                Steps run in the default order; duplicates are ignored.
                Examples: -s "jellyfin,vscode_install" or -s "1,2"
  -l, --list    List all available steps in order.
  -h, --help    Show this help message.

Available steps (in order):
EOF
  util_print_step_list
}

util_run_steps "$@"
