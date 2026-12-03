#!/usr/bin/env bash
# Commits and pushes vaults. Usage: vault-push [vault-name ...]  (default: all)

# Find vaults.yaml next to the real script (resolves the ~/.local/bin symlink)
cfg="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/vaults.yaml"
root=$(yq '.root' "$cfg")
root="${root/#\~/$HOME}"
root="${root/#\~/$HOME}"

# Use the names given as arguments, otherwise every vault in the YAML
names=("$@")
[ ${#names[@]} -eq 0 ] && mapfile -t names < <(yq '.vaults[].name' "$cfg")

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

  # Push the current branch and set upstream
  git -C "$vault" push -q -u origin HEAD || echo "Push failed: $n" >&2

  # Print success message with the current branch and say whether anything was pushed
  
  if git -C "$vault" log origin/"$branch"..HEAD --oneline | grep -q .; then
    echo "Pushed"
  else
    echo "No changes to push"
  fi
done
