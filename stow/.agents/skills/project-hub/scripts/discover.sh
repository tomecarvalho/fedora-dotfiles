#!/usr/bin/env bash
# List the git repos around a path, with remotes, hosts, branch, agent config and hub hints.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: discover.sh [PATH]

PATH inside a repo (or one of its worktrees): lists the repo and its siblings.
PATH not inside a repo: lists PATH's immediate subdirectories.
Default PATH: the current directory. Read-only.

Output: a "# root=... mode=... current=..." line, then TSV with the header
  name  kind  branch  hosts  remotes  agent_config  hub_hint
kind: repo | repo,current | worktree-or-submodule | not-git
hub_hint: name (ends in -hub), repos.yaml, map:<file> (a repo map or list)
EOF
}

case "${1:-}" in -h | --help) usage; exit 0 ;; esac

target=$(cd -- "${1:-.}" && pwd -P)

host_of() {
  case "$1" in
    *github.com*) echo github ;;
    *bitbucket.org*) echo bitbucket ;;
    *dev.azure.com* | *visualstudio.com*) echo azure-devops ;;
    *gitlab*) echo gitlab ;;
    */scm/* | */projects/*) echo bitbucket-server ;;
    *) echo other ;;
  esac
}

mode=parent current="" root=$target
if common=$(git -C "$target" rev-parse --path-format=absolute --git-common-dir 2>/dev/null); then
  if [[ ${common##*/} == .git ]]; then
    top=${common%/.git} # main worktree, also when PATH is inside a linked worktree
  else
    top=$(git -C "$target" rev-parse --show-toplevel)
  fi
  mode=inside-repo current=${top##*/} root=${top%/*}
fi

agent_paths=(AGENTS.md CLAUDE.md .agents/rules .agents/skills .claude .cursor .cursorrules
  .github/copilot-instructions.md .github/instructions .windsurfrules .windsurf GEMINI.md .gemini
  .clinerules .codex docs)

hub_hint() {
  local dir=$1 name=$2 hints="" f
  [[ $name == *-hub ]] && hints="name"
  [[ -f $dir/repos.yaml ]] && hints="${hints:+$hints,}repos.yaml"
  while IFS= read -r f; do
    [[ -n $f ]] && hints="${hints:+$hints,}map:${f#"$dir"/}"
  done < <(find "$dir" -maxdepth 4 \( -name .git -o -name node_modules -o -name vendor \) -prune -o \
    -type f \( -iname '*repo*map*.md' -o -iname 'repositories.md' -o -iname 'repos.md' \) -print 2>/dev/null)
  printf '%s' "${hints:--}"
}

shopt -s nullglob dotglob
printf '# root=%s mode=%s current=%s\n' "$root" "$mode" "${current:--}"
printf 'name\tkind\tbranch\thosts\tremotes\tagent_config\thub_hint\n'
for dir in "$root"/*/; do
  dir=${dir%/} name=${dir##*/}
  [[ $name == .git ]] && continue
  if [[ -d $dir/.git ]]; then
    kind=repo
    [[ $name == "$current" ]] && kind=repo,current
  elif [[ -f $dir/.git ]]; then
    kind=worktree-or-submodule
  else
    printf '%s\tnot-git\t-\t-\t-\t-\t-\n' "$name"
    continue
  fi

  branch=$(git -C "$dir" branch --show-current 2>/dev/null || true)
  remotes="" hosts=""
  while read -r rname url _; do
    remotes="${remotes:+$remotes }$rname=$url"
    h=$(host_of "$url")
    [[ " $hosts " == *" $h "* ]] || hosts="${hosts:+$hosts }$h"
  done < <(git -C "$dir" remote -v | awk '$3 == "(fetch)"')

  config=""
  for p in "${agent_paths[@]}"; do
    [[ -e $dir/$p || -L $dir/$p ]] && config="${config:+$config,}$p"
  done

  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$kind" "${branch:-(detached)}" "${hosts:--}" \
    "${remotes:--}" "${config:--}" "$(hub_hint "$dir" "$name")"
done
