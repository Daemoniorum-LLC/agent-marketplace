#!/usr/bin/env bash
# contextflow evals: everything that can be checked without a person. Run: bash plugin/contextflow/evals/run.sh
# Exits non-zero on any failure. server/scripts/contextflow-plugin.test.ts runs it with the server suite.
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
for c in "$CF_PLUGIN"/evals/cases/*.sh; do
  # A case file that does not parse would otherwise be skipped silently.
  if ! bash -n "$c" 2>/dev/null; then
    fail=$((fail + 1))
    echo "FAIL syntax error in $c"
    continue
  fi
  . "$c"
done
[[ -f "$T/unknown-commands" ]] && fail=$((fail + $(wc -l < "$T/unknown-commands")))
echo "contextflow evals: $pass passed, $fail failed"
[[ $fail -eq 0 ]]
