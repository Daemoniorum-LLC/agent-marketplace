#!/usr/bin/env bash
# Ph1-AC4 and P7: where settings come from, that the opt-out holds, and what is logged.

thr() { ( . "$HOOKS/lib/config.sh"; cf_load_config "$1"; cf_threshold "$2" ); }
U="$HOME/.claude/contextflow.json"

r=$(repo k0)
ok "$(thr "$r" claude-opus-5-5)" "200000 1000000 known" "AC4 Opus has a 1M window and a 200K threshold by default (a 0.40 share would be 400K, past the ceiling)"
ok "$(thr "$r" "claude-opus-5-5[1m]")" "200000 1000000 known" "the [1m] suffix on a model id still finds the Opus entry"
ok "$(thr "$r" claude-haiku-5-1)" "200000 1000000 known" "AC4 Haiku has a 1M window and a 200K threshold by default"
ok "$(thr "$r" claude-sonnet-5-5)" "120000 200000 unknown" "AC4 an unknown model uses 200K, and the threshold floor (C8)"

# Share precedence is tested on a model with no perModel default (a per-model figure beats any share, below).
echo '{"share":0.15,"windowByModel":{"claude-zed":1000000}}' > "$U"
ok "$(thr "$r" claude-zed-1)" "150000 1000000 known" "AC4 the user file beats the defaults"
r=$(repo k1 '{"share":0.2}')
ok "$(thr "$r" claude-zed-1)" "200000 1000000 known" "AC4 the repo file beats the user file"
ok "$(CONTEXTFLOW_SHARE=0.3 thr "$r" claude-zed-1)" "300000 1000000 known" "AC4 the environment beats the repo file"
r=$(repo k2 '{"perModel":{"claude-opus-5":{"tokens":50000}}}')
ok "$(CONTEXTFLOW_SHARE=0.3 thr "$r" claude-opus-5-5)" "50000 1000000 known" "AC4 per-model tokens beat any share and the floor"
r=$(repo k3 '{"windowByModel":{"claude-zed":300000,"claude-zed-5":1000000}}')
ok "$(thr "$r" claude-zed-5-5)" "150000 1000000 known" "AC4 the longest model prefix wins"
r=$(repo k3b '{"share":0.05}')
ok "$(thr "$r" claude-zed-1)" "120000 1000000 known" "a share-based threshold never goes below minThresholdTokens"
rm -f "$U"

# The opt-out: a valid enabled:false stops the Stop hook, from the environment or any settings file, and a repo file
# cannot switch the plugin back on against a user's opt-out.
line 500000 z1 > "$T/k4.jsonl"
r=$(repo k4a "$CFG")
ok "$(CONTEXTFLOW_ENABLED=false stop_run "$r" ka "$T/k4.jsonl")" "" "P7 CONTEXTFLOW_ENABLED=false stops the Stop hook"
r=$(repo k4b '{"enabled":false}')
ok "$(stop_run "$r" kb "$T/k4.jsonl")" "" "P7 a repo enabled:false stops the Stop hook"
echo '{"enabled":false}' > "$U"
r=$(repo k4c '{"enabled":true,"perModel":{"claude-opus-5":{"tokens":100000}}}')
ok "$(stop_run "$r" kc "$T/k4.jsonl")" "" "P7 a repo enabled:true does not override a user opt-out"
rm -f "$U"

# A settings file that is not a readable JSON object may be the one holding an opt-out: contextflow turns off.
r=$(repo k4 '[]')
ok "$(stop_run "$r" kz "$T/k4.jsonl")" "" "P7 a non-object repo file turns contextflow off"
has "$(cat "$(sdir "$r")/hook.log" 2>/dev/null)" 'is not a readable JSON object' "a non-object settings file is logged"
echo '{"enabled": false,}' > "$U"
r=$(repo k5 "$CFG")
ok "$(stop_run "$r" kx "$T/k4.jsonl")" "" "P7 a user opt-out in a file with a syntax error still holds"
has "$(cat "$(sdir "$r")/hook.log" 2>/dev/null)" 'contextflow.json is not a readable' "an unreadable user file is logged"
rm -f "$U"

r=$(repo k6 '{"perModel":{"claude-opus-5":{"tokens":"x"}}}')
ok "$(stop_run "$r" ky "$T/k4.jsonl")" "" "a wrong-typed setting lets the stop through"
has "$(cat "$(sdir "$r")/hook.log" 2>/dev/null)" 'no threshold' "a wrong-typed setting is written to hook.log"
head -c 70000 /dev/zero | tr '\0' 'z' > "$(sdir "$r")/hook.log"
stop_run "$r" ky "$T/k4.jsonl" >/dev/null
ok "$(( $(wc -c < "$(sdir "$r")/hook.log") < 65536 ))" "1" "hook.log is trimmed past 64 KB"

# Without jq the hooks cannot read their input: both say so in ~/.claude/contextflow/hook.log.
nojq="$T/nojq"
mkdir -p "$nojq"
for b in dirname date mkdir cat tail wc mv tr cut; do p=$(command -v "$b") && [[ "$p" == /* ]] && ln -sf "$p" "$nojq/$b"; done
echo '{}' | PATH="$nojq" "$BASH_BIN" "$HOOKS/stop.sh"
echo '{}' | PATH="$nojq" "$BASH_BIN" "$HOOKS/session-clear.sh"
log=$(cat "$HOME/.claude/contextflow/hook.log" 2>/dev/null)
has "$log" 'stop: jq not found' "a missing jq is logged by the Stop hook"
has "$log" 'clear: jq not found' "a missing jq is logged by the clear hook"
