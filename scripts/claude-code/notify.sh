#!/usr/bin/env bash
# Claude Code hook: desktop notification and sound, unless focused.
# Usage: notify.sh notification|stop (hook input JSON on stdin)

set -uo pipefail

MAX_BODY_LENGTH=300

event="${1:?Usage: $0 notification|stop}"
input="$(cat)"

# True if the focused niri window belongs to a process that this hook descends from
# (the terminal or VS Code instance running Claude Code).
is_session_focused() {
  local focused focused_pid app_id title project p

  focused="$(niri msg -j focused-window 2>/dev/null)" || return 1
  focused_pid="$(jq -r '.pid // empty' <<<"$focused")"
  app_id="$(jq -r '.app_id // empty' <<<"$focused")"
  title="$(jq -r '.title // empty' <<<"$focused")"
  [[ -n "$focused_pid" ]] || return 1

  # All VS Code windows share one main process: also require the window to show this project
  if [[ "$app_id" == *VSCode* ]]; then
    project="$(basename "$(jq -r '.cwd // empty' <<<"$input")")"
    [[ -n "$project" && "$title" == *"$project"* ]] || return 1
  fi

  p=$$
  while [[ -n "$p" && "$p" -gt 1 ]]; do
    [[ "$p" == "$focused_pid" ]] && return 0
    p="$(ps -o ppid= -p "$p" | tr -d ' ')"
  done

  return 1
}

last_assistant_text() {
  local message transcript

  message="$(jq -r '.last_assistant_message // empty' <<<"$input")"
  if [[ -z "$message" ]]; then
    transcript="$(jq -r '.transcript_path // empty' <<<"$input")"
    [[ -f "$transcript" ]] && message="$(tac "$transcript" | jq -rn 'first(inputs
      | select(.type == "assistant") | .message.content[]? | select(.type == "text") | .text) // empty')"
  fi

  printf '%s' "$message"
}

# Single line, truncated, with notification markup characters escaped
format_body() {
  local body
  body="$(tr '\n' ' ' <<<"$1" | tr -s ' ')"
  ((${#body} > MAX_BODY_LENGTH)) && body="${body:0:MAX_BODY_LENGTH}…"
  body="${body//&/&amp;}"
  body="${body//</&lt;}"
  body="${body//>/&gt;}"
  printf '%s' "$body"
}

is_session_focused && exit 0

project="$(basename "$(jq -r '.cwd // empty' <<<"$input")")"
summary="Claude Code${project:+ · $project}"

case "$event" in
notification)
  body="$(jq -r '.message // empty' <<<"$input")"
  urgency=critical
  sound=window-question
  ;;
stop)
  body="$(last_assistant_text)"
  urgency=normal
  sound=complete
  ;;
*)
  echo "Unknown event: $event" >&2
  exit 2
  ;;
esac

notify-send -a "Claude Code" -u "$urgency" "$summary" "$(format_body "${body:-Done}")"
setsid -f pw-play "/usr/share/sounds/freedesktop/stereo/$sound.oga" >/dev/null 2>&1

exit 0
