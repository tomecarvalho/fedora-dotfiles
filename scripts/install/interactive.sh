#!/usr/bin/env bash
# Runs general installation, and asks about optional installation groups.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Running the general installation..."
"$SCRIPT_DIR/general.sh"

skipped=()

read -r -p "Install optional software and services? [y/N] " install_optional
if [[ "$install_optional" =~ ^[Yy]$ ]]; then
  "$SCRIPT_DIR/optional.sh"
else
  skipped+=("$SCRIPT_DIR/optional.sh")
fi

echo
echo "Installation complete."

if (( ${#skipped[@]} > 0 )); then
  echo "To run these groups later:"
  printf '%s\n' "${skipped[@]}"
fi
