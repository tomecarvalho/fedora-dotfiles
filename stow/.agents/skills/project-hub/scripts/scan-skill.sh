#!/usr/bin/env bash
# Flag secrets, credential references, env-specific values and self-located paths in skills.
set -uo pipefail

usage() {
  cat <<'EOF'
Usage: scan-skill.sh SKILL_DIR...

Read-only review aid for skills about to become shared. Findings, one per line:
  [secret-file]   files that look like keys, credentials or env files
  [secret]        likely secret values (location only, never the value)
  [credential-ref] references to credential or env files and secret stores
  [env-specific]  URLs, hosts, absolute paths, project IDs, IPs, emails
  [self-located]  code resolving paths from its own location; once the skill
                  is linked from the hub, that location is inside the hub,
                  not the repo using the skill
Long token-like strings in printed lines are redacted. Findings need review:
not all are problems.
EOF
}

(($#)) || { usage >&2; exit 64; }
case $1 in -h | --help) usage; exit 0 ;; esac

q="'"
mask() { sed -E 's/[A-Za-z0-9_+=-]{24,}/<redacted>/g' | cut -c1-200; }

scan() { # category, show (content|location), regex, [grep option]
  local cat=$1 show=$2 re=$3 opt=${4:--E} hit loc rest line text
  grep -rnIE "$opt" --exclude-dir=node_modules --exclude-dir=.git -- "$re" "$dir" 2>/dev/null |
    while IFS= read -r hit; do
      loc=${hit%%:*} rest=${hit#*:}
      line=${rest%%:*} text=${rest#*:}
      loc=${loc#"$dir"/}
      if [[ $show == content ]]; then
        printf '[%s] %s:%s: %s\n' "$cat" "$loc" "$line" "$(printf '%s' "$text" | sed 's/^[[:space:]]*//' | mask)"
      else
        printf '[%s] %s:%s\n' "$cat" "$loc" "$line"
      fi
    done
}

secret_re='-----BEGIN [A-Z ]*PRIVATE KEY-----|AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{35}|gh[pousr]_[A-Za-z0-9]{30,}|github_pat_'
secret_re+="|xox[abposr]-|sk-[A-Za-z0-9_-]{20,}|\"private_key\""
# key = "literal" or KEY=value at end of line (not key = someCall())
secret_re+="|(password|passwd|secret|token|api[_-]?key|client[_-]?secret)[\"$q]?[[:space:]]*[:=][[:space:]]*"
secret_re+="([\"$q][^\"${q}[:space:]]{8,}[\"$q]|[A-Za-z0-9_./+=-]{8,}[[:space:]]*$)"
cred_re='\.env(\.[A-Za-z]+)?\b|service[-_]?account|admin[-_]?key|credentials?\.json|\.pem\b|\.p12\b|id_rsa|keychain|secret manager|vault'
env_re="https?://[^[:space:])\"$q\`>]+|(/home/|/Users/|[A-Za-z]:\\\\|~/)[^[:space:]]*|firebaseio\.com|firebaseapp\.com|appspot\.com"
env_re+='|project[_-]?id|databaseURL|\b([0-9]{1,3}\.){3}[0-9]{1,3}\b|[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
self_re='__dirname|__filename|import\.meta\.url|BASH_SOURCE|dirname "?\$0|__file__|path\.resolve\([^)]*\.\./'

for dir in "$@"; do
  dir=${dir%/}
  echo "== $dir"
  out=$(
    find "$dir" \( -name node_modules -o -name .git \) -prune -o -type f \( -name '.env*' -o -name '*.pem' \
      -o -name '*.p12' -o -name '*.pfx' -o -name '*.key' -o -iname '*service*account*' -o -iname '*credential*' \
      -o -iname '*adminkey*' -o -name 'id_rsa*' \) -print | sed "s#^$dir/#[secret-file] #"
    scan secret location "$secret_re" -i
    scan credential-ref content "$cred_re"
    scan env-specific content "$env_re"
    scan self-located content "$self_re"
  )
  printf '%s\n\n' "${out:-(no findings)}"
done
