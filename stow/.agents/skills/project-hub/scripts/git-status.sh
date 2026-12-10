#!/usr/bin/env bash
# Fetch each repo, then report what matters for picking a base and a chore branch.
set -uo pipefail

usage() {
  cat <<'EOF'
Usage: git-status.sh [--no-fetch] [--branch NAME] REPO_DIR...

Fetches all remotes of every repo in parallel (the working tree is not
touched), then prints one block per repo: current branch and upstream,
ahead/behind, local changes, remote default branch, candidate base branches
(last commit date, local copy behind), branch prefixes in use, docs that
mention a branching model, whether NAME exists, and flags.

  --no-fetch     Use the refs already present.
  --branch NAME  Chore branch to look for (default: chore/project-hub).

Flags: behind ahead no-upstream detached dirty untracked stash not-on-base
       fetch-failed chore-branch-exists
EOF
}

fetch=true chore=chore/project-hub repos=()
while (($#)); do
  case $1 in
    --no-fetch) fetch=false ;;
    --branch) chore=${2:?--branch needs a name}; shift ;;
    -h | --help) usage; exit 0 ;;
    -*) echo "unknown option: $1" >&2; usage >&2; exit 64 ;;
    *) repos+=("$1") ;;
  esac
  shift
done
((${#repos[@]})) || { usage >&2; exit 64; }

bases='main master trunk develop development dev legacy-master legacy-dev release released staging'
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh} -o BatchMode=yes"

if $fetch; then
  for i in "${!repos[@]}"; do
    git -C "${repos[$i]}" fetch --all --prune --quiet >"$tmp/$i" 2>&1 || touch "$tmp/$i.failed" &
  done
  wait
fi

for i in "${!repos[@]}"; do
  d=${repos[$i]}
  if ! git -C "$d" rev-parse --git-dir >/dev/null 2>&1; then
    printf '== %s\nerror: not a git repo\n\n' "$d"
    continue
  fi
  g() { git -C "$d" "$@"; }
  flags=""

  branch=$(g branch --show-current)
  [[ -n $branch ]] || { branch="(detached)"; flags+=" detached"; }
  if g remote | grep -qx origin; then remote=origin; else remote=$(g remote | head -n1); fi

  track="no upstream"
  if upstream=$(g rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null); then
    read -r behind ahead < <(g rev-list --left-right --count '@{u}...HEAD')
    track="$upstream (ahead $ahead, behind $behind)"
    ((behind)) && flags+=" behind"
    ((ahead)) && flags+=" ahead"
  elif [[ $branch != "(detached)" ]]; then
    flags+=" no-upstream"
  fi

  status=$(g status --porcelain)
  modified=$(printf '%s\n' "$status" | grep -c '^[^?]')
  untracked=$(printf '%s\n' "$status" | grep -c '^??')
  stashes=$(g stash list | wc -l | tr -d ' ')
  ((modified)) && flags+=" dirty"
  ((untracked)) && flags+=" untracked"
  ((stashes)) && flags+=" stash"

  fetch_note=""
  if [[ -f $tmp/$i.failed ]]; then
    flags+=" fetch-failed"
    fetch_note=", FETCH FAILED: $(head -n1 "$tmp/$i")"
  fi

  default="" cands="" naming="-"
  if [[ -n $remote ]]; then
    default=$(g symbolic-ref --quiet --short "refs/remotes/$remote/HEAD" 2>/dev/null) && default=${default#"$remote"/}
    if [[ -z $default ]] && $fetch; then
      default=$(g ls-remote --symref "$remote" HEAD 2>/dev/null | awk '$1 == "ref:" { sub("refs/heads/", "", $2); print $2; exit }')
    fi
    for b in $bases; do
      g show-ref --verify --quiet "refs/remotes/$remote/$b" || continue
      note=$(g log -1 --format=%cs "refs/remotes/$remote/$b")
      if g show-ref --verify --quiet "refs/heads/$b"; then
        n=$(g rev-list --count "refs/heads/$b..refs/remotes/$remote/$b")
        ((n)) && note+=", local behind $n"
      fi
      cands+=" $b ($note)"
    done
    naming=$(g for-each-ref --format='%(refname)' "refs/remotes/$remote" | sed "s#^refs/remotes/$remote/##" |
      awk -F/ 'NF > 1 { c[$1]++ } /[A-Z][A-Z0-9]+-[0-9]+/ { k++ }
        END { for (p in c) printf "%s(%d) ", p, c[p]; printf "; %d with issue keys", k + 0 }')
  fi
  [[ $branch == "$default" || " $bases " == *" $branch "* ]] || flags+=" not-on-base"

  docs=$(cd "$d" && grep -l -i -E 'branch(ing)? (model|strategy|naming|convention|policy)|git ?flow|trunk[- ]based|naming convention' \
    -- README* readme* Readme* CONTRIBUTING* AGENTS.md docs/*.md .agents/rules/*.md .github/*.md 2>/dev/null | sort -u | tr '\n' ' ')

  exists=""
  g show-ref --verify --quiet "refs/heads/$chore" && exists+=" local"
  for r in $(g remote); do
    g show-ref --verify --quiet "refs/remotes/$r/$chore" && exists+=" $r"
  done
  [[ -n $exists ]] && flags+=" chore-branch-exists"

  printf '== %s (%s)\n' "$(cd "$d" && basename "$(pwd -P)")" "$d"
  printf 'branch:       %s -> %s\n' "$branch" "$track"
  printf 'changes:      %s modified, %s untracked, %s stashes\n' "$modified" "$untracked" "$stashes"
  printf 'remote:       %s, default branch: %s%s\n' "${remote:-none}" "${default:-unknown}" "$fetch_note"
  printf 'bases:       %s\n' "${cands:- none found}"
  printf 'naming:       %s\n' "$naming"
  printf 'branch docs:  %s\n' "${docs:-none}"
  printf 'chore branch: %s:%s\n' "$chore" "${exists:- absent}"
  printf 'flags:       %s\n\n' "${flags:- none}"
done
