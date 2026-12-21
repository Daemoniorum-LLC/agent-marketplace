#!/usr/bin/env bash
# The link between a conversation and its handoff, across a /clear. Needs lib/handoff.sh (cf_save_json).
#
# /clear runs inside the same Claude Code process, so each process keeps one pointer to its checked handoff:
#   ~/.claude/contextflow/pending/<owner>.json  {md, turn, sid, at}   (at = when the handoff passed its check)
# owner = "<pid>_<start>" of the nearest `claude` ancestor. The start time comes from /proc/<pid>/stat (field 22),
# fixed for the life of the process; `ps -o lstart` drifts by seconds to minutes on some kernels (seen on WSL2), so
# it is only the fallback where there is no /proc. CONTEXTFLOW_OWNER prefixes the owner for a session manager. It
# never stands in for the process: with no claude ancestor there is no owner, whatever it says.
#
# Writers: stop.sh sets the pointer when a handoff passes, re-points a resumed process (keeping the pass time), and
# removes it when another session runs in the process. session-clear.sh re-points a resumed process, and removes the
# pointer when it loads, refuses, expires or finds the handoff retired, when the pointer names something that is not
# a handoff path, and when another session starts in the process. Pointers older than 7 days are pruned.
# Test seams: CONTEXTFLOW_PROC_ROOT (default /proc) and CONTEXTFLOW_PROC_FROM (where the walk starts; default the
# hook's parent).
CF_PENDING_DIR="$HOME/.claude/contextflow/pending"
CF_PROC=${CONTEXTFLOW_PROC_ROOT:-/proc}

# cf_proc_info <pid>: prints "<comm>|<ppid>|<start>" from /proc, or fails.
cf_proc_info() {
  local stat rest comm
  [[ -r "$CF_PROC/$1/stat" && -r "$CF_PROC/$1/comm" ]] || return 1
  stat=$(<"$CF_PROC/$1/stat") && comm=$(<"$CF_PROC/$1/comm") || return 1
  rest=${stat##*) }
  read -r -a f <<<"$rest"
  [[ "${f[1]:-}" =~ ^[0-9]+$ && "${f[19]:-}" =~ ^[0-9]+$ ]] || return 1
  printf '%s|%s|%s' "$comm" "${f[1]}" "${f[19]}"
}

# cf_owner: this hook's Claude Code process as a file-safe id, or fails when there is none.
cf_owner() {
  local p=${CONTEXTFLOW_PROC_FROM:-$PPID} i info comm ppid start id=""
  for i in 1 2 3 4 5 6 7 8 9 10; do
    [[ "$p" =~ ^[0-9]+$ ]] && (( p >= 1 )) || break
    if [[ -d "$CF_PROC" ]]; then
      info=$(cf_proc_info "$p") || break
      IFS='|' read -r comm ppid start <<<"$info"
    else
      comm=$(ps -o comm= -p "$p" 2>/dev/null)
      comm=${comm##*/}
      ppid=$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' ')
      start=$(ps -o lstart= -p "$p" 2>/dev/null)
    fi
    if [[ "$comm" == claude ]]; then
      id="${p}_${start}"
      break
    fi
    (( p == 1 )) && break  # pid 1 is not claude: the top of the tree
    p=$ppid
  done
  [[ -n "$id" ]] || return 1
  [[ -n "${CONTEXTFLOW_OWNER:-}" ]] && id="${CONTEXTFLOW_OWNER}@${id}"
  printf '%s' "$id" | tr -c 'A-Za-z0-9._@-' '_'
}

# cf_pending_file <owner>: that process's pointer file.
cf_pending_file() { echo "$CF_PENDING_DIR/$1.json"; }
# cf_pending_get <owner> <field>: one field of that process's pointer (empty when absent).
cf_pending_get() { jq -r --arg f "$2" '.[$f] // empty' "$(cf_pending_file "$1")" 2>/dev/null; }

# cf_pending_set <owner> <md> <turn> <sid> <at>: point that process at a checked handoff. Fails when it cannot write.
cf_pending_set() {
  [[ -n "$1" ]] || return 1
  mkdir -p "$CF_PENDING_DIR" 2>/dev/null
  cf_save_json "$(cf_pending_file "$1")" \
    "$(jq -nc --arg m "$2" --arg t "$3" --arg s "$4" --argjson a "$(cf_int "$5" 0)" '{md:$m, turn:$t, sid:$s, at:$a}')"
}

# cf_pending_drop_other <owner> <sid>: another session now runs in that process, so its handoff is not this one's.
cf_pending_drop_other() {
  local s
  [[ -n "$1" ]] || return 0
  s=$(cf_pending_get "$1" sid)
  [[ -n "$s" && "$s" != "$2" ]] && rm -f "$(cf_pending_file "$1")"
  return 0
}
