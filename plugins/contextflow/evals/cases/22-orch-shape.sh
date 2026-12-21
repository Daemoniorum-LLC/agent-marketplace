#!/usr/bin/env bash
# Orchestrator handoff shape: CONTEXTFLOW_HANDOFF_SHAPE=orchestrator swaps the required sections for the orchestrator's nine.

r=$(repo o1 "$CFG")
S=$(sdir "$r")
line 120000 o1 > "$T/o1.jsonl"
ORCH_SECTIONS=("Where things stand" "Next steps" "Decisions" "Facts not to re-derive" "Queue" "Waiting on and owed" "Watches and loops to re-arm" "Working agreements" "Patterns to carry forward")
orch_handoff() { # <file> <turn> [omitted section]
  local s
  { echo "turn: $2"; for s in "${ORCH_SECTIONS[@]}"; do [[ "$s" == "${3:-}" ]] && continue; echo "## $s"; sbody "$s" "$2"; done; } > "$1"
}
cli_o() { CONTEXTFLOW_HANDOFF_SHAPE=orchestrator bash "$HOOKS/lib/cli.sh" "$@"; }

orch_handoff "$T/o-ok.md" o1
ok "$(cli_o check "$T/o-ok.md" o1; echo "rc=$?")" "rc=0" "2b.3 a handoff with the 9 orchestrator sections passes in the orchestrator shape"
orch_handoff "$T/o-noq.md" o1 "Queue"
has "$(cli_o check "$T/o-noq.md" o1)" 'missing or empty: Queue' "2b.3 the same handoff without Queue fails"
orch_handoff "$T/o-nonext.md" o1 "Next steps"
has "$(cli_o check "$T/o-nonext.md" o1)" 'missing or empty: Next steps' "C2 the same handoff without Next steps fails"
has "$(bash "$HOOKS/lib/cli.sh" check "$T/o-ok.md" o1)" 'missing or empty: Goal' "2b.3 unset: the default sections still apply"
has "$(CONTEXTFLOW_HANDOFF_SHAPE=other bash "$HOOKS/lib/cli.sh" check "$T/o-ok.md" o1)" 'missing or empty: Goal' "2b.3 any other value keeps the default sections"
handoff "$T/d-ok.md" o1
ok "$(cli_o check "$T/d-ok.md" o1 | grep -c 'missing or empty: Where things stand')" "1" "2b.3 a default-shaped handoff fails in the orchestrator shape"
ok "$(bash "$HOOKS/lib/cli.sh" check "$T/d-ok.md" o1; echo "rc=$?")" "rc=0" "2b.3 and passes with the var unset"

# The request names the list the check uses.
out=$(CONTEXTFLOW_HANDOFF_SHAPE=orchestrator stop_run "$r" ok1 "$T/o1.jsonl")
has "$out" '## Where things stand, ## Next steps, ## Decisions, ## Facts not to re-derive, ## Queue, ## Waiting on and owed, ## Watches and loops to re-arm, ## Working agreements, ## Patterns to carry forward' "2b.3 the request names the orchestrator sections"
hasnt "$out" '## Goal' "2b.3 and not the default ones"
