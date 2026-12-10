#!/usr/bin/env bash
# Render README.md's repo registry and docs/architecture.md's repo map from repos.yaml.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: scripts/render-registry.sh [--check]

Rewrites the generated blocks between the project-hub markers:
  README.md             <!-- project-hub:registry:start/end -->  repo table
  docs/architecture.md  <!-- project-hub:map:start/end -->       relations table + mermaid diagram

  --check   Change nothing; exit 1 if a block is out of date.

Run after every edit to repos.yaml. Never edit the generated blocks by hand.
EOF
}

check=false
case ${1:-} in
  --check) check=true ;;
  -h | --help) usage; exit 0 ;;
  '') ;;
  *) usage >&2; exit 64 ;;
esac

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
hub_root=$(cd -- "$script_dir/.." && pwd -P)
rows=$("$script_dir/manifest.sh")
stale=0

registry=$(printf '%s\n' "$rows" | awk -F'\t' '
  function cell(s) { gsub(/\|/, "/", s); return s }
  function code(s) { return s == "-" ? "-" : "`" s "`" }
  BEGIN {
    r["active"] = 1; r["deprecated"] = 2; r["retired"] = 3
    print "| Repo | Status | Purpose | Owner | Clone to | Base branch | Remote |"
    print "| --- | --- | --- | --- | --- | --- | --- |"
  }
  {
    k = r[$2]
    line[k, ++n[k]] = sprintf("| %s | %s | %s | %s | %s | %s | %s |", ($5 == "-" ? $1 : "[" $1 "](" $5 ")"), $2,
      cell($9), cell($7), code($3), code($6), code($4))
  }
  END { for (k = 1; k <= 3; k++) for (i = 1; i <= n[k]; i++) print line[k, i] }')

relations=$(printf '%s\n' "$rows" | awk -F'\t' '$2 != "retired" && $10 != "-" {
  n = split($10, u, ";")
  for (i = 1; i <= n; i++) { split(u[i], p, "|"); print $1 "\t" p[1] "\t" ((2 in p) && p[2] != "" ? p[2] : "-") }
}')

if [[ -z $relations ]]; then
  map='No relations recorded yet: add `uses` entries to `repos.yaml`.'
else
  map=$(printf '%s\n' "$relations" | awk -F'\t' '
    function id(s) { gsub(/[^A-Za-z0-9]/, "_", s); return s }
    function lbl(s) { gsub(/"/, "#quot;", s); return s }
    BEGIN { print "| From | To | Via |"; print "| --- | --- | --- |" }
    { e[++n] = $0; gsub(/\|/, "/"); printf "| %s | %s | %s |\n", $1, $2, $3 }
    END {
      print ""; print "```mermaid"; print "flowchart LR"
      for (i = 1; i <= n; i++) {
        split(e[i], f, "\t")
        arrow = (f[3] == "-") ? " --> " : " -->|\"" lbl(f[3]) "\"| "
        printf "  %s[\"%s\"]%s%s[\"%s\"]\n", id(f[1]), f[1], arrow, id(f[2]), f[2]
      }
      print "```"
    }')
fi

replace_block() { # file, tag, content
  local file=$1 start="<!-- project-hub:$2:start -->" end="<!-- project-hub:$2:end -->" tmp
  if ! grep -qxF "$start" "$file" 2>/dev/null || ! grep -qxF "$end" "$file"; then
    echo "${file#"$hub_root"/}: add the lines $start and $end where the generated block belongs" >&2
    return 1
  fi
  tmp=$(mktemp)
  printf '\n%s\n\n' "$3" >"$tmp.block"
  awk -v start="$start" -v end="$end" -v block="$tmp.block" '
    $0 == start { print; while ((getline line < block) > 0) print line; skip = 1; next }
    $0 == end { skip = 0 }
    !skip { print }' "$file" >"$tmp"
  if ! cmp -s "$tmp" "$file"; then
    if $check; then
      echo "out of date: ${file#"$hub_root"/}"
      stale=1
    else
      cat "$tmp" >"$file"
      echo "updated: ${file#"$hub_root"/}"
    fi
  fi
  rm -f "$tmp" "$tmp.block"
}

replace_block "$hub_root/README.md" registry "$registry"
replace_block "$hub_root/docs/architecture.md" map "$map"

if $check && ((stale)); then
  echo "run scripts/render-registry.sh" >&2
  exit 1
fi
exit 0
