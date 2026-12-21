#!/usr/bin/env bash
# contextflow: every command in the usage line of hooks/lib/cli.sh has a bullet in the README's session-manager list.
set -uo pipefail
P="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
usage=$(grep -o 'usage: cli.sh [^ ]*' "$P/hooks/lib/cli.sh" | head -1 | sed 's/^usage: cli.sh //')
[ -n "$usage" ] || { nok "no usage line in hooks/lib/cli.sh"; exit 1; }
IFS='|' read -ra cmds <<<"$usage"
for c in "${cmds[@]}"; do
  if grep -qE "^- \`$c[ \`]" "$P/README.md"; then ok "README has a bullet for $c"; else nok "README has no bullet for $c"; fi
done
exit "$bad"
