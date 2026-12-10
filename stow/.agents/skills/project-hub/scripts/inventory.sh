#!/usr/bin/env bash
# List a repo's agent config and docs, its skills, and lines that mention other repos.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: inventory.sh REPO_DIR [OTHER_REPO_NAME...]

Read-only. Prints three sections:
  files     agent config, READMEs, docs and other top-level Markdown, with line
            count and a hash of the body without frontmatter (equal hashes in
            different repos = same content, e.g. a .mdc rule and its .md copy).
            Symlinks show their target. Env files are never listed.
  skills    each SKILL.md with its frontmatter.
  mentions  lines in those files naming OTHER_REPO_NAMEs or describing clone
            locations ("expected at", "cloned next to", ...).
EOF
}

(($#)) || { usage >&2; exit 64; }
case $1 in -h | --help) usage; exit 0 ;; esac
repo=$(cd -- "$1" && pwd -P)
shift

pattern='^(AGENTS|CLAUDE|CLAUDE\.local|GEMINI|CONTRIBUTING|README|Readme|readme)(\.[A-Za-z]+)?$'
pattern+='|^\.(cursorrules|windsurfrules|clinerules)$|^\.(agents|claude|cursor|codex|gemini|windsurf|clinerules)/'
pattern+='|^\.github/(copilot-instructions\.md|instructions/)|^docs?/.*\.(md|mdx|mdc|txt)$|/(AGENTS|CLAUDE)\.md$|^[^/]+\.(md|mdc)$'

files=$(cd "$repo" && find . \( -name .git -o -name node_modules -o -name vendor -o -name Pods -o -name dist \
  -o -name build -o -name tmp -o -name .worktrees -o -name .venv \) -prune -o \( -type f -o -type l \) -print |
  sed 's#^\./##' | grep -E "$pattern" | grep -vE '(^|/)\.env' | sort || true)

echo "== files (path, lines, body hash)"
while IFS= read -r f; do
  [[ -n $f ]] || continue
  p=$repo/$f
  if [[ -L $p ]]; then
    printf '%s -> %s\n' "$f" "$(readlink "$p")"
  else
    hash=$(awk 'NR == 1 && $0 == "---" { fm = 1; next } fm && $0 == "---" { fm = 0; next } !fm' "$p" |
      git hash-object --stdin | cut -c1-10)
    printf '%s\t%s\t%s\n' "$f" "$(wc -l <"$p" | tr -d ' ')" "$hash"
  fi
done <<<"$files"

echo
echo "== skills"
for root in .agents/skills .claude/skills .cursor/skills; do
  [[ -d $repo/$root && ! -L $repo/$root ]] || continue
  while IFS= read -r s; do
    [[ -n $s ]] || continue
    printf '%s\n' "${s#"$repo"/}"
    awk 'NR == 1 { next } /^---/ { exit } { print "  " $0 }' "$s" | head -n 6
  done < <(find "$repo/$root" -name SKILL.md | sort)
done

echo
echo "== mentions of other repos or clone locations"
regex='expected (to (be|reside)|at|in)|cloned (at|next to|alongside|in)|sibling (repo|dir|folder)|next to (this|the) (repo|root)'
for o in "$@"; do
  esc=$(printf '%s' "$o" | sed 's/[]\\[*^$()+?{}|.]/\\&/g')
  regex+="|(^|[^A-Za-z0-9_-])$esc([^A-Za-z0-9_-]|$)"
done
(cd "$repo" && while IFS= read -r f; do
  [[ -n $f && -f $f ]] && printf '%s\0' "$f"
done <<<"$files" | xargs -0 -r grep -nIiE -- "$regex" 2>/dev/null | cut -c1-220) || true
