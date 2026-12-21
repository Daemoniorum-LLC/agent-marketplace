#!/usr/bin/env bash
# Holds end early on growth (spec 11): a fresh conversation, a cooldown and a give-up stop holding once the context
# has grown cooldownGrowthTokens since the hold began (fromTokens). Case labels start with the spec's case number
# (C1 ... C17). Default settings: threshold 200,000 tokens for the model used, minTurnsBetweenClears 20, growth 40,000.

hg_cli() { bash "$HOOKS/lib/cli.sh" "$@"; }
# hg_turn <repo> <sid> <tokens>: one new turn of <tokens> in the session's transcript, then the Stop.
hg_turn() { line "$3" "hg$RANDOM$RANDOM" >> "$T/$2.jsonl"; stop_run "$1" "$2" "$T/$2.jsonl"; }
# hg_state <repo> <sid> <jq-filter>: a filter over the state, "none" when there is no state.
hg_state() { local s; s=$(hg_cli state "$1" "$2" 2>/dev/null) || { echo none; return; }; jq -c "$3" <<<"$s"; }
# hg_fresh <repo> <sid>: a conversation started by a clear.
hg_fresh() { : > "$T/$2.jsonl"; clear_run "$1" "$2" >/dev/null; }
# hg_fromfile <repo> <sid> <jq-filter>: a filter over the fresh-conversation file.
hg_fromfile() { jq -c "$3" "$(sdir "$1")/fresh-$2.json" 2>/dev/null || echo none; }
# hg_seed <repo> <sid> <file> <json>: write a state or fresh file by hand, as an older version or a case needs it.
hg_seed() { mkdir -p "$(sdir "$1")"; printf '%s\n' "$4" > "$(sdir "$1")/$3-$2.json"; }
# hg_kind <output>: "block", "note" or "none" for a Stop's output.
hg_kind() { if [[ -z "$1" ]]; then echo none; elif [[ "$(jq -r .decision <<<"$1")" == block ]]; then echo block; else echo note; fi; }
# hg_cooldown <repo> <sid>: a session whose handoff passed at 206,000 and was retired at 230,000: cooldown, from 230,000.
hg_cooldown() {
  : > "$T/$2.jsonl"; hg_turn "$1" "$2" 206000 >/dev/null
  handoff "$(sdir "$1")/$2.md" "$(hg_cli state "$1" "$2" | jq -r .turn)"
  hg_turn "$1" "$2" 206000 >/dev/null
  hg_turn "$1" "$2" 230000 >/dev/null
}
# hg_failed <repo> <sid> <tokens>: a request at <tokens>, then two failed checks one Stop each: cooldown from the second.
hg_failed() {
  : > "$T/$2.jsonl"; hg_turn "$1" "$2" "$3" >/dev/null
  hg_turn "$1" "$2" $(( $3 + 1000 )) >/dev/null
  hg_turn "$1" "$2" $(( $3 + 2000 )) >/dev/null
}
# hg_run <repo> <sid> <start> <step> <stops>: that many Stops growing by <step>; prints a kind per Stop, space separated.
hg_run() {
  local t=$3 i o k=""
  for ((i = 0; i < $5; i++)); do o=$(hg_turn "$1" "$2" "$t"); k+="$(hg_kind "$o") "; t=$((t + $4)); done
  echo "${k% }"
}
NONE14="none none none none none none none none none none none none none none"

# C1: the reported case, a fresh conversation at 62,000 tokens growing 20,000 per Stop: the request at 202,000.
r=$(repo hg1); hg_fresh "$r" a
ok "$(hg_run "$r" a 62000 20000 8)" "none none none none none none none block" "C1 fresh from 62,000: silent to 182,000, the request at the first Stop over 200,000 (202,000)"
ok "$(hg_state "$r" a .status)" '"requested"' "C1 and the state is requested"

# C2: after a retired handoff.
r=$(repo hg2); hg_cooldown "$r" a
ok "$(hg_state "$r" a '{status, fromTokens}')" '{"status":"cooldown","fromTokens":230000}' "C2 setup: retired at 230,000, the cooldown starts there"
ok "$(hg_run "$r" a 250000 20000 2)" "none block" "C2 nothing at 250,000; the request at 270,000"

# C3: after two failed checks.
r=$(repo hg3); hg_failed "$r" a 205000
ok "$(hg_state "$r" a '{status, fromTokens}')" '{"status":"cooldown","fromTokens":207000}' "C3 setup: the second failure at 207,000"
ok "$(hg_run "$r" a 227000 20000 2)" "none block" "C3 nothing at 227,000; the request at 247,000"

# C4: a fresh conversation over the threshold on its first turn.
r=$(repo hg4); hg_fresh "$r" a
out=$(hg_turn "$r" a 210000)
has "$out" "It will not ask for a handoff until the context has grown by 40000 tokens; raise the threshold or start a new session." "C4 the give-up note has the new text"
ok "$(hg_state "$r" a '{status, fromTokens}')" '{"status":"gave-up","fromTokens":210000}' "C4 the state is gave-up, from 210,000"
ok "$(hg_run "$r" a 230000 20000 2)" "none block" "C4 nothing at 230,000; the request at 250,000"
ok "$(hg_state "$r" a .status)" '"requested"' "C4 and the gave-up state is gone"

# C5: fromTokens is recorded where the hold starts and not changed by later Stops.
r=$(repo hg5a); hg_fresh "$r" a
hg_turn "$r" a 62000 >/dev/null; hg_turn "$r" a 82000 >/dev/null; hg_turn "$r" a 102000 >/dev/null
ok "$(hg_fromfile "$r" a '{turns, fromTokens}')" '{"turns":3,"fromTokens":62000}' "C5 the fresh file records its first size and keeps it"
r=$(repo hg5b); hg_cooldown "$r" a; hg_turn "$r" a 250000 >/dev/null; hg_turn "$r" a 252000 >/dev/null
ok "$(hg_state "$r" a '{status, fromTokens}')" '{"status":"cooldown","fromTokens":230000}' "C5 a cooldown keeps its start size while it counts down"
r=$(repo hg5c); hg_failed "$r" a 205000; hg_turn "$r" a 210000 >/dev/null
ok "$(hg_state "$r" a .fromTokens)" "207000" "C5 so does a cooldown from two failed checks"
r=$(repo hg5d); hg_fresh "$r" a; hg_turn "$r" a 210000 >/dev/null; hg_turn "$r" a 230000 >/dev/null
ok "$(hg_state "$r" a '{status, fromTokens}')" '{"status":"gave-up","fromTokens":210000}' "C5 and a give-up"

# C6: small growth keeps the count.
r=$(repo hg6 '{"minTurnsBetweenClears":3}'); hg_cooldown "$r" a
ok "$(hg_run "$r" a 231000 1000 3)" "none none block" "C6 a cooldown growing 1,000 per Stop lasts its 3 Stops and then asks"

# C7: a fresh conversation growing slowly from just under the threshold.
r=$(repo hg7 '{"minTurnsBetweenClears":3}'); hg_fresh "$r" a
ok "$(hg_run "$r" a 199000 1000 3)" "none none block" "C7 a fresh conversation growing 1,000 per Stop is asked only after its 3 Stops"

# C8: the rule is not applied under the threshold.
r=$(repo hg8); hg_seed "$r" a state '{"status":"cooldown","cooldown":15,"rotate":false,"fromTokens":10000}'
: > "$T/a.jsonl"
ok "$(hg_turn "$r" a 150000)" "" "C8 under the threshold a cooldown with 140,000 growth asks nothing"
ok "$(hg_state "$r" a '{status, cooldown, fromTokens}')" '{"status":"cooldown","cooldown":14,"fromTokens":10000}' "C8 and is not ended early"

# C9: the rule off.
Z='{"cooldownGrowthTokens":0}'
r=$(repo hg9a "$Z"); hg_fresh "$r" a
ok "$(hg_run "$r" a 62000 20000 14)" "$NONE14" "C9 off: the reported case gives no request"
r=$(repo hg9b "$Z"); hg_cooldown "$r" a
ok "$(hg_run "$r" a 250000 20000 10)" "none none none none none none none none none none" "C9 off: a retired handoff's cooldown holds to 430,000"
r=$(repo hg9c "$Z"); hg_failed "$r" a 205000
ok "$(hg_run "$r" a 227000 20000 10)" "none none none none none none none none none none" "C9 off: so does the cooldown after two failures"
r=$(repo hg9d "$Z"); hg_fresh "$r" a
out=$(hg_turn "$r" a 210000)
has "$out" "It will not ask for a handoff again in this session; raise the threshold or start a new session." "C9 off: the give-up note has the 0.6.0 text"
ok "$(hg_run "$r" a 230000 20000 25)" "$(printf 'none %.0s' {1..25} | sed 's/ $//')" "C9 off: and it holds to 710,000"

# C10: a fresh conversation over the threshold is not asked on its first Stop, whatever its size.
for sz in 205000 400000 900000; do
  r=$(repo hg10-$sz); hg_fresh "$r" a
  ok "$(hg_kind "$(hg_turn "$r" a $sz)")" "note" "C10 at $sz: the first Stop gives a note, not a request"
  ok "$(hg_state "$r" a .status)" '"gave-up"' "C10 at $sz: and the state is gave-up"
  ok "$(hg_turn "$r" a $((sz + 1000)))" "" "C10 at $sz: nor on the second Stop"
done

# C11: files from an older version get a start size and are not ended early at that Stop.
r=$(repo hg11a); hg_seed "$r" a fresh '{"turns":3}'; : > "$T/a.jsonl"
ok "$(hg_turn "$r" a 400000)" "" "C11 an older fresh file at 400,000: nothing is asked"
ok "$(hg_fromfile "$r" a .fromTokens)" "400000" "C11 and it gets this Stop's size"
r=$(repo hg11b); hg_seed "$r" a state '{"status":"cooldown","cooldown":5,"rotate":false}'; : > "$T/a.jsonl"
ok "$(hg_turn "$r" a 400000)" "" "C11 an older cooldown: nothing is asked"
ok "$(hg_state "$r" a '{status, cooldown, fromTokens}')" '{"status":"cooldown","cooldown":4,"fromTokens":400000}' "C11 it gets this Stop's size and counts on"
r=$(repo hg11c); hg_seed "$r" a state '{"status":"gave-up","reason":"over the threshold on its first turn","rotate":false}'; : > "$T/a.jsonl"
ok "$(hg_turn "$r" a 400000)" "" "C11 an older give-up: nothing is asked"
ok "$(hg_state "$r" a '{status, fromTokens}')" '{"status":"gave-up","fromTokens":400000}' "C11 it gets this Stop's size"
ok "$(hg_run "$r" a 420000 20000 2)" "none block" "C11 and growth counts from there"

# C12: a request after an early end starts a new hold with a new start size.
r=$(repo hg12); hg_failed "$r" a 205000
ok "$(hg_turn "$r" a 247000 | jq -r .decision)" "block" "C12 setup: the early end asks at 247,000"
hg_turn "$r" a 248000 >/dev/null; hg_turn "$r" a 249000 >/dev/null
ok "$(hg_state "$r" a '{status, fromTokens}')" '{"status":"cooldown","fromTokens":249000}' "C12 two failures: a new cooldown with a new start size"
ok "$(hg_run "$r" a 269000 20000 2)" "none block" "C12 the next request needs a further 40,000 (289,000)"

# C13: each hold is ended by its own growth.
r=$(repo hg13a); hg_seed "$r" a state '{"status":"cooldown","cooldown":15,"rotate":false,"fromTokens":150000}'
hg_seed "$r" a fresh '{"turns":2,"fromTokens":260000}'; : > "$T/a.jsonl"
ok "$(hg_turn "$r" a 210000)" "" "C13 a cooldown grown enough inside a fresh conversation that has not: nothing is asked"
ok "$(hg_state "$r" a .)" "none" "C13 the cooldown has ended"
r=$(repo hg13b); hg_seed "$r" a state '{"status":"cooldown","cooldown":15,"rotate":false,"fromTokens":205000}'
hg_seed "$r" a fresh '{"turns":2,"fromTokens":100000}'; : > "$T/a.jsonl"
ok "$(hg_turn "$r" a 210000)" "" "C13 the fresh hold grown enough but the cooldown not: nothing is asked"
ok "$(hg_state "$r" a '{status, cooldown}')" '{"status":"cooldown","cooldown":14}' "C13 the cooldown stays"

# C14: a plain force over the threshold still asks at once.
r=$(repo hg14); hg_cooldown "$r" a
hg_cli force "$r" a
ok "$(hg_turn "$r" a 231000 | jq -r .decision)" "block" "C14 force during a hold with no growth asks at once"

# C15: a rotate mark in its lifetime keeps the rotate request and its rotateAt through an early end.
r=$(repo hg15); : > "$T/a.jsonl"
hg_cli force "$r" a rotate; hg_turn "$r" a 30000 >/dev/null
K=$(( $(date +%s) - 600 ))
f="$(sdir "$r")/state-a.json"; jq -c --argjson a "$K" '.rotateAt = $a' "$f" > "$f.new" && mv "$f.new" "$f"
handoff "$(sdir "$r")/a.md" "$(hg_cli state "$r" a | jq -r .turn)"; hg_turn "$r" a 205000 >/dev/null
hg_turn "$r" a 226000 >/dev/null
ok "$(hg_state "$r" a '{status, rotate, fromTokens}')" '{"status":"cooldown","rotate":true,"fromTokens":226000}' "C15 setup: a rotate cooldown from 226,000"
out=$(hg_turn "$r" a 266000)
has "$out" "session manager requested a restart" "C15 the early end asks the rotate request"
ok "$(hg_state "$r" a "[.status, .rotate, .rotateAt]")" "[\"requested\",true,$K]" "C15 the state is requested, rotate, with its rotateAt unchanged"

# C16: each early end writes its log line.
r=$(repo hg16a); hg_fresh "$r" a; hg_run "$r" a 62000 20000 8 >/dev/null
has "$(cat "$(sdir "$r")/hook.log")" "stop a: hold ended early (fresh): grown 140000 tokens since 62000" "C16 fresh"
r=$(repo hg16b); hg_cooldown "$r" a; hg_run "$r" a 250000 20000 2 >/dev/null
has "$(cat "$(sdir "$r")/hook.log")" "stop a: hold ended early (cooldown): grown 40000 tokens since 230000" "C16 cooldown"
r=$(repo hg16c); hg_fresh "$r" a; hg_turn "$r" a 210000 >/dev/null; hg_run "$r" a 230000 20000 2 >/dev/null
has "$(cat "$(sdir "$r")/hook.log")" "stop a: hold ended early (gave-up): grown 40000 tokens since 210000" "C16 gave-up"

# C17: a compaction during a cooldown ends nothing early and keeps the start size.
r=$(repo hg17); hg_cooldown "$r" a
ok "$(hg_turn "$r" a 210000)" "" "C17 the context falls to 210,000, still over the threshold: nothing is asked"
ok "$(hg_state "$r" a '{status, fromTokens}')" '{"status":"cooldown","fromTokens":230000}' "C17 and the cooldown keeps its start size"
