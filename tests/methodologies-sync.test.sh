#!/usr/bin/env bash
# tests/methodologies-sync.test.sh: plugins/sddflow/methodologies/ must be a byte-for-byte copy of docs/methodologies/
# (spec 3.8): same file list, same bytes, and not an empty pair. SYNC_SRC / SYNC_COPY override the two directories
# (used by this file's own must-fail probes). TAP output.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="${SYNC_SRC:-$ROOT/docs/methodologies}"
COPY="${SYNC_COPY:-$ROOT/plugins/sddflow/methodologies}"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }

# diff_dirs <a> <b>: print one line per problem; print nothing only when both hold the same, non-empty .md set.
diff_dirs() {
  local a="$1" b="$2" f
  [ -d "$a" ] || { echo "missing directory $a"; return; }
  [ -d "$b" ] || { echo "missing directory $b"; return; }
  [ -n "$(find "$a" -maxdepth 1 -name '*.md' | head -1)" ] || echo "no .md files in $a"
  [ -n "$(find "$b" -maxdepth 1 -name '*.md' | head -1)" ] || echo "no .md files in $b"
  for f in $(cd "$a" && find . -type f | sort); do
    [ -f "$b/$f" ] || { echo "missing in copy: $f"; continue; }
    cmp -s "$a/$f" "$b/$f" || echo "differs: $f"
  done
  for f in $(cd "$b" && find . -type f | sort); do
    [ -f "$a/$f" ] || echo "extra in copy: $f"
  done
}

# 1. The real pair.
out="$(diff_dirs "$SRC" "$COPY")"
if [ -z "$out" ]; then ok "plugins/sddflow/methodologies is a byte copy of docs/methodologies"
else nok "bundle differs from docs/methodologies:"; printf '%s\n' "$out" | head -20 | sed 's/^/# /'; fi

# 2. Must-fail probes on a scratch pair (M5, M7): the check itself has to see each fault.
T="$(mktemp -d)" && [ -d "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/a" "$T/b" "$T/empty"
printf 'alpha\n' > "$T/a/X.md"; cp "$T/a/X.md" "$T/b/X.md"
[ -z "$(diff_dirs "$T/a" "$T/b")" ] && ok "probe: identical scratch dirs pass" || nok "probe: identical scratch dirs reported a difference"
printf 'alphb\n' > "$T/b/X.md"
[ -n "$(diff_dirs "$T/a" "$T/b")" ] && ok "probe: one changed byte is caught" || nok "probe: one changed byte was not caught"
cp "$T/a/X.md" "$T/b/X.md"; printf 'y\n' > "$T/b/Y.md"
[ -n "$(diff_dirs "$T/a" "$T/b")" ] && ok "probe: an extra file is caught" || nok "probe: an extra file was not caught"
rm "$T/b/Y.md"; printf 'z\n' > "$T/a/Z.md"
[ -n "$(diff_dirs "$T/a" "$T/b")" ] && ok "probe: a missing file is caught" || nok "probe: a missing file was not caught"
[ -n "$(diff_dirs "$T/empty" "$T/empty")" ] && ok "probe: two empty directories do not pass" || nok "probe: two empty directories passed over nothing"
[ -n "$(diff_dirs "$T/none" "$T/none")" ] && ok "probe: a missing directory does not pass" || nok "probe: a missing directory passed"
exit "$bad"
