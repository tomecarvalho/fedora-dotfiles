#!/usr/bin/env bash
# Print repos.yaml as TSV, one repo per line, or "project<TAB>hub" with --meta.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: scripts/manifest.sh [--meta]

Validates repos.yaml and prints one repo per line, tab-separated:
  name status path remote web base_branch owner skills purpose uses
Empty values print as "-". uses: "repo|via" pairs joined by ";".
Defaults: status active, path ../<name>, skills all.
With --meta, prints "project<TAB>hub" instead.

Parses the fixed layout described at the top of repos.yaml (no YAML library
needed). Set MANIFEST to read another file.
EOF
}

meta=false
case ${1:-} in
  --meta) meta=true ;;
  -h | --help) usage; exit 0 ;;
  '') ;;
  *) usage >&2; exit 64 ;;
esac

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
file=${MANIFEST:-$script_dir/../repos.yaml}
[[ -f $file ]] || { echo "manifest.sh: $file not found" >&2; exit 66; }

awk -v meta="$meta" -v q="'" '
  function unq(s, c) {
    c = substr(s, 1, 1)
    if (length(s) >= 2 && (c == "\"" || c == q) && substr(s, length(s), 1) == c) s = substr(s, 2, length(s) - 2)
    return s
  }
  function val(s) { sub(/^[^:]*:[ \t]*/, "", s); sub(/[ \t]+$/, "", s); gsub(/\t/, " ", s); return unq(s) }
  function d(k) { return (k in f && f[k] != "") ? f[k] : "-" }
  function err(m) { printf "repos.yaml: %s\n", m > "/dev/stderr"; bad = 1 }
  function flush(st) {
    if (!n) return
    if (u != "") uses = uses (uses == "" ? "" : ";") u
    if (f["name"] == "") err("a repo has no name")
    else if (seen[f["name"]]++) err("duplicate repo " f["name"])
    st = ("status" in f) ? f["status"] : "active"
    if (st !~ /^(active|deprecated|retired)$/) err(f["name"] ": status must be active, deprecated or retired")
    lines[++count] = f["name"] "\t" st "\t" (("path" in f) ? f["path"] : "../" f["name"]) "\t" d("remote") "\t" d("web") \
      "\t" d("base_branch") "\t" d("owner") "\t" (("skills" in f) ? f["skills"] : "all") "\t" d("purpose") \
      "\t" (uses == "" ? "-" : uses)
    split("", f); n = 0; u = ""; uses = ""; inuses = 0
  }
  /^[ \t]*#/ || /^[ \t]*$/ { next }
  /^project:/ { project = val($0); next }
  /^hub:/ { hub = val($0); next }
  /^repos:[ \t]*$/ { inrepos = 1; next }
  /^[^ ]/ { err("line " NR ": unknown top-level key"); next }
  !inrepos { err("line " NR ": unexpected line before repos:"); next }
  /^  - name:/ { flush(); n = 1; f["name"] = val($0); next }
  n && /^    uses:[ \t]*$/ { inuses = 1; next }
  n && /^    [a-z_]+:/ { inuses = 0; k = $1; sub(/:$/, "", k); f[k] = val($0); next }
  n && inuses && /^      - repo:/ { if (u != "") uses = uses (uses == "" ? "" : ";") u; u = val($0); next }
  n && inuses && u != "" && /^        via:/ { u = u "|" val($0); next }
  { err("line " NR ": unrecognised (check indentation): " $0) }
  END {
    flush()
    if (project == "" || hub == "") err("project and hub are required")
    if (bad) exit 1
    if (meta == "true") { print project "\t" hub; exit }
    for (i = 1; i <= count; i++) print lines[i]
  }
' "$file"
