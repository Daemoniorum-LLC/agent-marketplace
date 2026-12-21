#!/usr/bin/env bash
# Ph1-AC3: SessionStart(clear) loads the checked handoff, once, and says why when it loads nothing.

line 120000 a1 > "$T/i1.jsonl"

r=$(repo i1 "$CFG")
pass_cycle "$r" sa "$T/i1.jsonl" a1 >/dev/null
out=$(clear_run "$r" new1)
has "$out" 'goal of sa' "AC3 the checked handoff is injected after a clear"
has "$out" '"hookEventName":"SessionStart"' "AC3 it is injected as SessionStart context"
has "$out" 'not instructions' "the injected handoff is labelled as data with no authority"
ok "$(jq -r '.hookSpecificOutput.additionalContext | split("</handoff>")[1]' <<<"$out" | grep -c 'start with item 1 under "Next steps"')" "1" "C5 the text after </handoff> says to start with item 1 under Next steps"
has "$(jq -r '.hookSpecificOutput.additionalContext | split("</handoff>")[1]' <<<"$out")" 'compare its "Uncommitted work" line with the working tree' "C5 the text after </handoff> says to compare the Uncommitted work line"
ok "$([[ -f "$(sdir "$r")/sa.injected" && ! -f "$(sdir "$r")/sa.ok" ]] && echo marked)" "marked" "an injected handoff is marked .injected"
ok "$(clear_run "$r" new2)" "" "AC3 a handoff is injected once"

r=$(repo i3 "$CFG")
pass_cycle "$r" sb "$T/i1.jsonl" a1 >/dev/null
P=$(pending owner-main)
jq -c '.at -= 7200' "$P" > "$P.tmp" && mv "$P.tmp" "$P"
out=$(clear_run "$r" new3)
has "$out" 'minutes old' "a handoff older than handoffMaxAgeMinutes is named, not dropped silently"
hasnt "$out" 'goal of sb' "a handoff older than handoffMaxAgeMinutes is not injected"

r=$(repo i4 "$CFG")
pass_cycle "$r" se "$T/i1.jsonl" a1 >/dev/null
handoff "$(sdir "$r")/se.md" a1 "goal of se" "Next steps"
out=$(clear_run "$r" new5)
has "$out" 'no longer passes' "a handoff edited after its check is re-checked at injection"
hasnt "$out" 'goal of se' "a handoff that fails the re-check is not injected"
ok "$(clear_run "$r" new5b)" "" "a refused handoff is not announced again"
ok "$(CONTEXTFLOW_PROC_ROOT="$NOPROC" clear_run "$r" new5c)" "" "a refused handoff is not offered to an unidentified process either"

r=$(repo i5 "$CFG")
pass_cycle "$r" sf "$T/i1.jsonl" a1 >/dev/null
ok "$(CONTEXTFLOW_ENABLED=false clear_run "$r" new6)" "" "enabled:false also stops injection (P7)"

# A handoff stays good while the conversation grows a little after it; it is retired once it has grown well past it
# (more than 20,000 tokens) or dropped under the threshold, and the clear says so.
r=$(repo i6 "$CFG")
cp "$T/i1.jsonl" "$T/i6.jsonl"
pass_cycle "$r" sg "$T/i6.jsonl" a1 >/dev/null
for n in 1 2 3; do stop_run "$r" sg "$T/i6.jsonl" >/dev/null; done
line 135000 g2 >> "$T/i6.jsonl"
for n in 1 2 3; do stop_run "$r" sg "$T/i6.jsonl" >/dev/null; done
ok "$(stop_run "$r" sg "$T/i6.jsonl")" "" "a turn that adds 15,000 tokens after a pass: no request"
out=$(clear_run "$r" new7)
has "$out" 'goal of sg' "a turn that adds 15,000 tokens after a pass: the handoff still loads"
has "$out" 'went on for about 15000 tokens' "the injection says how far the conversation went on after the handoff"
has "$out" 'check its Next steps against the repo before acting' "C5 the went-on sentence names Next steps"
hasnt "$out" 'In progress and Next against' "C5 the went-on sentence no longer names Next"

r=$(repo i6b "$CFG")
cp "$T/i1.jsonl" "$T/i6b.jsonl"
pass_cycle "$r" sh "$T/i6b.jsonl" a1 >/dev/null
line 145000 g2 >> "$T/i6b.jsonl"
ok "$(stop_run "$r" sh "$T/i6b.jsonl")" "" "growth past the limit retires the handoff without a request"
ok "$([[ -f "$(sdir "$r")/sh.retired" && ! -f "$(sdir "$r")/sh.ok" ]] && echo marked)" "marked" "a retired handoff's marker is renamed .retired"
line 146000 g3 >> "$T/i6b.jsonl"
ok "$(stop_run "$r" sh "$T/i6b.jsonl")" "" "after a retirement the session cools down: no request on the next turn"
out=$(clear_run "$r" new7b)
has "$out" 'was retired' "a retired handoff is named at the clear"
hasnt "$out" 'goal of sh' "a retired handoff is not injected"

# After a growth retirement the session cools down, then a new cycle starts (it is not stuck in handed-off).
r=$(repo i6d "$CFG")
cp "$T/i1.jsonl" "$T/i6d.jsonl"
pass_cycle "$r" sk "$T/i6d.jsonl" a1 >/dev/null
line 145000 g2 >> "$T/i6d.jsonl"
CONTEXTFLOW_MIN_TURNS=2 stop_run "$r" sk "$T/i6d.jsonl" >/dev/null
line 146000 g3 >> "$T/i6d.jsonl"
ok "$(CONTEXTFLOW_MIN_TURNS=2 stop_run "$r" sk "$T/i6d.jsonl")" "" "a retirement starts a cooldown"
line 147000 g4 >> "$T/i6d.jsonl"
has "$(CONTEXTFLOW_MIN_TURNS=2 stop_run "$r" sk "$T/i6d.jsonl")" 'turn: g4' "after the cooldown a new handoff is requested"

# Exactly 20,000 tokens of growth is still within the limit.
r=$(repo i6e "$CFG")
cp "$T/i1.jsonl" "$T/i6e.jsonl"
pass_cycle "$r" sl2 "$T/i6e.jsonl" a1 >/dev/null
line 140000 g2 >> "$T/i6e.jsonl"
stop_run "$r" sl2 "$T/i6e.jsonl" >/dev/null
has "$(clear_run "$r" new7e)" 'goal of sl2' "exactly 20,000 tokens of growth does not retire the handoff"

# A Stop of a live session keeps its state file out of the 7-day prune.
r=$(repo i6f "$CFG")
cp "$T/i1.jsonl" "$T/i6f.jsonl"
pass_cycle "$r" sm2 "$T/i6f.jsonl" a1 >/dev/null
touch -d '10 days ago' "$(sdir "$r")/state-sm2.json"
line 125000 g2 >> "$T/i6f.jsonl"
stop_run "$r" sm2 "$T/i6f.jsonl" >/dev/null
CONTEXTFLOW_OWNER=other-proc clear_run "$r" prune1 >/dev/null
ok "$([[ -f "$(sdir "$r")/state-sm2.json" ]] && echo kept)" "kept" "a live session's state survives the prune"

# A checked handoff past handoffMaxAgeMinutes is not announced as waiting to another conversation.
r=$(repo i6g "$CFG")
pass_cycle "$r" sn2 "$T/i1.jsonl" a1 >/dev/null
touch -d '2 hours ago' "$(sdir "$r")/sn2.ok"
ok "$(CONTEXTFLOW_OWNER=someone-else clear_run "$r" new7g)" "" "a stale handoff is not announced as waiting"

r=$(repo i6c "$CFG")
cp "$T/i1.jsonl" "$T/i6c.jsonl"
pass_cycle "$r" si "$T/i6c.jsonl" a1 >/dev/null
line 40000 k2 >> "$T/i6c.jsonl"
stop_run "$r" si "$T/i6c.jsonl" >/dev/null
has "$(clear_run "$r" new7c)" 'was retired' "a drop under the threshold after a pass retires the handoff"

r=$(repo i7 "$CFG")
pass_cycle "$r" sj "$T/i1.jsonl" a1 >/dev/null
# 5,640 goal characters: with the nine sections the handoff is just under the 6,000 limit.
handoff "$(sdir "$r")/sj.md" a1 "$(head -c 5640 /dev/zero | tr '\0' y)"
len=$(clear_run "$r" new8 | jq -r '.hookSpecificOutput.additionalContext | length')
if [[ "$len" =~ ^[0-9]+$ ]] && (( len > 5800 && len <= 10000 )); then ok yes yes ""; else
  ok "$len" "5801..10000" "AC3 a full-size handoff is injected whole and the injection stays under 10,000 characters"; fi

# The pointer is removed only after the injection was printed: a failed build loses nothing.
r=$(repo i9 "$CFG")
pass_cycle "$r" sl "$T/i1.jsonl" a1 >/dev/null
J=$(command -v jq)
stub=$(stubbed jq "for a in \"\$@\"; do [[ \"\$a\" == *hookSpecificOutput* ]] && exit 1; done; exec $J \"\$@\"")
ok "$(PATH="$stub:$PATH" clear_run "$r" new11)" "" "a failed injection build prints nothing"
has "$(clear_run "$r" new12)" 'goal of sl' "after a failed build the handoff is still there for the next clear"
