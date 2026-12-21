#!/usr/bin/env bash
# Ph1-AC1 and the measurement: what the Stop hook counts, and which line it reads.

r=$(repo m1 "$CFG")
{ line 50000 a1; line 60000 a2; } > "$T/m1.jsonl"
ok "$(stop_run "$r" s1 "$T/m1.jsonl")" "" "AC1 under the threshold the Stop hook is silent"

{ line 50000 b1; line 120000 b2; } > "$T/m2.jsonl"
out=$(stop_run "$r" s2 "$T/m2.jsonl")
has "$out" '"decision":"block"' "AC1 over the threshold it blocks"
has "$out" 'turn: b2' "measure reads the newest turn, not an older one"
has "$out" '120000 tokens' "measure counts input + cache creation + cache read"

{ line 120000 c1; side_line 1000 c2; } > "$T/m3.jsonl"
has "$(stop_run "$r" s3 "$T/m3.jsonl")" 'turn: c1' "a sidechain line does not mask the main context"

{ line 120000 d1; synthetic_line d2; } > "$T/m4.jsonl"
has "$(stop_run "$r" s4 "$T/m4.jsonl")" 'turn: d1' "a synthetic zero-usage line does not read as an empty context"

# The Stop hook can run before Claude Code writes the turn that just ended (seen live in 2 of 4 Stops).
# It waits for a turn newer than the one it measured last. The late line is written only after the hook has made its
# first read and found nothing newer: a sleep shim first on the hook's PATH marks that moment (the settle loop calls the
# external sleep only after an unsuccessful read), and the writer waits, bounded, for the mark. No race against the clock;
# CONTEXTFLOW_SETTLE_MS is only the bound on the hook's wait.
mkdir -p "$T/sleepshim"
real_sleep=$(command -v sleep)   # resolved before the shim directory is on PATH, so it cannot be the shim itself
printf '#!/bin/sh\n[ -e "$CF_SLEEP_MARK" ] || : > "$CF_SLEEP_MARK"\nexec %q "$@"\n' "$real_sleep" > "$T/sleepshim/sleep"
chmod +x "$T/sleepshim/sleep"
# late_write <mark> <file> <total> <id>: wait up to 30 s for <mark>, then append the line.
late_write() { local i; for (( i = 0; i < 300; i++ )); do [[ -e "$1" ]] && break; command sleep 0.1; done; line "$3" "$4" >> "$2"; }
hooklog() { echo "hook.log: $(cat "$(sdir "$r")/hook.log" 2>/dev/null)"; }

line 50000 e1 > "$T/m5.jsonl"
stop_run "$r" s5 "$T/m5.jsonl" >/dev/null
rm -f "$T/mark5"
late_write "$T/mark5" "$T/m5.jsonl" 120000 e2 &
out=$(CF_SLEEP_MARK="$T/mark5" PATH="$T/sleepshim:$PATH" CONTEXTFLOW_SETTLE_MS=4000 stop_run "$r" s5 "$T/m5.jsonl")
wait
has "$out" 'turn: e2' "a turn written after the hook's first unsuccessful read is still measured; $(hooklog)"

: > "$T/m6.jsonl"
rm -f "$T/mark6"
late_write "$T/mark6" "$T/m6.jsonl" 120000 f1 &
out=$(CF_SLEEP_MARK="$T/mark6" PATH="$T/sleepshim:$PATH" CONTEXTFLOW_SETTLE_MS=4000 stop_run "$r" s6 "$T/m6.jsonl")
wait
has "$out" 'turn: f1' "a first turn not yet written at the hook's first read is still measured; $(hooklog)"

# When no newer turn comes, the wait ends on the clock, the hook acts on what it has, and the miss is logged.
line 120000 h1 > "$T/m8.jsonl"
printf 'h1\n' > "$(sdir "$r")/seen-s8"
start=$(date +%s)
out=$(jq -nc --arg t "$T/m8.jsonl" --arg c "$r" '{session_id:"s8", transcript_path:$t, cwd:$c}' \
  | CONTEXTFLOW_SETTLE_MS=600 timeout 10 "$BASH_BIN" "$HOOKS/stop.sh")
has "$out" 'turn: h1' "after a settle timeout the hook still acts on the newest turn it has"
ok "$(( $(date +%s) - start < 6 ))" "1" "the settle wait ends on the clock"
has "$(cat "$(sdir "$r")/hook.log" 2>/dev/null)" 'no turn newer than h1' "a settle timeout is written to hook.log"

r=$(repo m2)
line 120000 g1 claude-sonnet-5-5 > "$T/m7.jsonl"
out=$(stop_run "$r" s7 "$T/m7.jsonl")
has "$out" '"decision":"block"' "an unknown model uses the 200K default (threshold 80K)"
has "$out" 'not in windowByModel' "AC4 an unknown model says so in the request"
has "$out" 'directory already exists' "the request says the handoff directory exists"
