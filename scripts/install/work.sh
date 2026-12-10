#!/usr/bin/env bash
# Installs work-related software

set -euo pipefail

# Default, ordered list of descriptive step names
ALL_STEPS=(
  copr
  dnf_install
  snap_install
  docker_install
  claude_install
  claude_plugins
  chrome_install
  google_cloud_install
  azure_cli_setup
)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKGS_DIR="$SCRIPT_DIR/../../packages/work"

# shellcheck source=../utils/packages.sh
source "$SCRIPT_DIR/../utils/packages.sh"
# shellcheck source=../utils/steps.sh
source "$SCRIPT_DIR/../utils/steps.sh"

copr() {
  echo "[copr] Enable COPR repositories"

  local copr_file="$PKGS_DIR/copr.txt"
  local repos=($(util_read_package_list "$copr_file"))

  echo "[copr] Enabling ${#repos[@]} COPR repositories..."

  for repo in "${repos[@]}"; do
    sudo dnf copr enable -y "$repo"
  done
}

dnf_install() {
  echo "[dnf_install] Install DNF packages"
  PKG_FILE="$PKGS_DIR/dnf.txt"

  local packages=($(util_read_package_list "$PKG_FILE"))

  echo "[dnf_install] Installing ${#packages[@]} packages with dnf..."
  sudo dnf in -y "${packages[@]}"
}

snap_install() {
  local prefix="[snap_install]"

  echo "$prefix Install Snap packages"
  PKG_FILE="$PKGS_DIR/snap.txt"

  local packages=($(util_read_package_list "$PKG_FILE"))

  if [[ ${#packages[@]} -eq 0 ]]; then
    echo "$prefix No packages to install"
    return
  fi

  echo "$prefix Installing ${#packages[@]} packages with snap..."
  for package in "${packages[@]}"; do
    sudo snap install "$package"
  done
}

docker_install() {
  local prefix="[docker_install]"

  echo "$prefix Install Docker Engine, configure user permissions and set up socket"

  # Install Docker engine
  sudo dnf config-manager addrepo --overwrite --from-repofile=https://download.docker.com/linux/fedora/docker-ce.repo
  sudo dnf in -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

  # Start Docker service
  sudo systemctl start docker

  # Allow user to run Docker without sudo
  if ! getent group docker >/dev/null; then
    sudo groupadd docker
  fi
  sudo usermod -aG docker "$USER"

  # Set up socket
  sudo systemctl enable --now docker.socket
}

claude_install() {
  local prefix="[claude_install]"

  echo "$prefix Add Claude Code repository"
  sudo tee /etc/yum.repos.d/claude-code.repo <<'EOF'
[claude-code]
name=Claude Code
baseurl=https://downloads.claude.ai/claude-code/rpm/stable
enabled=1
gpgcheck=1
gpgkey=https://downloads.claude.ai/keys/claude-code.asc
EOF

  echo "$prefix Install Claude Code CLI"
  sudo dnf in -y claude-code  
}

claude_plugins() {
  local prefix="[claude_plugins]"

  echo "$prefix Install Claude Code plugins"

  # 1. Firebase (https://firebase.google.com/docs/ai-assistance/mcp-server#claude)
  claude plugin marketplace add firebase/firebase-tools
  claude plugin install firebase@firebase
}

chrome_install() {
  local prefix="[chrome_install]"

  echo "$prefix Enable Chrome repository and install it"
  sudo tee /etc/yum.repos.d/google-chrome.repo >/dev/null <<'EOF'
[google-chrome]
name=google-chrome
baseurl=https://dl.google.com/linux/chrome/rpm/stable/$basearch
enabled=1
gpgcheck=1
gpgkey=https://dl.google.com/linux/linux_signing_key.pub
EOF
  sudo dnf in -y google-chrome-stable
}

google_cloud_install() {
  local prefix="[google_cloud_install]"

  echo "$prefix Enable Google Cloud CLI repository and install it"

  # https://docs.cloud.google.com/sdk/docs/install-sdk#linux
  sudo tee -a /etc/yum.repos.d/google-cloud-sdk.repo << EOM
[google-cloud-cli]
name=Google Cloud CLI
baseurl=https://packages.cloud.google.com/yum/repos/cloud-sdk-el9-x86_64
enabled=1
gpgcheck=1
repo_gpgcheck=0
gpgkey=https://packages.cloud.google.com/yum/doc/rpm-package-key.gpg
EOM

  sudo dnf in -y google-cloud-cli
}

azure_cli_setup() {
  local prefix="[azure_cli_setup]"

  echo "$prefix Install Azure DevOps extension and disable telemetry"
  az extension add --upgrade --name azure-devops
  az config set core.collect_telemetry=false

  cat <<'EOF'

[azure_cli_setup] To authenticate, use one of:

  1. Microsoft Entra ID (interactive, browser):
       az login --allow-no-subscriptions

  2. Personal Access Token (Azure DevOps only):
       Create a PAT at https://dev.azure.com/<ORGANIZATION>/_usersSettings/tokens
       az devops login --organization https://dev.azure.com/<ORGANIZATION>
       (paste the PAT when prompted, or pipe it via AZURE_DEVOPS_EXT_PAT)

EOF
}

usage() {
  cat <<EOF
Usage: $0 [-s "step1,step2" | -s "name1,name2"] [-l]

Options:
  -s, --steps   Comma-separated list of steps to run. Accepts either descriptive names or (deprecated) numbers.
                Steps run in the default order; duplicates are ignored.
                Examples: -s "copr,dnf_install" or -s "1,2"
  -l, --list    List all available steps in order.
  -h, --help    Show this help message.

Available steps (in order):
EOF
  util_print_step_list
}

util_run_steps "$@"
