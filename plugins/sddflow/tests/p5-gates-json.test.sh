#!/usr/bin/env bash
# P5 (spec 8): general-gates ignores a top-level `sddflow` key in gates.json. gate-enabled.sh is sourced from its
# repo path and asked about each gate with and without the key; the answers must be the same, whether the gate is
# switched on or off. The environment is pinned (I8). TAP output.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
GE="$ROOT/plugins/general-gates/hooks/lib/gate-enabled.sh"
command -v jq >/dev/null 2>&1 || { echo "ok 1 - jq missing # SKIP COULD-NOT-LOOK no jq"; exit 0; }
[ -r "$GE" ] || { echo "not ok 1 - $GE is not readable"; exit 1; }
T="$(mktemp -d)" && [ -d "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg"; mkdir -p "$HOME" "$XDG_CONFIG_HOME/agent-tools"
for v in $(compgen -e | grep '^SDDFLOW_'); do unset "$v"; done
CFG="$XDG_CONFIG_HOME/agent-tools/gates.json"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
# state <gate-id>: what the shared check stores for a gate ("true", "false" or nothing), read in a fresh shell.
state() { bash -c '. "$1"; gate_stored_state "$2"' _ "$GE" "$1" 2>&1; }
# exits <gate-id>: whether gate_enabled_or_exit ends a calling script (rc 0 with output "ended") or lets it run.
exits() { bash -c '. "$1"; gate_enabled_or_exit "$2"; echo ran' _ "$GE" "$1" 2>&1; }
same() {
  local desc="$1" base="$2" with="$3" a b c d
  echo "$base" > "$CFG"; a="$(state tmux-destructive)"; b="$(exits tmux-destructive)"; c="$(state payload-provenance)"; d="$(exits payload-provenance)"
  echo "$with" > "$CFG"
  [ "$(state tmux-destructive)" = "$a" ] && [ "$(exits tmux-destructive)" = "$b" ] && [ "$(state payload-provenance)" = "$c" ] && [ "$(exits payload-provenance)" = "$d" ] \
    && ok "$desc: every general-gates gate answers as before" || nok "$desc: an sddflow key changed an answer"
}
same "no gates entry" '{}' '{"sddflow":{"mode":"strict"}}'
same "one gate switched off" '{"gates":{"tmux-destructive":{"enabled":false}}}' '{"gates":{"tmux-destructive":{"enabled":false}},"sddflow":{"mode":"strict"}}'
same "one gate switched on" '{"gates":{"payload-provenance":{"enabled":true}}}' '{"sddflow":{"mode":"off"},"gates":{"payload-provenance":{"enabled":true}}}'
echo '{"sddflow":{"mode":"strict","enabled":false}}' > "$CFG"
[ -z "$(state sddflow)" ] && ok "an sddflow key is not read as a gate entry" || nok "sddflow was read as a gate"
[ "$(exits tmux-destructive)" = ran ] && ok "an sddflow key does not switch a gate off" || nok "an sddflow key switched a gate off"
echo '{"gates":{"tmux-destructive":{"enabled":false}},"sddflow":{"mode":"strict"}}' > "$CFG"
[ "$(state tmux-destructive)" = false ] && [ -z "$(exits tmux-destructive | grep -c ran | grep -v 0)" ] && ok "a switched-off gate stays off beside the key" || nok "a switched-off gate came on"
exit "$bad"
