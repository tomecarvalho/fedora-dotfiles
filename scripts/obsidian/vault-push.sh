#!/usr/bin/env bash
# Commits and pushes vaults. Usage: vault-push [vault-name ...]  (default: all)

# Find vaults.yaml next to the real script (resolves the ~/.local/bin symlink)
# vaults.yaml plus drop-ins (see lib.sh)
dir="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
cfg="$dir/vaults.yaml"
# shellcheck source=lib.sh
source "$dir/lib.sh"
config=$(vaults_merged_config "$cfg") || {
  echo "could not read $cfg" >&2
  exit 1
}
root=$(yq '.root' <<<"$config")
root="${root/#\~/$HOME}"
root="${root/#\~/$HOME}"

# Use the names given as arguments, otherwise every vault in the YAML
names=("$@")
[ ${#names[@]} -eq 0 ] && mapfile -t names < <(yq '.vaults[].name' <<<"$config")

for n in "${names[@]}"; do
  vault="$root/$n"
  branch=$(git -C "$vault" rev-parse --abbrev-ref HEAD)

  echo "Pushing vault: $n (branch: $branch)"

  # Stage everything; commit only if something changed
  git -C "$vault" add -A
  git -C "$vault" diff --cached --quiet || git -C "$vault" commit -qm "Manual $(date -Is)"

  # Skip vaults with no commits yet (e.g. still empty)
  git -C "$vault" rev-parse HEAD &>/dev/null || {
    echo "No changes to push"
    continue
  }

  # Remote state before pushing (empty if the branch isn't on the remote yet)
  before=$(git -C "$vault" rev-parse -q --verify "refs/remotes/origin/$branch")

  # Push the current branch and set upstream
  git -C "$vault" push -q -u origin HEAD || {
    echo "Push failed: $n" >&2
    continue
  }

  # The push updates origin/<branch>, so compare against its previous state
  if [ "$before" != "$(git -C "$vault" rev-parse HEAD)" ]; then
    echo "Pushed"
  else
    echo "No changes to push"
  fi
done
