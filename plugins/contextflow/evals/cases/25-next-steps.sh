#!/usr/bin/env bash
# The Next steps section: its three rules are checked in both shapes, and the request asks for them.

NS_DEFAULT=("Goal" "Done" "In progress" "Next steps" "Pending" "Open waits and owed items" "Watches and loops to re-arm" "Decisions" "References")
NS_ORCH=("Where things stand" "Next steps" "Decisions" "Facts not to re-derive" "Queue" "Waiting on and owed" "Watches and loops to re-arm" "Working agreements" "Patterns to carry forward")
# ns_write <default|orchestrator> <file> <body of Next steps; "-" omits the section>
ns_write() {
  local -a secs=("${NS_DEFAULT[@]}")
  local s
  [[ "$1" == orchestrator ]] && secs=("${NS_ORCH[@]}")
  { echo "turn: n1"
    for s in "${secs[@]}"; do
      if [[ "$s" == "Next steps" ]]; then [[ "$3" == "-" ]] && continue; echo "## $s"; printf '%s\n' "$3"; else echo "## $s"; echo "- $s"; fi
    done; } > "$2"
}
ns_check() { CONTEXTFLOW_HANDOFF_SHAPE=$1 bash "$HOOKS/lib/cli.sh" check "$2" n1; }
GOOD=$'1. run the eval\nUncommitted work: none\nUnanswered messages: none'

for shape in default orchestrator; do
  ns_write "$shape" "$T/n-ok.md" "$GOOD"
  ok "$(ns_check "$shape" "$T/n-ok.md"; echo "rc=$?")" "rc=0" "C3 $shape: the three lines with none pass"
  ns_write "$shape" "$T/n-order.md" $'Unanswered messages: msg-4 from the planner, asks for a status\nsome note\nUncommitted work: two files in src/, commit them\n1. answer msg-4\n2. push'
  ok "$(ns_check "$shape" "$T/n-order.md"; echo "rc=$?")" "rc=0" "C3 $shape: the three lines in another order, with other lines between, pass"

  ns_write "$shape" "$T/n-1.md" "-"
  ok "$(ns_check "$shape" "$T/n-1.md")" 'missing or empty: Next steps; ' "C3 $shape: no Next steps section is named alone"
  ns_write "$shape" "$T/n-2.md" $'Uncommitted work: none\nUnanswered messages: none\nContinue.'
  ok "$(ns_check "$shape" "$T/n-2.md")" 'Next steps needs a first action on a line starting "1. "; ' "C3 $shape: no line starting 1. is named alone"
  for none in "none" "None." "N/A" "n/a." "Nothing" "NOTHING."; do
    ns_write "$shape" "$T/n-3.md" $"1. $none"$'\nUncommitted work: none\nUnanswered messages: none'
    ok "$(ns_check "$shape" "$T/n-3.md")" 'Next steps item 1 cannot be "none": name the first action, even if it is a check; ' "C3 $shape: item 1 reading [$none] is named alone"
  done
  ns_write "$shape" "$T/n-3b.md" $'1. none of the listed checks apply, so read the log\nUncommitted work: none\nUnanswered messages: none'
  ok "$(ns_check "$shape" "$T/n-3b.md"; echo "rc=$?")" "rc=0" "C3 $shape: item 1 that only begins with the word none passes"
  ns_write "$shape" "$T/n-4.md" $'1. run the eval\nUnanswered messages: none'
  ok "$(ns_check "$shape" "$T/n-4.md")" 'Next steps needs a line starting "Uncommitted work: " (what and where, or none); ' "C3 $shape: no Uncommitted work line is named alone"
  ns_write "$shape" "$T/n-5.md" $'1. run the eval\nUncommitted work: none'
  ok "$(ns_check "$shape" "$T/n-5.md")" 'Next steps needs a line starting "Unanswered messages: " (id, from whom, what it asks; or none); ' "C3 $shape: no Unanswered messages line is named alone"
  ns_write "$shape" "$T/n-6.md" $'1. run the eval\nUncommitted work:\nUnanswered messages: none'
  has "$(ns_check "$shape" "$T/n-6.md")" 'needs a line starting "Uncommitted work: "' "C3 $shape: a label with nothing after it is refused"
done

# The request asks for both lines, in both shapes and in the rotate request.
r=$(repo ns1 "$CFG")
line 120000 n1 > "$T/ns1.jsonl"
out=$(stop_run "$r" nr1 "$T/ns1.jsonl")
has "$out" 'item 1 is the first concrete action after the clear' "C4 the default request numbers the steps"
has "$out" 'a line starting \"Uncommitted work: \"' "C4 the default request asks for the Uncommitted work line"
has "$out" 'a line starting \"Unanswered messages: \"' "C4 the default request asks for the Unanswered messages line"
out=$(CONTEXTFLOW_HANDOFF_SHAPE=orchestrator stop_run "$r" nr2 "$T/ns1.jsonl")
has "$out" 'a line starting \"Uncommitted work: \"' "C4 the orchestrator request asks for the Uncommitted work line"
has "$out" 'a line starting \"Unanswered messages: \"' "C4 the orchestrator request asks for the Unanswered messages line"
r2=$(repo ns2 "$CFG")
line 30000 n2 > "$T/ns2.jsonl"
bash "$HOOKS/lib/cli.sh" force "$r2" nr3 rotate
out=$(stop_run "$r2" nr3 "$T/ns2.jsonl")
has "$out" 'session manager requested a restart' "C4 (the rotate request is the one asked)"
has "$out" 'a line starting \"Uncommitted work: \"' "C4 the rotate request asks for the Uncommitted work line"
has "$out" 'a line starting \"Unanswered messages: \"' "C4 the rotate request asks for the Unanswered messages line"
