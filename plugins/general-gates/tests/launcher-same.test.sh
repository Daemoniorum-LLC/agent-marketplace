#!/usr/bin/env bash
# G12: every command the gate tests feed a gate gives the same exit code and the same bytes through the launcher as
# without it, and every refusal begins with the refusal word. Each gate test file runs again with
# GG_VIA_LAUNCHER=1 (lib.sh compares the two runs on every command) and must report no failure. TAP output.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
n=0
for f in tmux-destructive payload-provenance classifier; do
  out="$(GG_VIA_LAUNCHER=1 bash "$HERE/$f.test.sh" 2>&1)"; rc=$?
  total=$(printf '%s\n' "$out" | grep -cE '^(not )?ok [0-9]+')
  n=$((n+1))
  if [ "$rc" -eq 0 ] && ! printf '%s\n' "$out" | grep -q '^not ok' && [ "$total" -gt 5 ]; then echo "ok $n - $f.test.sh through the launcher: $total checks, none differ"
  else echo "not ok $n - $f.test.sh through the launcher: exit $rc"; printf '%s\n' "$out" | grep '^not ok' | head -5 | sed 's/^/# /'; fi
done
