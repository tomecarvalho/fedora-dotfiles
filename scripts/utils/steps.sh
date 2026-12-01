#!/usr/bin/env bash

# Shared step selection and dispatch for installation scripts.
util_print_step_list() {
  local i=1
  local name

  for name in "${ALL_STEPS[@]}"; do
    printf "  %2d) %s\n" "$i" "$name"
    ((i += 1))
  done
}

# Arguments: [--forward-arguments] <installer arguments...>
util_run_steps() {
  local forward_arguments=false
  if [[ "${1-}" == "--forward-arguments" ]]; then
    forward_arguments=true
    shift
  fi

  local steps_arg=""
  local list_only=false
  local step
  local name
  local valid
  local idx
  local s
  local -a step_args=()
  local -a raw=()
  local -a run_steps=()
  local -A requested=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
    -s | --steps)
      if [[ -n "${2-}" ]]; then
        steps_arg="$2"
        shift 2
        continue
      fi
      echo "Error: --steps requires an argument" >&2
      usage
      return 2
      ;;
    -l | --list)
      list_only=true
      shift
      ;;
    -h | --help)
      usage
      return 0
      ;;
    --)
      if [[ "$forward_arguments" != true ]]; then
        echo "Unknown argument: $1" >&2
        usage
        return 2
      fi
      shift
      step_args+=("$@")
      break
      ;;
    *)
      if [[ "$forward_arguments" == true ]]; then
        step_args+=("$1")
        shift
      else
        echo "Unknown argument: $1" >&2
        usage
        return 2
      fi
      ;;
    esac
  done

  if [[ "$list_only" == true ]]; then
    usage
    return 0
  fi

  if [[ -z "$steps_arg" ]]; then
    run_steps=("${ALL_STEPS[@]}")
  else
    IFS=',' read -ra raw <<<"$steps_arg"
    for step in "${raw[@]}"; do
      step="$(echo "$step" | xargs)"
      [[ -z "$step" ]] && continue

      if [[ "$step" =~ ^[0-9]+$ ]]; then
        idx=$((10#$step))
        if ((idx < 1 || idx > ${#ALL_STEPS[@]})); then
          echo "Invalid step number: $step" >&2
          return 2
        fi
        name="${ALL_STEPS[$((idx - 1))]}"
        requested["$name"]=1
      else
        valid=false
        for name in "${ALL_STEPS[@]}"; do
          if [[ "$name" == "$step" ]]; then
            valid=true
            requested["$name"]=1
            break
          fi
        done
        if [[ "$valid" != true ]]; then
          echo "Invalid step name: $step" >&2
          return 2
        fi
      fi
    done

    for name in "${ALL_STEPS[@]}"; do
      if [[ -n "${requested[$name]+x}" ]]; then
        run_steps+=("$name")
      fi
    done
  fi

  for s in "${run_steps[@]}"; do
    if declare -F "$s" >/dev/null; then
      "$s" "${step_args[@]}" || return $?
    else
      echo "Unknown step function: $s" >&2
      return 3
    fi
  done
}
