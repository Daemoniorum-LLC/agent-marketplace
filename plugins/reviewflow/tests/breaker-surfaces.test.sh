#!/usr/bin/env bash
# reviewflow breaker checks (TAP): the operations row carries the careless-user and time-boundary angles,
# and the agent's surfaces, tools and output contract are unchanged. BREAKER=<path> overrides the file under test.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
B="${BREAKER:-$ROOT/plugins/reviewflow/agents/breaker.md}"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
[ -f "$B" ] || { echo "not ok 1 - breaker file missing: $B"; exit 1; }

row="$(grep -E '^\| operations \|' "$B")"
for a in "double submit" "back button" "interrupted" "out-of-order" "copy-paste" "clock skew" "timezone" "DST" "leap day" "leap second" "far past" "far future"; do
  case "$row" in *"$a"*) ok "operations row names: $a" ;; *) nok "operations row names: $a" ;; esac
done

rows="$(awk '/^\|---/{t=1;next} t&&/^\|/{c=$0;sub(/^\| */,"",c);sub(/ *\|.*/,"",c);printf "%s ",c;next} t{exit}' "$B")"
[ "$rows" = "security design operations tests " ] && ok "exactly four surface rows" || nok "surface rows are: $rows"
tools="$(awk 'NR>1&&$0=="---"{exit} /^tools:/{sub(/^tools:[ ]*/,"");print}' "$B")"
[ "$tools" = "Read, Grep, Glob, Bash" ] && ok "tools unchanged" || nok "tools are: $tools"
grep -qF 'SCOPE <diff command> @ <sha>  surface=<surface>' "$B" && ok "SCOPE line present" || nok "SCOPE line missing"
grep -qF 'Zero findings is a valid answer.' "$B" && ok "zero-findings line present" || nok "zero-findings line missing"
exit $bad
