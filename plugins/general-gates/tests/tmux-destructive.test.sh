#!/usr/bin/env bash
# tmux-destructive gate (TAP). The gate only reads command text and never runs tmux, so every command below is
# text on stdin; the ones that name a socket use -L/-S labels, and no test touches the default tmux server.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
G=tmux-destructive-gate.sh
expect 2 "blocks the incident command: TMUX_TMPDIR from an earlier call is not isolation" $G 'TMUX_TMPDIR="$SANDBOX" tmux kill-server'
[[ "$ERR" == *BLOCKED* ]] && ok "incident block says BLOCKED" || nok "incident block lacks BLOCKED"
expect 2 "blocks it even with a real-looking TMUX_TMPDIR value (the value is never read)" $G 'TMUX_TMPDIR="/some/real/looking/path" tmux kill-server'
expect 2 "blocks bare tmux kill-server" $G 'tmux kill-server'
expect 2 "blocks bare tmux kill-session against a named peer" $G 'tmux kill-session -t some-other-session'
expect 2 "blocks kill-window" $G 'tmux kill-window -t 2'
expect 2 "blocks killw (alias)" $G 'tmux killw -t 2'
expect 2 "blocks kill-pane" $G 'tmux kill-pane -t 2.0'
expect 2 "blocks killp (alias)" $G 'tmux killp -t 2.0'
expect 0 "allows an explicit -L socket label" $G 'tmux -L gatetest kill-server'
expect 0 "allows an explicit -S socket path" $G 'tmux -S /tmp/gatetest-sock kill-server'
expect 0 "allows -L with the value attached" $G 'tmux -Lgatetest kill-session -t x'
expect 0 "allows -L among other flags" $G 'tmux -L gatetest -f /tmp/conf kill-server'
expect 2 "a chained, unrelated curl -sS does not excuse a bare kill-server" $G 'curl -sS http://example.test/api/health ; tmux kill-server'
[[ "$ERR" == *BLOCKED* ]] && ok "chained case says BLOCKED" || nok "chained case lacks BLOCKED"
expect 2 "an isolated tmux earlier in a chain does not excuse a bare one later" $G 'tmux -L gatetest kill-session -t x ; tmux kill-server'
expect 0 "no-op for an unrelated command" $G 'git status'
expect 0 "no-op for tmux list-sessions" $G 'tmux list-sessions'
expect 0 "no-op for tmux new-session" $G 'tmux new-session -d -s foo'
expect 0 "a session name that merely contains a verb-shaped substring" $G 'tmux new-session -d -s kill-session-foo'
expect 0 "a payload that only MENTIONS the command (echo)" $G 'echo "reminder: never run tmux kill-server unlabeled"'
expect 0 "a curl body that only CITES kill-server" $G "curl -X POST http://example.test/api/docs -d '{\"body\":\"never run tmux kill-server unlabeled\"}'"
expect 2 "a real kill after a citation in the same command still blocks" $G "curl -d '{\"note\":\"kill-server\"}' ; tmux kill-server"
run_raw $G 'not valid json {{{'
{ [ "$RC" -eq 3 ] && [[ "$ERR" != BLOCKED* ]]; } && ok "a non-JSON hook payload: the gate says it cannot decide (exit 3, no refusal word); the launcher decides" || nok "non-JSON payload: exit $RC, stderr ${ERR:0:120}"
run $G 'tmux kill-server'
{ [[ "$ERR" == *-L* ]] && [[ "${ERR,,}" == *tmux_tmpdir* ]]; } && ok "the block message names the remedy (-L) and TMUX_TMPDIR" || nok "block message lacks the remedy"

# gates.json: absent file means the gate is on; a file turning it off means exit 0 and no output.
rm -f "$XDG_CONFIG_HOME/agent-tools/gates.json"
expect 2 "gates.json absent: the gate is on" $G 'tmux kill-server'
mkdir -p "$XDG_CONFIG_HOME/agent-tools"
echo '{"gates":{"tmux-destructive":{"enabled":false}}}' > "$XDG_CONFIG_HOME/agent-tools/gates.json"
run $G 'tmux kill-server'
{ [ "$RC" -eq 0 ] && [ -z "$OUT" ] && [ -z "$ERR" ]; } && ok "gates.json turning the gate off: exit 0, no output" || nok "off switch: exit $RC out=[$OUT] err=[$ERR]"
echo '{"gates":{"payload-provenance":{"enabled":false}}}' > "$XDG_CONFIG_HOME/agent-tools/gates.json"
expect 2 "gates.json turning a DIFFERENT gate off leaves this one on" $G 'tmux kill-server'
echo '{"gates":{"tmux-destructive":{"enabled":true}}}' > "$XDG_CONFIG_HOME/agent-tools/gates.json"
expect 2 "gates.json with the gate explicitly on: on" $G 'tmux kill-server'
echo 'not json' > "$XDG_CONFIG_HOME/agent-tools/gates.json"
expect 2 "gates.json unreadable as JSON: falls back to the shipped default (on)" $G 'tmux kill-server'
exit "$bad"
