#!/usr/bin/env bash
# Commits and pushes vaults. Usage: vault-push [-m message ...] [vault-name ...]
#   -m, --message  Commit message (default: "Manual <date>"). Can be repeated;
#                  each one becomes a paragraph, like `git commit -m`.
#   vault-name     Vaults to push (default: all)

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

message=()
names=()
while [ $# -gt 0 ]; do
  case "$1" in
  -m | --message)
    [ -n "${2:-}" ] || {
      echo "$1 needs a message" >&2
      exit 1
    }
    message+=(-m "$2")
    shift 2
    ;;
  -*)
    echo "unknown option: $1" >&2
    exit 1
    ;;
  *)
    names+=("$1")
    shift
    ;;
  esac
done
[ ${#message[@]} -eq 0 ] && message=(-m "Manual $(date -Is)")

# Use the names given as arguments, otherwise every vault in the YAML
[ ${#names[@]} -eq 0 ] && mapfile -t names < <(yq '.vaults[].name' <<<"$config")

for n in "${names[@]}"; do
  vault="$root/$n"
  branch=$(git -C "$vault" rev-parse --abbrev-ref HEAD)

  echo "Pushing vault: $n (branch: $branch)"

  # Stage everything; commit only if something changed
  git -C "$vault" add -A
  git -C "$vault" diff --cached --quiet || git -C "$vault" commit -q "${message[@]}"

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
