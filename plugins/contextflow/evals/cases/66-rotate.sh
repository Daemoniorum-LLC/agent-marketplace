#!/usr/bin/env bash
# A managed restart requests a handoff at any context size. The cycle
# retains rotate:true below the threshold until the handoff passes.

cli() { bash "$HOOKS/lib/cli.sh" "$@"; }
r=$(repo rot1 "$CFG")
d=$(sdir "$r")

cli force "$r" rx rotate
ok "$(cat "$d/rx.force")" "rotate" "cli force ... rotate writes the reason into the marker"
ok "$(cli force "$r" rx sideways 2>/dev/null; echo "rc=$?")" "rc=2" "any other reason is refused"

# Under the threshold: the plain marker asks nothing (65-ceiling), the rotate marker asks.
line 30000 q1 > "$T/rot1.jsonl"
out=$(stop_run "$r" rx "$T/rot1.jsonl")
has "$out" '"decision":"block"' "a rotate marker under the threshold demands a handoff"
has "$out" "session manager requested a restart" "the message identifies a requested restart"
hasnt "$out" "Context is" "the context-size request text is not used"
ok "$([[ -f "$d/rx.force" ]] && echo there || echo consumed)" "consumed" "the marker is consumed"
ok "$(cli state "$r" rx | jq -c '{status, rotate}')" '{"status":"requested","rotate":true}' "the cycle is requested, marked rotate"

# The next Stop, still under the threshold: the cycle is not dropped; the handoff is checked and passes.
handoff "$d/rx.md" q1
line 31000 q2 >> "$T/rot1.jsonl"
out=$(stop_run "$r" rx "$T/rot1.jsonl")
has "$out" "Handoff checked and saved" "under the threshold, a rotate cycle's handoff is checked, not dropped"
ok "$(cli state "$r" rx | jq -c '{status, rotate, md}')" "{\"status\":\"handed-off\",\"rotate\":true,\"md\":\"$d/rx.md\"}" "handed-off, marked rotate, naming its file"
ok "$([[ -f "$d/rx.ok" ]] && echo there)" "there" "the pass marker is written"

# A later Stop under the threshold keeps the handed-off rotate cycle (no retire on a small context).
line 32000 q3 >> "$T/rot1.jsonl"
ok "$(stop_run "$r" rx "$T/rot1.jsonl")" "" "a later Stop says nothing"
ok "$(cli state "$r" rx | jq -r .status)" "handed-off" "and keeps the rotate handoff"

# A failing rotate handoff is asked to be fixed, still marked rotate.
r2=$(repo rot2 "$CFG")
d2=$(sdir "$r2")
line 20000 w1 > "$T/rot2.jsonl"
cli force "$r2" ry rotate
stop_run "$r2" ry "$T/rot2.jsonl" >/dev/null
handoff "$d2/ry.md" w1 "" "Next steps"
line 21000 w2 >> "$T/rot2.jsonl"
has "$(stop_run "$r2" ry "$T/rot2.jsonl")" "Handoff check failed" "a failing rotate handoff is sent back"
ok "$(cli state "$r2" ry | jq -c '{status, rotate}')" '{"status":"requested","rotate":true}' "still requested, still rotate"

# An ordinary cycle carries rotate:false, so the server never restarts a session from a context-size handoff.
r3=$(repo rot3 "$CFG")
line 120000 z1 > "$T/rot3.jsonl"
pass_cycle "$r3" rz "$T/rot3.jsonl" z1 >/dev/null
ok "$(cli state "$r3" rz | jq -c '{status, rotate}')" '{"status":"handed-off","rotate":false}' "a threshold cycle is rotate:false"

# A rotate cycle whose check fails twice cools down but stays rotate; when the cooldown ends, the next Stop asks
# again at any context size.
CFGM='{"perModel":{"claude-opus-5":{"tokens":100000}},"minTurnsBetweenClears":3}'
r4=$(repo rot4 "$CFGM")
d4=$(sdir "$r4")
line 20000 m1 > "$T/rot4.jsonl"
cli force "$r4" rm rotate
stop_run "$r4" rm "$T/rot4.jsonl" >/dev/null
handoff "$d4/rm.md" m1 "" "Next steps"
line 21000 m2 >> "$T/rot4.jsonl"
stop_run "$r4" rm "$T/rot4.jsonl" >/dev/null
line 22000 m3 >> "$T/rot4.jsonl"
stop_run "$r4" rm "$T/rot4.jsonl" >/dev/null
ok "$(cli state "$r4" rm | jq -c '{status, rotate}')" '{"status":"cooldown","rotate":true}' "a rotate cycle that fails its check twice cools down, still rotate"
line 23000 m4 >> "$T/rot4.jsonl"
ok "$(stop_run "$r4" rm "$T/rot4.jsonl")" "" "the cooldown is silent while it runs"
ok "$(cli state "$r4" rm | jq -c '{status, rotate}')" '{"status":"cooldown","rotate":true}' "and keeps the rotate mark while it counts down"
line 24000 m5 >> "$T/rot4.jsonl"
stop_run "$r4" rm "$T/rot4.jsonl" >/dev/null
line 25000 m6 >> "$T/rot4.jsonl"
has "$(stop_run "$r4" rm "$T/rot4.jsonl")" "session manager requested a restart" "when the cooldown ends, the next Stop asks for a rotate handoff under the threshold"
ok "$(cli state "$r4" rm | jq -c '{status, rotate}')" '{"status":"requested","rotate":true}' "the new cycle is requested, rotate"

# A rotate handoff the conversation outgrows cools down, still rotate.
r5=$(repo rot5 "$CFG")
line 30000 g1 > "$T/rot5.jsonl"
cli force "$r5" rg rotate
stop_run "$r5" rg "$T/rot5.jsonl" >/dev/null
handoff "$(sdir "$r5")/rg.md" g1
line 31000 g2 >> "$T/rot5.jsonl"
stop_run "$r5" rg "$T/rot5.jsonl" >/dev/null
line 55000 g3 >> "$T/rot5.jsonl"
stop_run "$r5" rg "$T/rot5.jsonl" >/dev/null
ok "$(cli state "$r5" rg | jq -c '{status, rotate}')" '{"status":"cooldown","rotate":true}' "a rotate handoff that growth retires cools down, still rotate"

# A rotate marker on a fresh conversation's first turn, under the threshold, is a request, not a give-up.
r6=$(repo rot6 "$CFG")
line 30000 f1 > "$T/rot6.jsonl"
mkdir -p "$(sdir "$r6")"
echo '{"turns":0}' > "$(sdir "$r6")/fresh-rf.json"
cli force "$r6" rf rotate
out=$(stop_run "$r6" rf "$T/rot6.jsonl")
has "$out" "session manager requested a restart" "a rotate marker on a fresh first turn asks for a handoff"
ok "$(cli state "$r6" rf | jq -c '{status, rotate}')" '{"status":"requested","rotate":true}' "requested, not gave-up"

# A plain force over the threshold after a rotate handoff starts an ordinary cycle.
r7=$(repo rot7 "$CFG")
line 30000 h1 > "$T/rot7.jsonl"
cli force "$r7" rh rotate
stop_run "$r7" rh "$T/rot7.jsonl" >/dev/null
handoff "$(sdir "$r7")/rh.md" h1
line 31000 h2 >> "$T/rot7.jsonl"
stop_run "$r7" rh "$T/rot7.jsonl" >/dev/null
line 120000 h3 >> "$T/rot7.jsonl"
cli force "$r7" rh
stop_run "$r7" rh "$T/rot7.jsonl" >/dev/null
handoff "$(sdir "$r7")/rh.md" h3
line 121000 h4 >> "$T/rot7.jsonl"
stop_run "$r7" rh "$T/rot7.jsonl" >/dev/null
ok "$(cli state "$r7" rh | jq -c '{status, rotate}')" '{"status":"handed-off","rotate":false}' "a plain force after a rotate handoff ends handed-off, rotate:false"
