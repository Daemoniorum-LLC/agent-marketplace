# Shared enablement check for every `*-gate.sh` script in this plugin.
#
# Each gate is on by default. A user can switch one off in
#
#   ${XDG_CONFIG_HOME:-$HOME/.config}/agent-tools/gates.json
#
#   { "gates": { "tmux-destructive": { "enabled": false } } }
#
# When the environment variable AGENT_TOOLS_GATES_CONFIG is set and not empty, that file is read INSTEAD of the one
# above; the default file is then not read at all. A missing, unreadable or non-JSON named file leaves the gate on.
#
# The gate id is the script's filename without `-gate.sh`
# (`tmux-destructive-gate.sh` -> `tmux-destructive`). A gate with no entry, or an
# entry whose `enabled` is not a boolean, keeps its shipped default: on.
#
# FAIL-SAFE DIRECTION: an absent file, an unreadable file, unparseable JSON,
# no `jq` on PATH, an unset HOME — every one of them means "nobody has thrown
# this switch", so the gate falls back to what it ships as, never to silence.
#
# The file is read directly and nothing else is consulted: gates run in every
# session, and a lookup that could hang would be a cost on every Bash call.
#
# Usage, as the FIRST statement of a `*-gate.sh` script, right after
# `set -euo pipefail`:
#
#   source "$(dirname "${BASH_SOURCE[0]}")/lib/gate-enabled.sh"
#   gate_enabled_or_exit
#
# No argument: the id is derived from the calling script's own filename. Pass an
# explicit id only in a test.

gate_config_path() {
  if [ -n "${AGENT_TOOLS_GATES_CONFIG:-}" ]; then
    echo "$AGENT_TOOLS_GATES_CONFIG"
  else
    echo "${XDG_CONFIG_HOME:-${HOME:-}/.config}/agent-tools/gates.json"
  fi
}

# Prints the stored state as "true"/"false", or nothing when the file has no
# boolean for this gate (or cannot be read).
gate_stored_state() {
  local id="$1" store
  store=$(gate_config_path)
  [ -n "$id" ] || return 0
  [ -r "$store" ] || return 0
  command -v jq >/dev/null 2>&1 || return 0
  jq -r --arg id "$id" '
    if (.gates[$id].enabled | type) == "boolean" then (.gates[$id].enabled | tostring) else "" end
  ' "$store" 2>/dev/null || true
}

# Exits the CALLING script with 0 (allow, no output) if its gate is switched
# off. `exit` rather than `return` is intentional: sourced, not subshelled, so
# this ends the gate then and there, before it reads its input.
gate_enabled_or_exit() {
  local id file script
  script="${BASH_SOURCE[1]:-}" # the script that sourced this file: the gate
  if [ $# -gt 0 ]; then
    id="$1"
  else
    file=$(basename "$script")
    id="${file%-gate.sh}"
    # A caller whose name does not end in -gate.sh is not a gate.
    [ "$id" != "$file" ] || return 0
  fi
  if [ "$(gate_stored_state "$id")" = "false" ]; then
    exit 0
  fi
}
