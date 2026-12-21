#!/usr/bin/env bash
# Crash cases for the kill guard through the launcher (TAP): G1, G5, G6, G6b, G8, G9, G12. Each case runs twice (see
# crash-lib.sh): a kill command is refused with the cause named, and ls goes ahead. Only text is fed to the guard.
set -uo pipefail
PLUG=seat-safety
. "$(dirname "${BASH_SOURCE[0]}")/crash-lib.sh"
g=kill-guard.py; KC='kill -9 1234'
both "G1 input is not JSON" "$ROOT/plugins/$PLUG" "$g" "this is not json: $KC" "this is not json: ls" "not JSON"
mkbin nopython3 python3 python3.10 python3.11 python3.12 python3.13 python
both "G5 no python3" "$ROOT/plugins/$PLUG" "$g" "$(payload "$KC")" "$(payload ls)" "python3" "$BIN"
scratch; break_file "$SC/hooks/killguard_lexer.py" remove
both "G6 a module file missing" "$SC" "$g" "$(payload "$KC")" "$(payload ls)" "killguard_lexer"
scratch; break_file "$SC/hooks/killguard_lexer.py" syntax-py
both "G6b a syntax error in an imported module" "$SC" "$g" "$(payload "$KC")" "$(payload ls)" "killguard_lexer"
scratch; break_file "$SC/hooks/$g" syntax-py
both "G8 a syntax error in the entry script" "$SC" "$g" "$(payload "$KC")" "$(payload ls)" "could not run"
# G9
if command -v timeout >/dev/null 2>&1; then
  scratch; printf '#!/usr/bin/env python3\nimport time\ntime.sleep(40)\n' > "$SC/hooks/$g"
  bgrun "$SC" $g "$(payload "$KC")" g9g; bgrun "$SC" $g "$(payload ls)" g9l
  wait
  { [ "$(cat "$T/g9g.rc")" = 2 ] && grep -q "10 seconds" "$T/g9g.err"; } && ok "G9 a hang is refused for a kill command" || nok "G9 guarded half: $(cat "$T/g9g.rc") $(head -c 200 "$T/g9g.err")"
  [ "$(cat "$T/g9l.rc")" = 0 ] && ok "G9 a hang lets ls go ahead" || nok "G9 ls half: $(cat "$T/g9l.rc")"
else ok "G9 # SKIP COULD-NOT-LOOK no timeout on this machine"; fi
# G12: the plugin's own kill-guard tests, run again through the launcher, must all pass (same exit codes, same
# one-line messages; the tests compare them), and each refusal in them starts with the refusal word.
out="$(UNDER_TEST="sh $ROOT/plugins/$PLUG/hooks/guard-run.sh $ROOT/plugins/$PLUG/hooks/$g" bash "$ROOT/plugins/$PLUG/tests/kill-guard.test.sh" 2>&1)"; rc=$?
total=$(printf '%s\n' "$out" | grep -cE '^(not )?ok [0-9]+')
{ [ "$rc" -eq 0 ] && [ "$total" -gt 10 ] && ! printf '%s\n' "$out" | grep -q '^not ok'; } && ok "G12 kill-guard.test.sh through the launcher: $total checks pass" || { nok "G12 through the launcher: exit $rc"; printf '%s\n' "$out" | grep '^not ok' | head -5 | sed 's/^/# /'; }
exit "$bad"
