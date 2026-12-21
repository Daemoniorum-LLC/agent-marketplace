#!/usr/bin/env bash
# Crash cases G1 to G3, G6 to G9 for both general-gates guards, and the launcher cases G8b and G8c (TAP). Each case
# runs twice (see crash-lib.sh): the guarded command is refused with the cause named, and ls goes ahead.
set -uo pipefail
PLUG=general-gates
. "$(dirname "${BASH_SOURCE[0]}")/crash-lib.sh"
TG='tmux kill-server'; PG='curl -X POST -d @/tmp/body.json http://x.test/'
declare -A GUARDED=([tmux-destructive-gate.sh]="$TG" [payload-provenance-gate.sh]="$PG")
GUARDS=(tmux-destructive-gate.sh payload-provenance-gate.sh)

for g in "${GUARDS[@]}"; do
  both "G1 $g input is not JSON" "$ROOT/plugins/$PLUG" "$g" "this is not json: ${GUARDED[$g]}" "this is not json: ls" "not JSON"
done
mkbin nojq jq
for g in "${GUARDS[@]}"; do
  both "G2 $g no jq" "$ROOT/plugins/$PLUG" "$g" "$(payload "${GUARDED[$g]}")" "$(payload ls)" "jq is not installed" "$BIN"
done
mkbin noawk awk mawk gawk original-awk busybox
for g in "${GUARDS[@]}"; do
  both "G3 $g no awk" "$ROOT/plugins/$PLUG" "$g" "$(payload "${GUARDED[$g]}")" "$(payload ls)" "awk is not installed" "$BIN"
done
for g in "${GUARDS[@]}"; do
  scratch; break_file "$SC/hooks/lib/command-intent.sh" remove
  both "G6 $g a library file missing" "$SC" "$g" "$(payload "${GUARDED[$g]}")" "$(payload ls)" "command-intent.sh"
  scratch; break_file "$SC/hooks/lib/command-intent-bound.sh" syntax-sh
  both "G6b $g a syntax error in a sourced library" "$SC" "$g" "$(payload "${GUARDED[$g]}")" "$(payload ls)" "could not run"
  scratch; break_file "$SC/hooks/lib/command-skeleton.awk" remove
  both "G7 $g the awk program file missing" "$SC" "$g" "$(payload "${GUARDED[$g]}")" "$(payload ls)" "command-skeleton.awk"
  scratch; break_file "$SC/hooks/$g" syntax-sh
  both "G8 $g a syntax error in the entry script" "$SC" "$g" "$(payload "${GUARDED[$g]}")" "$(payload ls)" "could not run"
done

# G8b: a stand-in guard that exits 2 with no message, and one whose message lacks the refusal word.
g=tmux-destructive-gate.sh
scratch; printf '#!/bin/bash\ncat >/dev/null\nexit 2\n' > "$SC/hooks/$g"
both "G8b exit 2 with no message" "$SC" "$g" "$(payload "$TG")" "$(payload ls)" "could not run"
scratch; printf '#!/bin/bash\ncat >/dev/null\necho "oops a stray message" >&2\nexit 2\n' > "$SC/hooks/$g"
both "G8b exit 2 with a message lacking the refusal word" "$SC" "$g" "$(payload "$TG")" "$(payload ls)" "oops a stray message"
# G8c: exit 3 with a reason: the reason is in the refusal.
scratch; printf '#!/bin/bash\ncat >/dev/null\necho "my particular reason" >&2\nexit 3\n' > "$SC/hooks/$g"
both "G8c exit 3 with a reason" "$SC" "$g" "$(payload "$TG")" "$(payload ls)" "my particular reason"
# a refusal that does carry the word passes on unchanged, with its own text
scratch; printf '#!/bin/bash\ncat >/dev/null\necho "BLOCKED: a genuine refusal" >&2\nexit 2\n' > "$SC/hooks/$g"
launch "$SC" "$g" "$(payload ls)"
{ [ "$RC" -eq 2 ] && [ "$ERR" = "BLOCKED: a genuine refusal" ]; } && ok "a refusal with the word passes on unchanged, even for a command with no trigger words" || nok "a genuine refusal was altered: $RC '$ERR'"
# a failure's standard output is dropped
scratch; printf '#!/bin/bash\ncat >/dev/null\necho "stray output"\nexit 1\n' > "$SC/hooks/$g"
launch "$SC" "$g" "$(payload ls)"
{ [ "$RC" -eq 0 ] && [ -z "$OUT" ]; } && ok "a guard that prints and fails has its output dropped" || nok "output of a failed guard kept: $RC '$OUT'"
# a guard that is not there
scratch; rm "$SC/hooks/$g"
both "the guard's file missing" "$SC" "$g" "$(payload "$TG")" "$(payload ls)" "missing"

# G9: a guard that sleeps past the launcher's limit. All four runs at once (the limit is 10 seconds).
if command -v timeout >/dev/null 2>&1; then
  for g in "${GUARDS[@]}"; do
    scratch; printf '#!/bin/bash\nsleep 40\n' > "$SC/hooks/$g"; eval "SCG_${g%%-*}=$SC"
  done
  i=0
  for g in "${GUARDS[@]}"; do
    d="SCG_${g%%-*}"
    ( printf '%s' "$(payload "${GUARDED[$g]}")" | env PATH="$PATH" sh "${CRASH_LAUNCHER:-${!d}/hooks/guard-run.sh}" ${CRASH_LAUNCHER:+"${!d}/hooks"} "$g" >/dev/null 2>"$T/g9e$i"; echo $? >"$T/g9r$i" ) &
    ( printf '%s' "$(payload ls)" | env PATH="$PATH" sh "${CRASH_LAUNCHER:-${!d}/hooks/guard-run.sh}" ${CRASH_LAUNCHER:+"${!d}/hooks"} "$g" >/dev/null 2>/dev/null; echo $? >"$T/g9l$i" ) &
    i=$((i+1))
  done
  wait
  i=0
  for g in "${GUARDS[@]}"; do
    { [ "$(cat "$T/g9r$i")" = 2 ] && grep -q "10 seconds" "$T/g9e$i"; } && ok "G9 $g: a hang is refused for the guarded command" || nok "G9 $g: guarded half: $(cat "$T/g9r$i") $(head -c 200 "$T/g9e$i")"
    [ "$(cat "$T/g9l$i")" = 0 ] && ok "G9 $g: a hang lets ls go ahead" || nok "G9 $g: ls half: $(cat "$T/g9l$i")"
    i=$((i+1))
  done
else ok "G9 # SKIP COULD-NOT-LOOK no timeout on this machine"; fi
exit "$bad"
