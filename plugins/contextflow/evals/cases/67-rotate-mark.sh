#!/usr/bin/env bash
# The rotate mark's lifetime (spec 10): the mark expires after rotateMaxAgeMinutes, cli.sh unrotate ends it early,
# a drop applies the ordinary rules, and the first-turn guard keeps a fresh conversation's mark. A case ages a mark by
# rewriting rotateAt in the state file. Case labels start with the spec's case number (C1 ... C17).

cli() { bash "$HOOKS/lib/cli.sh" "$@"; }

# rm_turn <repo> <sid> <tokens>: one new turn of <tokens> in the session's transcript, then the Stop.
rm_turn() { line "$3" "rt$RANDOM$RANDOM" >> "$T/$2.jsonl"; stop_run "$1" "$2" "$T/$2.jsonl"; }
# rm_setat <repo> <sid> <epoch-or-null>: rewrite rotateAt in the state file.
rm_setat() {
  local f; f="$(sdir "$1")/state-$2.json"
  jq -c --argjson a "$3" 'if $a == null then del(.rotateAt) else .rotateAt = $a end' "$f" > "$f.new" && mv "$f.new" "$f"
}
# rm_age <repo> <sid> <minutes>: the mark began that many minutes ago.
rm_age() { rm_setat "$1" "$2" "$(( $(date +%s) - $3 * 60 ))"; }
# rm_st <repo> <sid> <jq-filter>: a filter over the state, "none" when there is no state.
rm_st() { cli state "$1" "$2" 2>/dev/null | jq -c "$3" || echo none; }
rm_state() { local s; s=$(cli state "$1" "$2" 2>/dev/null) || { echo none; return; }; jq -c "$3" <<<"$s"; }
# rm_request <repo> <sid>: a rotate request under the threshold (state requested).
rm_request() { : > "$T/$2.jsonl"; cli force "$1" "$2" rotate; rm_turn "$1" "$2" 30000 >/dev/null; }
# rm_pass <repo> <sid> <tokens>: write a passing handoff for the requested turn and run the Stop that checks it.
rm_pass() { handoff "$(sdir "$1")/$2.md" "$(cli state "$1" "$2" | jq -r .turn)"; rm_turn "$1" "$2" "$3"; }
# rm_cooldown <repo> <sid>: a rotate cycle whose handoff passed and was outgrown, so the state is cooldown (3 turns).
rm_cooldown() { rm_request "$1" "$2"; rm_pass "$1" "$2" 31000 >/dev/null; rm_turn "$1" "$2" 55000 >/dev/null; }
RMCFG='{"perModel":{"claude-opus-5":{"tokens":100000}},"minTurnsBetweenClears":3}'
RMSTATE='{status, rotate, hasAt: has("rotateAt")}'

# C1: a rotate cycle nobody acts on stops asking once the mark is old.
r=$(repo rm1 "$RMCFG"); d=$(sdir "$r")
rm_cooldown "$r" a
ok "$(rm_state "$r" a "$RMSTATE")" '{"status":"cooldown","rotate":true,"hasAt":true}' "C1 setup: the outgrown rotate handoff cools down, marked, with its start time"
rm_age "$r" a 61
out=""
for i in $(seq 1 23); do out+=$(rm_turn "$r" a 40000); done
ok "$out" "" "C1 an expired mark: the cooldown ends and 20 more turns under the threshold print nothing"
ok "$(rm_state "$r" a .)" "none" "C1 and leave no state"

# C2: inside the lifetime nothing changes.
r=$(repo rm2 "$RMCFG")
rm_cooldown "$r" a
rm_age "$r" a 59
ok "$(rm_turn "$r" a 40000)$(rm_turn "$r" a 40000)" "" "C2 a 59-minute mark: the cooldown counts silently"
has "$(rm_turn "$r" a 40000)" "session manager requested a restart" "C2 and the cooldown's end asks for the rotate handoff again"
ok "$(rm_state "$r" a '{status, rotate}')" '{"status":"requested","rotate":true}' "C2 requested, still rotate"

# C3: rotateAt is carried unchanged; an ordinary cycle has none.
r=$(repo rm3 "$RMCFG"); d=$(sdir "$r")
before=$(date +%s)
rm_request "$r" a
at=$(rm_state "$r" a .rotateAt)
ok "$([[ "$at" =~ ^[0-9]+$ ]] && (( at >= before && at <= $(date +%s) )) && echo whole)" "whole" "C3 rotateAt is a whole number, the time the marker was consumed"
K=$(( $(date +%s) - 600 ))
rm_setat "$r" a "$K"
handoff "$d/a.md" "$(cli state "$r" a | jq -r .turn)" "" "Next steps"
rm_turn "$r" a 31000 >/dev/null
ok "$(rm_state "$r" a '[.status, .rotateAt]')" "[\"requested\",$K]" "C3 a failed check keeps rotateAt in requested"
rm_pass "$r" a 32000 >/dev/null
ok "$(rm_state "$r" a '[.status, .rotateAt]')" "[\"handed-off\",$K]" "C3 and in handed-off"
rm_turn "$r" a 56000 >/dev/null
ok "$(rm_state "$r" a '[.status, .rotateAt]')" "[\"cooldown\",$K]" "C3 and in cooldown"
r=$(repo rm3b "$CFG")
line 120000 o1 > "$T/o.jsonl"
stop_run "$r" o "$T/o.jsonl" >/dev/null
ok "$(rm_state "$r" o '{status, rotate, hasAt: has("rotateAt")}')" '{"status":"requested","rotate":false,"hasAt":false}' "C3 an ordinary request has no rotateAt"
handoff "$(sdir "$r")/o.md" o1
line 121000 o2 >> "$T/o.jsonl"
stop_run "$r" o "$T/o.jsonl" >/dev/null
ok "$(rm_state "$r" o '{status, rotate, hasAt: has("rotateAt")}')" '{"status":"handed-off","rotate":false,"hasAt":false}' "C3 nor has its handed-off state"

# C4: unrotate before the Stop.
r=$(repo rm4 "$CFG"); d=$(sdir "$r")
cli force "$r" a rotate
ok "$(cli unrotate "$r" a; echo "rc=$?")" "rc=0" "C4 unrotate exits 0"
ok "$([[ -f "$d/a.force" ]] && echo there || echo gone)" "gone" "C4 it removes a pending rotate marker"
ok "$([[ -f "$d/a.unrotate" ]] && echo there || echo gone)" "there" "C4 and writes the unrotate marker"
: > "$T/a4.jsonl"; line 30000 u1 >> "$T/a4.jsonl"
ok "$(stop_run "$r" a "$T/a4.jsonl")" "" "C4 the Stop asks nothing"
ok "$([[ -f "$d/a.unrotate" ]] && echo there || echo gone)" "gone" "C4 and removes the marker"
ok "$(rm_state "$r" a .)" "none" "C4 and leaves no state"
cli force "$r" b
cli unrotate "$r" b
ok "$([[ -f "$d/b.force" ]] && echo there || echo gone)" "there" "C4 a plain force marker is left alone"

# C5: unrotate on a requested rotate cycle under the threshold.
r=$(repo rm5 "$CFG"); d=$(sdir "$r")
rm_request "$r" a
cli unrotate "$r" a
out=$(rm_turn "$r" a 31000)
ok "$(jq -s length <<<"$out")" "1" "C5 one JSON object"
ok "$(jq -r .systemMessage <<<"$out")" "contextflow: the restart was called off, so the handoff request is withdrawn." "C5 the called-off note"
ok "$(rm_state "$r" a .)" "none" "C5 the state is removed"

# C6: unrotate on a handed-off rotate cycle.
r=$(repo rm6 "$CFG"); d=$(sdir "$r")
rm_request "$r" a
rm_pass "$r" a 31000 >/dev/null
cli unrotate "$r" a
out=$(rm_turn "$r" a 32000)
ok "$([[ -f "$d/a.ok" ]] && echo ok || echo none)$([[ -f "$d/a.retired" ]] && echo retired)" "noneretired" "C6 under the threshold the .ok marker is retired"
ok "$(rm_state "$r" a .)" "none" "C6 and the state is removed"
ok "$(jq -s length <<<"$out")" "1" "C6 with one note"
r=$(repo rm6b "$CFG"); d=$(sdir "$r")
: > "$T/b.jsonl"; cli force "$r" b rotate; rm_turn "$r" b 90000 >/dev/null
rm_pass "$r" b 91000 >/dev/null
cli unrotate "$r" b
out=$(rm_turn "$r" b 100500)
ok "$out" "" "C6 over the threshold the handoff stands and nothing is printed"
ok "$(rm_state "$r" b "$RMSTATE")" '{"status":"handed-off","rotate":false,"hasAt":false}' "C6 handed-off, rotate false, no rotateAt"
ok "$([[ -f "$d/b.ok" ]] && echo ok)" "ok" "C6 the .ok marker stays"

# C7: unrotate during a cooldown.
r=$(repo rm7 "$RMCFG")
rm_cooldown "$r" a
cli unrotate "$r" a
out=$(rm_turn "$r" a 40000)
ok "$(rm_state "$r" a '{status, rotate, cooldown}')" '{"status":"cooldown","rotate":false,"cooldown":2}' "C7 the state stays cooldown with rotate false"
out+=$(rm_turn "$r" a 40000)$(rm_turn "$r" a 40000)$(rm_turn "$r" a 40000)
ok "$out" "" "C7 the cooldown ends under the threshold without a request"
ok "$(rm_state "$r" a .)" "none" "C7 and leaves no state"

# C8: force rotate after unrotate removes the unrotate marker.
r=$(repo rm8 "$CFG"); d=$(sdir "$r")
cli unrotate "$r" a
cli force "$r" a rotate
ok "$([[ -f "$d/a.unrotate" ]] && echo there || echo gone)" "gone" "C8 force rotate removes the unrotate marker"
: > "$T/a8.jsonl"; line 30000 v1 >> "$T/a8.jsonl"
has "$(stop_run "$r" a "$T/a8.jsonl")" "session manager requested a restart" "C8 the Stop asks for the rotate handoff"
ok "$(rm_state "$r" a "$RMSTATE")" '{"status":"requested","rotate":true,"hasAt":true}' "C8 requested, rotate"
cli unrotate "$r" b
cli force "$r" b
ok "$([[ -f "$d/b.unrotate" ]] && echo there || echo gone)" "there" "C8 a plain force leaves the unrotate marker"

# C9: expiry over the threshold.
r=$(repo rm9 "$CFG"); d=$(sdir "$r")
: > "$T/a.jsonl"; cli force "$r" a rotate; rm_turn "$r" a 90000 >/dev/null
rm_pass "$r" a 91000 >/dev/null
rm_age "$r" a 61
out=$(rm_turn "$r" a 100500)
ok "$out" "" "C9 an expired handed-off mark over the threshold prints nothing"
ok "$(rm_state "$r" a "$RMSTATE")" '{"status":"handed-off","rotate":false,"hasAt":false}' "C9 the handoff stands, rotate false, no rotateAt"
ok "$([[ -f "$d/a.ok" ]] && echo ok)" "ok" "C9 and keeps its .ok marker"
r=$(repo rm9b "$CFG"); d=$(sdir "$r")
: > "$T/b.jsonl"; cli force "$r" b rotate; rm_turn "$r" b 90000 >/dev/null
handoff "$d/b.md" "$(cli state "$r" b | jq -r .turn)" "" "Next steps"
rm_age "$r" b 61
out=$(rm_turn "$r" b 100500)
ok "$(jq -s length <<<"$out")" "1" "C9 a requested cycle over the threshold: its check runs, one JSON object"
has "$out" "Handoff check failed" "C9 and it is the check's result"
ok "$(rm_state "$r" b "$RMSTATE")" '{"status":"requested","rotate":false,"hasAt":false}' "C9 the cycle goes on as an ordinary one"

# C10: a state from an older version has no rotateAt.
r=$(repo rm10 "$CFG")
rm_request "$r" a
rm_setat "$r" a null
rm_turn "$r" a 31000 >/dev/null
ok "$(rm_state "$r" a '{status, rotate, whole: (.rotateAt | type == "number")}')" '{"status":"requested","rotate":true,"whole":true}' "C10 a requested mark without rotateAt gets one and is kept"
rm_pass "$r" a 32000 >/dev/null
rm_setat "$r" a null
rm_turn "$r" a 33000 >/dev/null
ok "$(rm_state "$r" a '{status, rotate, whole: (.rotateAt | type == "number")}')" '{"status":"handed-off","rotate":true,"whole":true}' "C10 so does a handed-off one"

# C11: a second rotate marker starts the time again.
r=$(repo rm11 "$RMCFG")
rm_cooldown "$r" a
rm_age "$r" a 61
cli force "$r" a rotate
before=$(date +%s)
has "$(rm_turn "$r" a 40000)" "session manager requested a restart" "C11 an expired-looking mark is asked for again by a second marker"
at=$(rm_state "$r" a .rotateAt)
ok "$([[ "$at" =~ ^[0-9]+$ ]] && (( at >= before )) && echo new)" "new" "C11 rotateAt is the new time"
ok "$(rm_state "$r" a '{status, rotate}')" '{"status":"requested","rotate":true}' "C11 requested, rotate"

# C12: the first-turn guard keeps a fresh conversation's mark.
r=$(repo rm12 "$RMCFG"); d=$(sdir "$r")
mkdir -p "$d"; echo '{"turns":0}' > "$d/fresh-a.json"
: > "$T/a.jsonl"; cli force "$r" a rotate; rm_turn "$r" a 20000 >/dev/null
handoff "$d/a.md" "$(cli state "$r" a | jq -r .turn)" "" "Next steps"
rm_turn "$r" a 21000 >/dev/null
rm_turn "$r" a 22000 >/dev/null
ok "$(rm_state "$r" a '{status, rotate}')" '{"status":"cooldown","rotate":true}' "C12 a fresh conversation's rotate cycle that fails twice cools down"
printf '%s\n' '{"perModel":{"claude-opus-5":{"tokens":100000}},"minTurnsBetweenClears":50}' > "$r/.contextflow.json"
rm_turn "$r" a 23000 >/dev/null
rm_turn "$r" a 24000 >/dev/null
has "$(rm_turn "$r" a 25000)" "session manager requested a restart" "C12 the Stop that ends the cooldown asks for the rotate handoff"
ok "$(rm_state "$r" a '{status, rotate}')" '{"status":"requested","rotate":true}' "C12 requested, rotate"

# C13: the setting, and a zero.
r=$(repo rm13 '{"perModel":{"claude-opus-5":{"tokens":100000}},"rotateMaxAgeMinutes":5}'); d=$(sdir "$r")
rm_request "$r" a
rm_age "$r" a 4
rm_turn "$r" a 31000 >/dev/null
ok "$(rm_state "$r" a .status)" '"requested"' "C13 a 4-minute mark is kept at a limit of 5"
rm_age "$r" a 6
out=$(rm_turn "$r" a 32000)
has "$(jq -r .systemMessage <<<"$out")" "the restart request is 6 minutes old (the limit is 5), so the handoff request is withdrawn." "C13 a 6-minute mark is dropped, and the note says so"
ok "$(rm_state "$r" a .)" "none" "C13 and the state is removed"
r=$(repo rm13b '{"perModel":{"claude-opus-5":{"tokens":100000}},"rotateMaxAgeMinutes":0}'); d=$(sdir "$r")
rm_request "$r" a
rm_age "$r" a 59
rm_turn "$r" a 31000 >/dev/null
ok "$(rm_state "$r" a .status)" '"requested"' "C13 a limit of 0 uses 60: a 59-minute mark is kept"
has "$(cat "$d/hook.log" 2>/dev/null)" "rotateMaxAgeMinutes is 0; using 60" "C13 and the 0 is logged"
rm_age "$r" a 61
rm_turn "$r" a 32000 >/dev/null
ok "$(rm_state "$r" a .)" "none" "C13 a 61-minute mark is dropped"

# C14: each drop writes its log line.
r=$(repo rm14 "$CFG"); d=$(sdir "$r")
rm_request "$r" a
rm_age "$r" a 61
rm_turn "$r" a 31000 >/dev/null
has "$(cat "$d/hook.log" 2>/dev/null)" "stop a: rotate mark dropped: expired after 61 minutes" "C14 an expiry is logged with its age"
rm_request "$r" b
cli unrotate "$r" b
rm_turn "$r" b 31000 >/dev/null
has "$(cat "$d/hook.log" 2>/dev/null)" "stop b: rotate mark dropped: called off" "C14 a call-off is logged"

# C15: both markers present.
r=$(repo rm15 "$CFG"); d=$(sdir "$r")
mkdir -p "$d"; printf rotate > "$d/a.force"; : > "$d/a.unrotate"
: > "$T/a15.jsonl"; line 30000 w1 >> "$T/a15.jsonl"
ok "$(stop_run "$r" a "$T/a15.jsonl")" "" "C15 both markers: nothing is asked under the threshold"
ok "$([[ -f "$d/a.force" || -f "$d/a.unrotate" ]] && echo left || echo gone)" "gone" "C15 both markers are removed"
r=$(repo rm15b "$RMCFG"); d=$(sdir "$r")
rm_cooldown "$r" a
printf rotate > "$d/a.force"; : > "$d/a.unrotate"
rm_turn "$r" a 40000 >/dev/null
ok "$(rm_state "$r" a '{status, rotate}')" '{"status":"cooldown","rotate":false}' "C15 the rotate marker is removed unread and the mark is dropped"

# C16: a drop is written at once. The Stop that drops the mark runs on the turn the last Stop saw, so no later write
# in the Stop could save it; the state must already show it (cli.sh state never shows rotate: true after a drop).
r=$(repo rm16 "$CFG"); d=$(sdir "$r")
: > "$T/a.jsonl"; cli force "$r" a rotate; rm_turn "$r" a 90000 >/dev/null
rm_pass "$r" a 91000 >/dev/null
rm_turn "$r" a 100500 >/dev/null
rm_age "$r" a 61
out=$(stop_run "$r" a "$T/a.jsonl")
ok "$out" "" "C16 an expired handed-off mark, a second Stop on the same turn over the threshold: nothing is printed"
ok "$(rm_state "$r" a "$RMSTATE")" '{"status":"handed-off","rotate":false,"hasAt":false}' "C16 and the state shows rotate false, no rotateAt, without a new turn"
r=$(repo rm16b "$CFG"); d=$(sdir "$r")
: > "$T/b.jsonl"; cli force "$r" b rotate; rm_turn "$r" b 90000 >/dev/null
rm_pass "$r" b 91000 >/dev/null
rm_turn "$r" b 100500 >/dev/null
cli unrotate "$r" b
stop_run "$r" b "$T/b.jsonl" >/dev/null
ok "$(rm_state "$r" b "$RMSTATE")" '{"status":"handed-off","rotate":false,"hasAt":false}' "C16 a call-off is written at once too"

# C17: the same on the path that exits without a write: a Stop on a turn already seen, in a cooldown.
r=$(repo rm17 "$RMCFG"); d=$(sdir "$r")
rm_cooldown "$r" a
rm_age "$r" a 61
out=$(stop_run "$r" a "$T/a.jsonl")
ok "$out" "" "C17 an expired mark in a cooldown, a repeated Stop on the same turn: nothing is printed"
ok "$(rm_state "$r" a '{status, rotate, hasAt: has("rotateAt"), cooldown}')" '{"status":"cooldown","rotate":false,"hasAt":false,"cooldown":3}' "C17 the state shows rotate false, no rotateAt, and the count has not moved"
