#!/usr/bin/env bash
# The hard ceiling. cli.sh ceiling answers it (never at or below the threshold); cli.sh force writes the
# <sid>.force marker; the Stop hook then demands a handoff even where it retired one or is cooling down.

cli() { bash "$HOOKS/lib/cli.sh" "$@"; }
r=$(repo c1 "$CFG")
ok "$(cli ceiling claude-opus-5-5 "$r")" "300000" "cli ceiling defaults to 300000 tokens"
r2=$(repo c2 '{"perModel":{"claude-opus-5":{"tokens":100000}},"ceilingTokens":250000}')
ok "$(cli ceiling claude-opus-5-5 "$r2")" "250000" "cli ceiling reads ceilingTokens from the repo's settings"
ok "$(CONTEXTFLOW_CEILING_TOKENS=400000 cli ceiling claude-opus-5-5 "$r")" "400000" "CONTEXTFLOW_CEILING_TOKENS overrides it"
r0=$(repo c0)
ok "$(cli ceiling claude-opus-5-5 "$r0")" "300000" "the ceiling applies to Opus under the shipped defaults (threshold 200K)"
ok "$(cli ceiling "claude-haiku-5-1" "$r0")" "300000" "the ceiling applies to Haiku under the shipped defaults"
r3=$(repo c3 '{"perModel":{"claude-opus-5":{"tokens":100000}},"ceilingTokens":100000}')
out=$(cli ceiling claude-opus-5-5 "$r3"); rc=$?
ok "$out rc=$rc" "invalid 100000 100000 rc=1" "a ceiling at the threshold is refused, and the refusal names both numbers"
r4=$(repo c4 '{"perModel":{"claude-opus-5":{"tokens":100000}},"ceilingTokens":90000}')
out=$(cli ceiling claude-opus-5-5 "$r4"); rc=$?
ok "$out rc=$rc" "invalid 90000 100000 rc=1" "a ceiling below the threshold is refused, and the refusal names both numbers"
ok "$(CONTEXTFLOW_ENABLED=false cli ceiling claude-opus-5-5 "$r"; echo "rc=$?")" "rc=1" "no ceiling when contextflow is off"

# The hard limit, 1.5 x the ceiling unless hardCeilingTokens says otherwise; never at or below the ceiling.
ok "$(cli hard-ceiling claude-opus-5-5 "$r")" "450000" "cli hard-ceiling defaults to 1.5 x the ceiling"
r6=$(repo c6 '{"perModel":{"claude-opus-5":{"tokens":100000}},"ceilingTokens":250000,"hardCeilingTokens":500000}')
ok "$(cli hard-ceiling claude-opus-5-5 "$r6")" "500000" "cli hard-ceiling reads hardCeilingTokens from the repo's settings"
r7=$(repo c7 '{"perModel":{"claude-opus-5":{"tokens":100000}},"ceilingTokens":250000,"hardCeilingTokens":250000}')
ok "$(cli hard-ceiling claude-opus-5-5 "$r7"; echo "rc=$?")" "rc=1" "a hard limit at the ceiling is refused"

cli force "$r" sx
ok "$([[ -f "$(sdir "$r")/sx.force" ]] && echo there)" "there" "cli force writes <sid>.force in the state dir"

# A handoff retired by growth, then cooling down: silent without the marker, a request with it.
line 120000 a1 > "$T/c1.jsonl"
pass_cycle "$r" sf "$T/c1.jsonl" a1 >/dev/null
line 150000 a2 >> "$T/c1.jsonl"
stop_run "$r" sf "$T/c1.jsonl" >/dev/null
ok "$([[ -f "$(sdir "$r")/sf.retired" ]] && echo retired)" "retired" "growth past the handoff retires it"
line 160000 a3 >> "$T/c1.jsonl"
ok "$(stop_run "$r" sf "$T/c1.jsonl")" "" "without the marker, a cooling-down session is not asked"
cli force "$r" sf
line 170000 a4 >> "$T/c1.jsonl"
has "$(stop_run "$r" sf "$T/c1.jsonl")" '"decision":"block"' "with the marker, the handoff is demanded again"
ok "$([[ -f "$(sdir "$r")/sf.force" ]] && echo there || echo consumed)" "consumed" "the marker is consumed by the request"
ok "$(cli state "$r" sf | jq -r .status)" "requested" "the cycle is back at requested"

# A marker under the threshold changes nothing, and is dropped.
r5=$(repo c5 "$CFG")
line 50000 b1 > "$T/c5.jsonl"
cli force "$r5" sg
ok "$(stop_run "$r5" sg "$T/c5.jsonl")" "" "a marker under the threshold asks nothing"
ok "$([[ -f "$(sdir "$r5")/sg.force" ]] && echo there || echo consumed)" "consumed" "and is dropped"
