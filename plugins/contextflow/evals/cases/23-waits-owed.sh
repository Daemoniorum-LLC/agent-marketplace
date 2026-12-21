#!/usr/bin/env bash
# Waits and owed items: a handoff carries what the session is waiting on and what it owes, in a section of its own.

w_handoff() { # <file> <turn> <body of "Open waits and owed items"; "-" omits the section, "" leaves it empty>
  local s
  {
    echo "turn: $2"
    for s in "Goal" "Done" "In progress" "Next steps" "Pending"; do echo "## $s"; sbody "$s" "$2"; done
    if [[ "$3" != "-" ]]; then echo "## Open waits and owed items"; [[ -n "$3" ]] && echo "$3"; fi
    for s in "Watches and loops to re-arm" "Decisions" "References"; do echo "## $s"; sbody "$s" "$2"; done
  } > "$1"
}
cli_w() { bash "$HOOKS/lib/cli.sh" check "$@"; }

w_handoff "$T/w-none.md" w1 "-"
out=$(cli_w "$T/w-none.md" w1)
has "$out" 'missing or empty: Open waits and owed items' "wo a handoff without Open waits and owed items is refused, naming it"
w_handoff "$T/w-ok.md" w1 "none"
ok "$(cli_w "$T/w-ok.md" w1; echo "rc=$?")" "rc=0" "wo the section saying none passes"
w_handoff "$T/w-empty.md" w1 ""
has "$(cli_w "$T/w-empty.md" w1)" 'missing or empty: Open waits and owed items' "wo the section present but empty is refused"

# Orchestrator shape: "Waiting on" becomes "Waiting on and owed".
w_orch() { # <file> <turn> <name of the fifth section>
  local s
  { echo "turn: $2"; for s in "Where things stand" "Next steps" "Decisions" "Facts not to re-derive" "Queue" "$3" "Watches and loops to re-arm" "Working agreements" "Patterns to carry forward"; do echo "## $s"; sbody "$s" x; done; } > "$1"
}
w_orch "$T/w-o-old.md" w1 "Waiting on"
has "$(CONTEXTFLOW_HANDOFF_SHAPE=orchestrator cli_w "$T/w-o-old.md" w1)" 'missing or empty: Waiting on and owed' "wo orchestrator: ## Waiting on alone is refused"
w_orch "$T/w-o-new.md" w1 "Waiting on and owed"
ok "$(CONTEXTFLOW_HANDOFF_SHAPE=orchestrator cli_w "$T/w-o-new.md" w1; echo "rc=$?")" "rc=0" "wo orchestrator: ## Waiting on and owed passes"

# The request names the new section, in both shapes, and says what goes in it.
r=$(repo w1 "$CFG")
line 120000 w1 > "$T/w1.jsonl"
out=$(stop_run "$r" wr1 "$T/w1.jsonl")
has "$out" '## Pending, ## Open waits and owed items, ## Watches and loops to re-arm' "wo the request names the new section after Pending"
has "$out" 'each answer or report you owe' "wo the request says what goes in it"
out=$(CONTEXTFLOW_HANDOFF_SHAPE=orchestrator stop_run "$r" wr2 "$T/w1.jsonl")
has "$out" '## Waiting on and owed' "wo the orchestrator request names Waiting on and owed"
