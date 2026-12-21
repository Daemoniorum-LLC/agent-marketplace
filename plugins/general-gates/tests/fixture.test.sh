#!/usr/bin/env bash
# The verdict fixture (spec 12, 7.1): every command in fixtures/verdicts.tsv gives the recorded exit code in each gate.
# Commands are text on stdin; none is run.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
SID=b7824804-dddb-43f1-ad69-3e089ff93e34
rows=0
while IFS=$'\t' read -r want cmdline; do
  case "$want" in '#'*|'') continue ;; esac
  rows=$((rows+1))
  cmd=$(printf '%b' "$cmdline")
  run tmux-destructive-gate.sh "$cmd" "$SID"; [ "$RC" = "${want% *}" ] && ok "tmux-destructive $want: $cmdline" || nok "tmux-destructive want ${want% *} got $RC: $cmdline"
  run payload-provenance-gate.sh "$cmd" "$SID"; [ "$RC" = "${want#* }" ] && ok "payload-provenance $want: $cmdline" || nok "payload-provenance want ${want#* } got $RC: $cmdline"
done < "$(dirname "${BASH_SOURCE[0]}")/fixtures/verdicts.tsv"
[ "$rows" -ge 49 ] && ok "the fixture holds $rows commands" || nok "the fixture holds only $rows commands"
exit "$bad"
