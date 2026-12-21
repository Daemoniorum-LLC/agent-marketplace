#!/usr/bin/env bash
# Crash cases for the evidence gate through the launcher (TAP): G1 to G4, G6, G6b, G8 to G12. Each case runs twice
# (see crash-lib.sh): a commit is refused with the cause named, and ls goes ahead. Only text is fed to the gate.
set -uo pipefail
PLUG=sddflow
. "$(dirname "${BASH_SOURCE[0]}")/crash-lib.sh"
g=gate.sh; GC='git commit -m work'; P="$ROOT/plugins/$PLUG"
export SDDFLOW_MODE=strict
both "G1 input is not JSON" "$P" "$g" "this is not json: $GC" "this is not json: ls" "not JSON"
mkbin nojq jq
both "G2 no jq" "$P" "$g" "$(payload "$GC")" "$(payload ls)" "jq" "$BIN"
mkbin noawk awk mawk gawk original-awk busybox
both "G3 no awk" "$P" "$g" "$(payload "$GC")" "$(payload ls)" "awk" "$BIN"
mkbin nogit git
both "G4 no git" "$P" "$g" "$(payload "$GC")" "$(payload ls)" "git" "$BIN"
scratch; break_file "$SC/hooks/lib/rules.sh" remove
both "G6 a library file missing" "$SC" "$g" "$(payload "$GC")" "$(payload ls)" "rules.sh"
scratch; break_file "$SC/hooks/lib/rules.sh" syntax-sh
both "G6b a syntax error in the rules library" "$SC" "$g" "$(payload "$GC")" "$(payload ls)" "rules.sh"
scratch; break_file "$SC/hooks/lib/mode.sh" syntax-sh
both "G6b a syntax error in the mode library (mode unset: strict)" "$SC" "$g" "$(payload "$GC")" "$(payload ls)" "mode.sh" "$PATH"
scratch; break_file "$SC/hooks/$g" syntax-sh
both "G8 a syntax error in the entry script" "$SC" "$g" "$(payload "$GC")" "$(payload ls)" "could not run"

# G10: learn mode never blocks: each of G3, G4 and G6 gives exit 0 and an explanation on standard error.
learn() { # <description> <plugin-dir> [PATH-dir]
  SDDFLOW_MODE=learn launch "$2" "$g" "$(payload "$GC")" "${3:-$PATH}"
  { [ "$RC" -eq 0 ] && [ -n "$ERR" ]; } && ok "G10 learn mode, $1: exit 0 with an explanation" || nok "G10 learn mode, $1: exit $RC, stderr '${ERR:0:160}'"
}
learn "no awk" "$P" "$(mkbin noawk awk mawk gawk original-awk busybox; echo "$BIN")"
learn "no git" "$P" "$(mkbin nogit git; echo "$BIN")"
scratch; break_file "$SC/hooks/lib/rules.sh" remove; learn "a library missing" "$SC"
scratch; break_file "$SC/hooks/lib/rules.sh" syntax-sh; learn "a library that does not parse" "$SC"

# G11: the mode library is missing: SDDFLOW_MODE=learn allows, unset (and anything else) refuses a commit.
scratch; break_file "$SC/hooks/lib/mode.sh" remove
SDDFLOW_MODE=learn launch "$SC" "$g" "$(payload "$GC")"
[ "$RC" -eq 0 ] && ok "G11 mode library missing, SDDFLOW_MODE=learn: a commit goes ahead" || nok "G11 learn: exit $RC ${ERR:0:160}"
SDDFLOW_MODE="" launch "$SC" "$g" "$(payload "$GC")"
{ [ "$RC" -eq 2 ] && [[ "$ERR" == *mode.sh* ]]; } && ok "G11 mode library missing, SDDFLOW_MODE unset: a commit is refused (strict)" || nok "G11 unset: exit $RC ${ERR:0:160}"
SDDFLOW_MODE="" launch "$SC" "$g" "$(payload ls)"
[ "$RC" -eq 0 ] && ok "G11 mode library missing, unset: ls goes ahead" || nok "G11 unset ls: exit $RC"

# G9
if command -v timeout >/dev/null 2>&1; then
  scratch; printf '#!/bin/bash\nsleep 40\n' > "$SC/hooks/$g"
  bgrun "$SC" $g "$(payload "$GC")" g9g; bgrun "$SC" $g "$(payload ls)" g9l
  wait
  { [ "$(cat "$T/g9g.rc")" = 2 ] && grep -q "10 seconds" "$T/g9g.err"; } && ok "G9 a hang is refused for a commit" || nok "G9 guarded half: $(cat "$T/g9g.rc") $(head -c 200 "$T/g9g.err")"
  [ "$(cat "$T/g9l.rc")" = 0 ] && ok "G9 a hang lets ls go ahead" || nok "G9 ls half: $(cat "$T/g9l.rc")"
else ok "G9 # SKIP COULD-NOT-LOOK no timeout on this machine"; fi

# G12: the gate's own suites run again through the launcher (UNDER_TEST) must all pass: the same verdicts, and every
# refusal in them is recognised by the launcher as a refusal, so it passes on unchanged.
for f in messages bare-repo worktree rules-R1 rules-R3; do
  out="$(UNDER_TEST="$ROOT/plugins/$PLUG/tests/via-launcher.sh" bash "$ROOT/plugins/$PLUG/tests/$f.test.sh" 2>&1)"; rc=$?
  total=$(printf '%s\n' "$out" | grep -cE '^(not )?ok [0-9]+')
  { [ "$rc" -eq 0 ] && [ "$total" -gt 3 ] && ! printf '%s\n' "$out" | grep -q '^not ok'; } && ok "G12 $f.test.sh through the launcher: $total checks pass" || { nok "G12 $f.test.sh through the launcher: exit $rc"; printf '%s\n' "$out" | grep '^not ok' | head -3 | sed 's/^/# /'; }
done
exit "$bad"
