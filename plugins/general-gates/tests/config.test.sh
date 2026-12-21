#!/usr/bin/env bash
# AGENT_TOOLS_GATES_CONFIG replaces the default switch file (spec 12, cases C13, C14). Command text only.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
T=tmux-destructive-gate.sh
DEF="$XDG_CONFIG_HOME/agent-tools/gates.json"; mkdir -p "$(dirname "$DEF")"
OFF='{"gates":{"tmux-destructive":{"enabled":false}}}'
echo '{"gates":{}}' > "$DEF"
echo "$OFF" > "$TMP/off.json"
AGENT_TOOLS_GATES_CONFIG="$TMP/off.json" run $T 'tmux kill-server'
{ [ "$RC" -eq 0 ] && [ -z "$OUT" ] && [ -z "$ERR" ]; } && ok "C13 the named file switches the gate off: exit 0, no output" || nok "C13: rc=$RC out=[$OUT] err=[${ERR:0:120}]"
echo "$OFF" > "$DEF"
echo '{"gates":{}}' > "$TMP/says-nothing.json"
AGENT_TOOLS_GATES_CONFIG="$TMP/says-nothing.json" run $T 'tmux kill-server'
[ "$RC" -eq 2 ] && ok "C14 the named file replaces the default: default says off, named file says nothing, gate on" || nok "C14 replace: rc=$RC"
AGENT_TOOLS_GATES_CONFIG="$TMP/missing.json" run $T 'tmux kill-server'
[ "$RC" -eq 2 ] && ok "C14 a missing named file leaves the gate on, default not consulted" || nok "C14 missing: rc=$RC"
echo 'not json' > "$TMP/bad.json"
AGENT_TOOLS_GATES_CONFIG="$TMP/bad.json" run $T 'tmux kill-server'
[ "$RC" -eq 2 ] && ok "C14 a named file that is not JSON leaves the gate on" || nok "C14 bad json: rc=$RC"
echo "$OFF" > "$TMP/unreadable.json"; chmod 000 "$TMP/unreadable.json"
AGENT_TOOLS_GATES_CONFIG="$TMP/unreadable.json" run $T 'tmux kill-server'
[ "$RC" -eq 2 ] && ok "C14 an unreadable named file leaves the gate on" || nok "C14 unreadable: rc=$RC"
AGENT_TOOLS_GATES_CONFIG="" run $T 'tmux kill-server'
[ "$RC" -eq 0 ] && ok "C14 empty variable: the default file is used (off)" || nok "C14 empty: rc=$RC"
echo "$OFF" > "$TMP/off2.json"; echo '{"gates":{}}' > "$DEF"
AGENT_TOOLS_GATES_CONFIG="$TMP/off2.json" run $T 'tmux kill-server'
[ "$RC" -eq 0 ] && ok "the file is read at every call (rewritten between calls)" || nok "reread: rc=$RC"
echo '{"gates":{}}' > "$TMP/off2.json"
AGENT_TOOLS_GATES_CONFIG="$TMP/off2.json" run $T 'tmux kill-server'
[ "$RC" -eq 2 ] && ok "and read again after it changes" || nok "reread 2: rc=$RC"
exit "$bad"
