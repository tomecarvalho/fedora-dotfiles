#!/usr/bin/env bash
# Installs and configures general software and services.

OH_MY_ZSH_INSTALL_URL="https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh"
NVM_INSTALL_URL="https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh"
US_PT_KEYBOARD_LAYOUT_GITHUB_SUFFIX="tomecarvalho/us-pt-keyboard-layout.git"

BLEX_MONO_NERD_FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/download/v3.5.1/IBMPlexMono.zip"

OUCH_VERSION="0.8.3"
OUCH_URL="https://github.com/ouch-org/ouch/releases/download/$OUCH_VERSION/ouch-x86_64-unknown-linux-gnu.tar.gz"

set -euo pipefail

# Default, ordered list of descriptive step names
ALL_STEPS=(
  set_hostname
  dnf_up
  rpm_fusion
  repos
  copr
  dnf_install
  codecs
  flatpak_install
  snap_install
  system_services
  ca_bundle_symlink
  us_pt_keyboard_layout
  oh_my_zsh
  oh_my_zsh_plugins
  starship_install
  snapper
  aliases
  blex_mono_nerd_font
  set_fonts_ibm_plex
  stow_apply
  desktop_database
  yazi_plugins
  niri_dms
  hyprland_dms
  dms_greeter
  gcr_ssh_agent
  node_install
)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ALIASES_DIR="$SCRIPT_DIR/../../aliases"
PKGS_DIR="$SCRIPT_DIR/../../packages"
GENERAL_PKGS_DIR="$PKGS_DIR/general"
STOW_DIR="$SCRIPT_DIR/../../stow"

# shellcheck source=../utils/packages.sh
source "$SCRIPT_DIR/../utils/packages.sh"
# shellcheck source=../utils/core.sh
source "$SCRIPT_DIR/../utils/core.sh"
# shellcheck source=../utils/steps.sh
source "$SCRIPT_DIR/../utils/steps.sh"
# shellcheck source=../utils/stow.sh
source "$SCRIPT_DIR/../utils/stow.sh"

set_hostname() {
  echo "[set_hostname] Set hostname based on devices.yaml"

  if ! "$SCRIPT_DIR/../hostname/set-hostname.sh"; then
    echo "[set_hostname] Failed to set hostname" >&2
  fi
}

dnf_up() {
  echo "[dnf_up] Update packages"
  sudo dnf up -y --refresh
}

rpm_fusion() {
  echo "[rpm_fusion] Enable RPM Fusion Free and Nonfree"

  local fedora_version
  fedora_version="$(rpm -E %fedora)"

  sudo dnf in -y https://download1.rpmfusion.org/free/fedora/rpmfusion-free-release-"$fedora_version".noarch.rpm
  sudo dnf in -y https://download1.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-"$fedora_version".noarch.rpm
}

repos() {
  echo "[repos] Enable additional repositories"

  local repos_file="$GENERAL_PKGS_DIR/repos.txt"
  local -a repos
  util_read_package_array "$repos_file" repos || return 1

  if [[ ${#repos[@]} -eq 0 ]]; then
    echo "[repos] No additional repositories to enable"
    return
  fi

  echo "[repos] Enabling ${#repos[@]} additional repository(ies)..."
  for repo in "${repos[@]}"; do
    sudo dnf config-manager addrepo --from-repofile="$repo"
  done
}

copr() {
  echo "[copr] Enable COPR repositories"

  local copr_file="$GENERAL_PKGS_DIR/copr.txt"
  local -a repos
  util_read_package_array "$copr_file" repos || return 1

  if [[ ${#repos[@]} -eq 0 ]]; then
    echo "[copr] No COPR repositories to enable"
    return
  fi

  echo "[copr] Enabling ${#repos[@]} COPR repository(ies)..."

  for repo in "${repos[@]}"; do
    sudo dnf copr enable -y "$repo"
  done
}

dnf_install() {
  echo "[dnf_install] Install DNF packages"

  local pkg_file="$GENERAL_PKGS_DIR/dnf.txt"
  local -a packages
  util_read_package_array "$pkg_file" packages || return 1

  echo "[dnf_install] Installing ${#packages[@]} package(s) with dnf..."
  sudo dnf in -y --allowerasing "${packages[@]}"
}

codecs() {
  # https://rpmfusion.org/Howto/Multimedia

  local prefix="[codecs]"

  echo "$prefix Switch to full ffmpeg"
  sudo dnf swap -y ffmpeg-free ffmpeg --allowerasing

  echo "$prefix Install additional codecs"
  sudo dnf group install -y multimedia --setopt="install_weak_deps=False" --exclude=PackageKit-gstreamer-plugin

  echo "$prefix Install packages for DVD"
  sudo dnf install -y rpmfusion-free-release-tainted
  sudo dnf --repo=rpmfusion-free-tainted install -y libdvdcss

  echo "$prefix Install various firmwares from nonfree tainted"
  sudo dnf install -y rpmfusion-nonfree-release-tainted
  sudo dnf --repo=rpmfusion-nonfree-tainted install -y "*-firmware"

  echo "$prefix Delete GStreamer registry cache to fix H265/E-AC-3 playback"
  rm -f ~/.cache/gstreamer-1.0/registry.x86_64.bin
}

flatpak_install() {
  local prefix="[flatpak_install]"

  echo "$prefix Enable Flathub"
  flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

  echo "$prefix Installing Flatpak packages"

  local pkg_file="$GENERAL_PKGS_DIR/flatpak.txt"
  local -a packages
  util_read_package_array "$pkg_file" packages || return 1

  if [[ ${#packages[@]} -eq 0 ]]; then
    echo "$prefix No packages to install"
    return
  fi

  echo "$prefix Installing ${#packages[@]} package(s) with flatpak..."
  for package in "${packages[@]}"; do
    flatpak install -y flathub "$package"
  done
}

snap_install() {
  local prefix="[snap_install]"

  echo "$prefix Install Snap packages"

  local pkg_file="$GENERAL_PKGS_DIR/snap.txt"
  local -a packages
  util_read_package_array "$pkg_file" packages || return 1

  if [[ ${#packages[@]} -eq 0 ]]; then
    echo "$prefix No packages to install"
    return
  fi

  echo "$prefix Enabling snapd service..."
  sudo systemctl enable --now snapd.socket
  sudo ln -sf /var/lib/snapd/snap /snap 2>/dev/null || true

  echo "$prefix Waiting for snapd to finish seeding..."
  if ! timeout 600 sudo snap wait system seed.loaded; then
    echo "$prefix snapd did not finish seeding in time" >&2
    return 1
  fi

  echo "$prefix Installing ${#packages[@]} package(s) with snap..."
  for package in "${packages[@]}"; do
    sudo snap install "$package"
  done
}

system_services() {
  local prefix="[system_services]"

  echo "$prefix Enable system services"

  sudo systemctl enable --now NetworkManager
  sudo systemctl enable --now bluetooth

  systemctl --user enable --now \
    pipewire.socket \
    pipewire-pulse.socket \
    wireplumber.service
}

# Without it, stowed desktop entries that override a system one don't open its links (e.g. spotify:)
desktop_database() {
  echo "[desktop_database] Register the MIME types of the stowed desktop entries"
  update-desktop-database "$HOME/.local/share/applications"
}

niri_dms() {
  local prefix="[niri_dms]"

  echo "$prefix Attach DMS to the Niri user service"
  systemctl --user daemon-reload
  systemctl --user add-wants niri.service dms

  echo "$prefix Enable and start the Dsearch user indexer"
  systemctl --user enable --now dsearch.service
}

hyprland_dms() {
  local prefix="[hyprland_dms]"

  echo "$prefix Attach DMS and XDG autostart to the Hyprland user session"
  systemctl --user daemon-reload
  systemctl --user add-wants hyprland-session.target dms xdg-desktop-autostart.target
}

dms_greeter() {
  local prefix="[dms_greeter]"

  if ! command -v dms-greeter >/dev/null 2>&1; then
    echo "$prefix dms-greeter is not installed" >&2
    return 1
  fi

  echo "$prefix Install and enable DMS Greeter"
  DMS_PRIVESC=sudo dms-greeter install --yes
}

gcr_ssh_agent() {
  local prefix="[gcr_ssh_agent]"

  echo "$prefix Enable GNOME Keyring and GCR SSH agent socket"
  systemctl --user enable --now gnome-keyring-daemon.socket gcr-ssh-agent.socket
}

# Symlink the system CA bundle to the location expected by some tools, if not already set up.
ca_bundle_symlink() {
  local prefix="[ca_bundle_symlink]"

  echo "$prefix Set up /etc/pki/tls/certs/ca-bundle.crt symlink"

  local target="/etc/pki/tls/certs/ca-bundle.crt"
  local source="/etc/ssl/certs/ca-bundle.crt"

  # If target already exists, exit.
  if [[ -e "$target" ]]; then
    echo "$prefix $target already exists, skipping symlink setup"
    return
  fi

  # If source doesn't exist, warn and exit.
  if [[ ! -e "$source" ]]; then
    echo "$prefix Warning: source CA bundle not found at $source. Cannot create symlink at $target." >&2
    return 1
  fi

  sudo ln -s "$source" "$target"

  echo "$prefix Created symlink from $source to $target"
}

oh_my_zsh() {
  echo "[oh_my_zsh] Install oh-my-zsh"

  if [[ -d "$HOME/.oh-my-zsh" ]]; then
    echo "oh-my-zsh is already installed at $HOME/.oh-my-zsh"
  else
    sh -c "$(curl -fsSL $OH_MY_ZSH_INSTALL_URL)"
  fi
}

oh_my_zsh_plugins() {
  local plugins="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/plugins"

  echo "[oh_my_zsh_plugins] Install zsh-nvm"
  git clone https://github.com/lukechilds/zsh-nvm "$plugins/zsh-nvm"

  echo "[oh_my_zsh_plugins] Install zsh-autosuggestions"
  git clone https://github.com/zsh-users/zsh-autosuggestions "$plugins/zsh-autosuggestions"
}

starship_install() {
  local prefix="[starship]"
  echo "$prefix Install starship prompt"

  if command -v starship &>/dev/null; then
    echo "$prefix starship is already installed at $(command -v starship)"
  else
    curl -sS https://starship.rs/install.sh | sh -s -- --yes
  fi
}

node_install() {
  local prefix="[node_install]"

  echo "$prefix Removing Node packages and installing NVM, PNPM"
  sudo dnf remove -y nodejs nodejs-docs nodejs-full-i18n nodejs-npm

  # Install NVM if not already installed in ~/.nvm
  if [[ -d "$HOME/.nvm" ]]; then
    echo "$prefix NVM is already installed"
  else
    echo "$prefix Installing NVM"
    curl -o- "$NVM_INSTALL_URL" | bash
  fi

  # Load NVM
  local nvm_dir="$HOME/.nvm"
  # shellcheck source=/dev/null
  [ -s "$nvm_dir/nvm.sh" ] && \. "$nvm_dir/nvm.sh"

  echo "$prefix Installing latest LTS version of Node via NVM"
  nvm install --lts

  echo "$prefix Setting LTS as default Node version"
  nvm use --lts
  nvm alias default node

  echo "$prefix Installing PNPM globally via NPM"
  npm install -g pnpm

  echo "$prefix Set up PNPM global packages directory"
  pnpm setup
}

us_pt_keyboard_layout() {
  echo "[us_pt_keyboard_layout] Install the us-pt keyboard layout"

  local layout_dir="$HOME/us-pt-keyboard-layout"

  if [[ ! -d "$layout_dir" ]]; then
    echo "[us_pt_keyboard_layout] Attempting to clone us-pt-keyboard-layout via SSH..."

    if ! git clone "git@github.com:$US_PT_KEYBOARD_LAYOUT_GITHUB_SUFFIX" "$layout_dir"; then
      echo "[us_pt_keyboard_layout] Failed to clone via SSH. Attempting via HTTPS..."

      if ! git clone "https://github.com/$US_PT_KEYBOARD_LAYOUT_GITHUB_SUFFIX" "$layout_dir"; then
        echo "[us_pt_keyboard_layout] Failed to clone us-pt-keyboard-layout via HTTPS."
        return 1
      fi
    fi
  fi

  local install_script="$layout_dir/linux/install.sh"

  if [[ -f "$install_script" ]]; then
    echo "[us_pt_keyboard_layout] Running install script at $install_script"
    sudo bash "$install_script"
  else
    echo "[us_pt_keyboard_layout] Install script not found at $install_script"
    return 1
  fi
}

# The step is named after the tool; `sudo snapper` runs the binary, not this function.
# shellcheck disable=SC2032,SC2033
snapper() {
  echo "[snapper] Configure snapper for Btrfs snapshots"

  # Create a snapper config for the root filesystem
  if grep -q "^root[[:space:]]" < <(sudo snapper list); then
    echo "[snapper] Snapper config for root already exists"
  else
    echo "[snapper] Creating snapper config for root"
    sudo snapper -c root create-config /
  fi

  # Set up automatic snapshots via systemd timers
  echo "[snapper] Enabling snapper-timeline.timer and snapper-cleanup.timer"
  sudo systemctl enable --now snapper-timeline.timer
  sudo systemctl enable --now snapper-cleanup.timer
}

aliases() {
  echo "[aliases] Symlink aliases/.aliases to ~/.aliases"

  local target="$HOME/.aliases"
  local source="$ALIASES_DIR/.aliases"

  if [[ -L "$target" ]]; then
    if [[ "$(readlink "$target")" == "$source" ]]; then
      echo "[aliases] Alias file is already correctly symlinked"
      return
    else
      echo "[aliases] Alias file is a symlink to the wrong location. Removing."
      rm "$target"
    fi
  elif [[ -e "$target" ]]; then
    echo "[aliases] Alias file already exists and is not a symlink. Please remove or rename $target and re-run this step."
    return
  fi

  ln -s "$source" "$target"
  echo "[aliases] Symlinked $source to $target"
}

blex_mono_nerd_font() {
  echo "[blex_mono_nerd_font] Install Blex Mono Nerd Font"

  local font_name="BlexMonoNerdFont"
  local font_dir="/usr/local/share/fonts/$font_name"

  util_install_font "[blex_mono_nerd_font]" "$font_name" "$BLEX_MONO_NERD_FONT_URL" "$font_dir"
}

set_fonts() {
  local font_option="${1:-}"
  local monospace_font
  local sans_serif_font

  case "$font_option" in
  ibm_plex)
    monospace_font="Blex Mono Nerd Font"
    sans_serif_font="IBM Plex Sans"
    serif_font="IBM Plex Serif"
    ;;
  *)
    echo "Usage: set_fonts {ibm_plex}" >&2
    return 2
    ;;
  esac

  local prefix="[set_fonts $font_option]"
  local config_dir="$HOME/.config/fontconfig/conf.d"
  mkdir -p "$config_dir"

  cat >"$config_dir/99-monospace.conf" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <alias>
    <family>monospace</family>
    <prefer>
      <family>$monospace_font</family>
    </prefer>
  </alias>
</fontconfig>
EOF

  cat >"$config_dir/99-sans-serif.conf" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <alias>
    <family>sans-serif</family>
    <prefer>
      <family>$sans_serif_font</family>
    </prefer>
  </alias>
</fontconfig>
EOF

  cat >"$config_dir/99-serif.conf" <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <alias>
    <family>serif</family>
    <prefer>
      <family>$serif_font</family>
    </prefer>
  </alias>
</fontconfig>
EOF

  sudo fc-cache -fv

  echo "$prefix Set monospace to $monospace_font"
  echo "$prefix Set sans-serif to $sans_serif_font"
  echo "$prefix Set serif to $serif_font"
}

set_fonts_ibm_plex() { set_fonts ibm_plex; }

plymouth_theme() {
  local prefix="[plymouth_theme]"

  echo "$prefix Set Plymouth theme"
  sudo plymouth-set-default-theme -R bgrt
}

stow_apply() {
  util_stow_dir "$STOW_DIR" "$@"
}

# Installs the plugins pinned in ~/.config/yazi/package.toml (stowed by stow_apply).
# ouch.yazi shells out to the `ouch` binary, which Fedora doesn't package.
yazi_plugins() {
  local prefix="[yazi_plugins]"

  if ! command -v ya >/dev/null 2>&1; then
    echo "$prefix ya (yazi) is not installed" >&2
    return 1
  fi

  if [[ ! -f "$HOME/.config/yazi/package.toml" ]]; then
    echo "$prefix ~/.config/yazi/package.toml not found. Run the stow_apply step first." >&2
    return 1
  fi

  echo "$prefix Install ouch binary"
  if command -v ouch >/dev/null 2>&1; then
    echo "$prefix ouch is already installed at $(command -v ouch)"
  else
    local tmp_dir
    tmp_dir="$(mktemp -d)"
    curl -fsSL -o "$tmp_dir/ouch.tar.gz" "$OUCH_URL"
    tar -xzf "$tmp_dir/ouch.tar.gz" -C "$tmp_dir"
    sudo install -m 755 "$tmp_dir"/ouch-*/ouch /usr/local/bin/ouch
    rm -rf "$tmp_dir"
  fi

  echo "$prefix Install Yazi plugins from package.toml"
  ya pkg install
}

usage() {
  cat <<EOF
Usage: $0 [-s "step1,step2" | -s "name1,name2"] [-- step-arguments...] [-l]

Options:
  -s, --steps   Comma-separated list of steps to run. Accepts either descriptive names or (deprecated) numbers.
                Steps run in the default order; duplicates are ignored.
                Examples: -s "dnf_up" or -s "2,3"
  --            Stop parsing installer options and pass the remaining arguments to each selected step.
                Arguments not matching an installer option are also forwarded, for convenience.
  -l, --list    List all available steps in order.
  -h, --help    Show this help message.

Available steps (in order):
EOF
  util_print_step_list
}

util_run_steps --forward-arguments "$@"
