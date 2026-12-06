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
APPLICATIONS_DIR="${XDG_DATA_HOME:-"$HOME/.local/share"}/applications"

# shellcheck source=../utils/packages.sh
source "$SCRIPT_DIR/../utils/packages.sh"
# shellcheck source=../utils/steps.sh
source "$SCRIPT_DIR/../utils/steps.sh"

dnf_install() {
  echo "[dnf_install] Install DNF packages"

  local pkg_file="$KDE_MINIMAL_PKGS_DIR/dnf.txt"
  local packages=($(util_read_package_list "$pkg_file"))

  echo "[dnf_install] Installing ${#packages[@]} package(s) with dnf..."
  sudo dnf in -y --setopt=install_weak_deps=False "${packages[@]}"
}

# Sets a kglobalshortcutsrc entry. Separate multiple keys with tabs; "none" means no key.
# Arguments: <component> <action> <keys> <default keys> <description>
kde_shortcut() {
  kwriteconfig6 --file kglobalshortcutsrc --group "$1" --key "$2" "$3,$4,$5"
}

# Sets a shortcut of a .desktop service (stored without default or description).
# Arguments: <desktop file name> <action> <keys>
kde_service_shortcut() {
  kwriteconfig6 --file kglobalshortcutsrc --group services --group "$1" --key "$2" "$3"
}

# Binds a command the way System Settings' "Add Command" does: a hidden desktop file plus its _launch shortcut.
# Arguments: <id> <name> <exec> <keys>
kde_command_shortcut() {
  local desktop_file="net.local.$1.desktop"

  cat >"$APPLICATIONS_DIR/$desktop_file" <<EOF
[Desktop Entry]
Type=Application
Name=$2
Exec=$3
NoDisplay=true
StartupNotify=false
X-KDE-GlobalAccel-CommandShortcut=true
EOF
  kde_service_shortcut "$desktop_file" _launch "$4"
}

shortcuts() {
  echo "[shortcuts] Mirror niri binds as KDE shortcuts"

  if [[ "${XDG_CURRENT_DESKTOP-}" == *KDE* ]]; then
    echo "[shortcuts] Warning: Plasma is running and may overwrite these changes. Run this from another session." >&2
  fi

  mkdir -p "$APPLICATIONS_DIR"

  # Workspaces map to 10 virtual desktops in a single row
  kwriteconfig6 --file kwinrc --group Desktops --key Number 10
  kwriteconfig6 --file kwinrc --group Desktops --key Rows 1

  # Free KDE defaults that clash with niri binds
  kde_shortcut plasmashell "manage activities" none "Meta+Q" "Show Activity Switcher"
  kde_shortcut plasmashell "next activity" none none "Walk through activities"
  kde_shortcut kwin "Edit Tiles" none "Meta+T" "Toggle Tiles Editor"
  kde_shortcut kwin "Window Restore" none "Meta+Backspace" "Restore Window"
  kde_shortcut kwin "view_actual_size" none "Meta+0" "Zoom to Actual Size"
  kde_shortcut ksmserver "Lock Session" "Screensaver" $'Screensaver\tMeta+L' "Lock Session"
  kde_shortcut org_kde_powerdevil "powerProfile" "Battery" $'Battery\tMeta+B' "Switch Power Profile"
  kde_service_shortcut systemsettings.desktop _launch "Tools"
  local i
  for i in {1..9}; do
    kde_shortcut plasmashell "activate task manager entry $i" none "Meta+$i" "Activate Task Manager Entry $i"
  done

  # Applications
  kde_command_shortcut kitty "Terminal (Kitty)" "kitty" "Meta+Return"
  kde_command_shortcut firefox "Browser (Firefox)" "firefox" "Meta+B"
  kde_command_shortcut firefox-private "Browser (Firefox) - Private Window" "firefox --private-window" "Meta+Shift+B"
  kde_command_shortcut yazi "File Manager (Yazi)" "kitty --class yazi -e yazi" "Meta+E"
  kde_command_shortcut dfiles "GUI File Manager (Dux Files)" "dfiles" "Meta+Shift+E"
  kde_command_shortcut nvim "Editor (Neovim)" "kitty --class nvim -e nvim" "Meta+T"
  kde_command_shortcut code "GUI Editor (VS Code)" "code --profile Default" "Meta+Shift+T"
  kde_command_shortcut code-mobinteg "GUI Editor (VS Code) - mobinteg Profile" "code --profile mobinteg" "Meta+Ctrl+T"
  kde_command_shortcut dgop "System Monitor (dgop)" "kitty --class dgop -e dgop" "Meta+M"
  kde_command_shortcut obsidian "Notes (Obsidian)" "flatpak run md.obsidian.Obsidian" "Meta+,"

  # Launcher (KRunner). Mod+V (clipboard) and Mod+P (displays) already match KDE defaults.
  kde_service_shortcut org.kde.krunner.desktop _launch $'Meta+Space\tAlt+Space\tAlt+F2'

  # Window management
  kde_shortcut kwin "Window Close" $'Meta+Q\tAlt+F4' "Alt+F4" "Close Window"
  kde_shortcut kwin "Window Maximize" "Meta+F" "Meta+PgUp" "Maximise Window"
  kde_shortcut kwin "Window Fullscreen" "Meta+Shift+F" none "Make Window Fullscreen"
  kde_shortcut kwin "Overview" "Meta+A" "Meta+W" "Toggle Overview"
  kde_shortcut kwin "Window Move Center" "Meta+C" none "Move Window to the Centre"

  # Focus navigation
  kde_shortcut kwin "Switch Window Left" "Meta+H" "Meta+Alt+Left" "Switch to Window to the Left"
  kde_shortcut kwin "Switch Window Down" "Meta+J" "Meta+Alt+Down" "Switch to Window Below"
  kde_shortcut kwin "Switch Window Up" "Meta+K" "Meta+Alt+Up" "Switch to Window Above"
  kde_shortcut kwin "Switch Window Right" "Meta+L" "Meta+Alt+Right" "Switch to Window to the Right"
  kde_shortcut kwin "Switch to Screen to the Left" "Meta+Ctrl+H" none "Switch to Screen to the Left"
  kde_shortcut kwin "Switch to Screen Below" "Meta+Ctrl+J" none "Switch to Screen Below"
  kde_shortcut kwin "Switch to Screen Above" "Meta+Ctrl+K" none "Switch to Screen Above"
  kde_shortcut kwin "Switch to Screen to the Right" "Meta+Ctrl+L" none "Switch to Screen to the Right"

  # Moving windows: columns become quick tiles
  kde_shortcut kwin "Window Quick Tile Left" "Meta+Shift+H" "Meta+Left" "Quick Tile Window to the Left"
  kde_shortcut kwin "Window Quick Tile Bottom" "Meta+Shift+J" "Meta+Down" "Quick Tile Window to the Bottom"
  kde_shortcut kwin "Window Quick Tile Top" "Meta+Shift+K" "Meta+Up" "Quick Tile Window to the Top"
  kde_shortcut kwin "Window Quick Tile Right" "Meta+Shift+L" "Meta+Right" "Quick Tile Window to the Right"
  kde_shortcut kwin "Window One Screen to the Left" "Meta+Ctrl+Shift+H" none "Move Window One Screen to the Left"
  kde_shortcut kwin "Window One Screen Down" "Meta+Ctrl+Shift+J" none "Move Window One Screen Down"
  kde_shortcut kwin "Window One Screen Up" "Meta+Ctrl+Shift+K" none "Move Window One Screen Up"
  kde_shortcut kwin "Window One Screen to the Right" "Meta+Ctrl+Shift+L" none "Move Window One Screen to the Right"

  # Workspaces. KWin consumes Shift on non-letter keys, so Mod+Shift+<digit> is stored as its US-layout symbol.
  local shifted_digits=('!' '@' '#' '$' '%' '^' '&' '*' '(' ')')
  local default_keys
  for i in {1..10}; do
    default_keys=none
    ((i <= 4)) && default_keys=$'Ctrl+F'"$i"$'\tMeta+F'"$i"
    kde_shortcut kwin "Switch to Desktop $i" "Meta+$((i % 10))" "$default_keys" "Switch to Desktop $i"
    kde_shortcut kwin "Window to Desktop $i" "Meta+${shifted_digits[i - 1]}" none "Window to Desktop $i"
  done
  kde_shortcut kwin "Switch to Previous Desktop" "Meta+U" none "Switch to Previous Desktop"
  kde_shortcut kwin "Switch to Next Desktop" "Meta+I" none "Switch to Next Desktop"
  kde_shortcut kwin "Window to Previous Desktop" "Meta+Ctrl+U" none "Window to Previous Desktop"
  kde_shortcut kwin "Window to Next Desktop" "Meta+Ctrl+I" none "Window to Next Desktop"

  # Audio: volume & microphone
  kde_shortcut kmix "increase_volume" $'Volume Up\tMeta+Up' "Volume Up" "Increase Volume"
  kde_shortcut kmix "decrease_volume" $'Volume Down\tMeta+Down' "Volume Down" "Decrease Volume"
  kde_shortcut kmix "mute" $'Volume Mute\tMeta+Ctrl+/' "Volume Mute" "Mute"
  kde_shortcut kmix "increase_microphone_volume" $'Microphone Volume Up\tMeta+Shift+Up' "Microphone Volume Up" "Increase Microphone Volume"
  kde_shortcut kmix "decrease_microphone_volume" $'Microphone Volume Down\tMeta+Shift+Down' "Microphone Volume Down" "Decrease Microphone Volume"
  kde_shortcut kmix "mic_mute" $'Microphone Mute\tMeta+Volume Mute\tMeta+?' $'Microphone Mute\tMeta+Volume Mute' "Mute Microphone"

  # Media playback
  kde_shortcut mediacontrol "playpausemedia" $'Media Play\tMeta+/' "Media Play" "Play/Pause media playback"
  kde_shortcut mediacontrol "previousmedia" $'Media Previous\tMeta+Left' "Media Previous" "Media playback previous"
  kde_shortcut mediacontrol "nextmedia" $'Media Next\tMeta+Right' "Media Next" "Media playback next"
  kde_shortcut mediacontrol "mediavolumeup" "Ctrl+Volume Up" none "Media volume up"
  kde_shortcut mediacontrol "mediavolumedown" "Ctrl+Volume Down" none "Media volume down"

  # Notifications
  kde_shortcut plasmashell "clear history" "Meta+Shift+N" none "Clear Notification History"
  kde_shortcut plasmashell "toggle do not disturb" "Meta+Ctrl+N" none "Toggle do not disturb"

  # System
  kde_shortcut ksmserver "Log Out" $'Meta+Backspace\tCtrl+Alt+Del' "Ctrl+Alt+Del" "Show Logout Screen"

  echo "[shortcuts] Done. Takes effect on the next Plasma login."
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
