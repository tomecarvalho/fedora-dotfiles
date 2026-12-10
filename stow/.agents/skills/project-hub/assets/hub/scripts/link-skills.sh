#!/usr/bin/env bash
# Link this hub's shared skills into the project's repos (the hub's siblings).
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: scripts/link-skills.sh [--check] [--prune] [REPO...]

Links every skill in this hub's .agents/skills/ into <repo>/.agents/skills/ of
each cloned, non-retired repo in repos.yaml (or only the REPOs given), as
relative symlinks. Each repo's "skills" field narrows the set (all, none,
[a, b]). The links are untracked: they are listed in the repo's
.git/info/exclude, so no repo commit is needed.

  --check   Change nothing; exit 1 if anything would change.
  --prune   Remove links (or copies) of skills no longer shared with a repo.

Re-run after pulling the hub or cloning another repo. Exit 2 on problems
(e.g. a repo has its own skill with a shared skill's name).

Skills are only ever linked into the project's repos, never into user-level
directories such as ~/.agents/skills or ~/.claude/skills.

Without symlink support (Windows without Developer Mode), skills are copied
instead. This is NOT recommended: enable symlinks.
EOF
}

check=false prune=false only=" "
while (($#)); do
  case $1 in
    --check) check=true ;;
    --prune) prune=true ;;
    -h | --help) usage; exit 0 ;;
    -*) echo "unknown option: $1" >&2; usage >&2; exit 64 ;;
    *) only="$only$1 " ;;
  esac
  shift
done

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
hub_root=$(cd -- "$script_dir/.." && pwd -P)
hub=${hub_root##*/}
workspace=${hub_root%/*}
src=$hub_root/.agents/skills
marker=.hub-generated
changes=0 problems=0
shopt -s nullglob

say() { printf '%s\n' "$*"; }
problem() { printf 'PROBLEM: %s\n' "$*" >&2; problems=$((problems + 1)); }
change() { # describe a change; returns 1 (do nothing) in --check mode
  changes=$((changes + 1))
  if $check; then say "would $*"; return 1; fi
  say "$*"
}

warn_copy() {
  cat >&2 <<'EOF'

################################################################################
##                                                                            ##
##   WARNING: SYMLINKS ARE NOT AVAILABLE. SHARED SKILLS WERE COPIED.          ##
##                                                                            ##
##   COPYING IS NOT RECOMMENDED. A copy does not follow the hub: it goes      ##
##   stale as soon as the hub changes, until you re-run this script, and any  ##
##   edit made to a copy is silently overwritten. Agents in your repos may    ##
##   follow outdated instructions without anyone noticing.                    ##
##                                                                            ##
##   ENABLING SYMLINK SUPPORT IS STRONGLY PREFERRED. On Windows:              ##
##     1. Windows Settings > For developers > Developer Mode: On              ##
##     2. git config --global core.symlinks true                              ##
##     3. Re-run this script from Git Bash: it replaces the copies.           ##
##                                                                            ##
################################################################################

EOF
}

# Can this filesystem hold symlinks? (Git Bash silently copies unless told not to.)
case $(uname -s) in MINGW* | MSYS* | CYGWIN*) export MSYS=winsymlinks:nativestrict CYGWIN=winsymlinks:nativestrict ;; esac
mode="link"
if ! $check; then
  probe=$(mktemp -d "$workspace/.link-skills-probe.XXXXXX")
  mkdir "$probe/target"
  if ! ln -s target "$probe/link" 2>/dev/null || [[ ! -L $probe/link ]]; then mode=copy; fi
  rm -rf "$probe"
  if [[ $mode == copy ]]; then warn_copy; fi
fi

hub_skills=" "
for d in "$src"/*/; do
  d=${d%/}
  if [[ -f $d/SKILL.md ]]; then hub_skills="$hub_skills${d##*/} "; fi
done

managed() { # $1: an entry in a repo's .agents/skills; true if this script made it
  if [[ -L $1 ]]; then
    [[ $(readlink "$1") == *"/$hub/.agents/skills/"* ]]
  else
    [[ -d $1 && -f $1/$marker ]]
  fi
}

install() { # repo name, target (absent or managed), skill
  local name=$1 target=$2 s=$3
  if [[ $mode == link ]]; then
    change "link $name/.agents/skills/$s" || return 0
    rm -rf "$target"
    mkdir -p "${target%/*}"
    ln -s "../../../$hub/.agents/skills/$s" "$target"
  else
    change "copy $name/.agents/skills/$s (NOT RECOMMENDED, see warning)" || return 0
    rm -rf "$target"
    mkdir -p "${target%/*}"
    cp -R "$src/$s" "$target"
    printf 'Generated copy of %s/.agents/skills/%s, made by %s/scripts/link-skills.sh because\nsymlinks are unavailable. Do not edit: changes are overwritten. Edit the hub and re-run.\n' \
      "$hub" "$s" "$hub" >"$target/$marker"
    awk -v note="<!-- GENERATED COPY of $hub/.agents/skills/$s: do not edit. Edit it in the hub, then re-run ../$hub/scripts/link-skills.sh. -->" '
      NR == 1 && $0 == "---" { fm = 1; print; next }
      fm && $0 == "---" { print; print note; fm = 0; next }
      NR == 1 { print note }
      { print }' "$target/SKILL.md" >"$target/SKILL.md.tmp"
    mv "$target/SKILL.md.tmp" "$target/SKILL.md"
  fi
}

write_exclude() { # repo dir, repo name, skills to list
  local dir=$1 name=$2 entries=$3 file tmp x
  file=$(git -C "$dir" rev-parse --git-path info/exclude)
  [[ $file == /* ]] || file=$dir/$file
  tmp=$(mktemp)
  {
    if [[ -f $file ]]; then
      awk -v tag="# project-hub:$hub:" '
        index($0, tag "start") == 1 { skip = 1 }
        !skip { print }
        index($0, tag "end") == 1 { skip = 0 }' "$file"
    fi
    if [[ -n ${entries// /} ]]; then
      say "# project-hub:$hub:start (managed by ../$hub/scripts/link-skills.sh)"
      for x in $(printf '%s\n' $entries | sort -u); do say "/.agents/skills/$x"; done
      say "# project-hub:$hub:end"
    fi
  } >"$tmp"
  if [[ -f $file ]] && cmp -s "$tmp" "$file"; then :
  elif [[ ! -f $file && -z ${entries// /} ]]; then :
  elif change "update $name/.git/info/exclude"; then
    mkdir -p "${file%/*}"
    cat "$tmp" >"$file"
  fi
  rm -f "$tmp"
}

rows=$("$script_dir/manifest.sh")
seen=" "
while IFS=$'\t' read -r name status path _remote _web _base _owner skills _purpose _uses; do
  [[ $name == "$hub" ]] && continue
  [[ $only == " " || $only == *" $name "* ]] || continue
  seen="$seen$name "
  if [[ $status == retired ]]; then say "skip $name: retired"; continue; fi
  case $name in .* | */*) problem "$name: invalid repo name"; continue ;; esac
  if [[ ! -d $hub_root/$path ]]; then say "skip $name: not cloned at $path"; continue; fi

  # Only ever write into a sibling repo of the hub, never through a symlink.
  dir=$(cd -- "$hub_root/$path" && pwd -P)
  if [[ ${dir%/*} != "$workspace" || ${dir##*/} == .* ]]; then
    problem "$name: $path is not a sibling of the hub; refusing"
    continue
  fi
  if ! git -C "$dir" rev-parse --git-dir >/dev/null 2>&1; then problem "$name: $dir is not a git repo"; continue; fi
  dest=$dir/.agents/skills
  if [[ -L $dir/.agents || -L $dest ]]; then
    problem "$name: .agents or .agents/skills is a symlink; refusing to write through it"
    continue
  fi
  case "$dest/" in
    "$HOME/.agents/"* | "$HOME/.claude/"*) problem "$name: $dest is a user-level directory; refusing"; continue ;;
  esac

  case $skills in
    all) want=$hub_skills ;;
    none) want=" " ;;
    *) want=" $(printf '%s' "$skills" | tr -d '[]' | tr ',' ' ') " ;;
  esac

  keep=""
  for s in $want; do
    if [[ $hub_skills != *" $s "* ]]; then problem "$name: skill $s is not in the hub"; continue; fi
    t=$dest/$s
    if [[ -L $t ]]; then
      if [[ $(readlink "$t") != "../../../$hub/.agents/skills/$s" ]]; then
        if managed "$t"; then
          install "$name" "$t" "$s"
        else
          problem "$name: .agents/skills/$s is a symlink this script didn't make; left alone"
          continue
        fi
      fi
    elif managed "$t"; then
      if $check; then say "copy $name/.agents/skills/$s: freshness not verified (re-run without --check)"; else install "$name" "$t" "$s"; fi
    elif [[ -e $t ]]; then
      problem "$name: has its own .agents/skills/$s; not replaced (rename one of them)"
      continue
    else
      install "$name" "$t" "$s"
    fi
    keep="$keep $s"
  done

  for t in "$dest"/* "$dest"/.[!.]*; do
    s=${t##*/}
    [[ " $keep " == *" $s "* ]] && continue
    managed "$t" || continue
    if $prune; then
      change "remove $name/.agents/skills/$s (no longer shared)" && rm -rf "$t"
    else
      say "stale $name/.agents/skills/$s: no longer shared; re-run with --prune"
      keep="$keep $s"
    fi
  done

  if [[ -n ${keep// /} ]] && { [[ ! -L $dir/.claude/skills ]] || [[ $(readlink "$dir/.claude/skills") != ../.agents/skills ]]; }; then
    say "note $name: .claude/skills is not a link to ../.agents/skills, so Claude Code won't see shared skills there"
  fi
  write_exclude "$dir" "$name" "$keep"
done <<<"$rows"

for r in $only; do
  [[ $seen == *" $r "* ]] || problem "$r: not in repos.yaml"
done

if [[ $mode == copy ]]; then warn_copy; fi
if $check; then say "$changes change(s) needed, $problems problem(s)"; else say "$changes change(s), $problems problem(s)"; fi
if ((problems)); then exit 2; fi
if $check && ((changes)); then exit 1; fi
exit 0
