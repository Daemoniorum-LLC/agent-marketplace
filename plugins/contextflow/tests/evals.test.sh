#!/usr/bin/env bash
# contextflow: run the plugin's own evals (TAP). One line for the whole evals/run.sh, then one line per case file
# in evals/cases, each run alone against the same helpers.
set -uo pipefail
P="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
[ -f "$P/evals/run.sh" ] || { nok "evals/run.sh is missing"; exit 1; }
out="$(bash "$P/evals/run.sh" 2>&1)"; rc=$?
if [ "$rc" -eq 0 ]; then ok "evals/run.sh passes ($(tail -1 <<<"$out"))"; else nok "evals/run.sh failed: $(tail -3 <<<"$out" | tr '\n' ' ')"; fi
cases=("$P"/evals/cases/*.sh)
[ -e "${cases[0]}" ] || { nok "no evals/cases/*.sh"; exit 1; }
for c in "${cases[@]}"; do
  out="$(bash -c '. "$1/evals/lib.sh"; . "$2"; extra=0; [[ -f "$T/unknown-commands" ]] && extra=$(wc -l < "$T/unknown-commands"); echo "RESULT $pass $((fail + extra))"; [[ $((fail + extra)) -eq 0 ]]' _ "$P" "$c" 2>&1)"; rc=$?
  r="$(grep '^RESULT ' <<<"$out" | tail -1)"
  if [ "$rc" -eq 0 ] && [ -n "$r" ]; then ok "case $(basename "$c") (${r#RESULT } = passed failed)"; else nok "case $(basename "$c") failed: $(head -3 <<<"$out" | tr '\n' ' ')"; fi
done
exit "$bad"
