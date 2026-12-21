#!/usr/bin/env bash
# tests/lib-sync.test.sh: the libraries sddflow copies from general-gates (an installed plugin cannot source
# another plugin's files) must stay byte-identical to the originals (spec 3.7). SYNC_SRC / SYNC_COPY override the two
# hooks/lib directories (used by this file's own must-fail probes). TAP output.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="${SYNC_SRC:-$ROOT/plugins/general-gates/hooks/lib}"
COPY="${SYNC_COPY:-$ROOT/plugins/sddflow/hooks/lib}"
LIBS=(command-intent.sh command-skeleton.awk gated-repo.sh command-intent-bound.sh command-intent-expand.awk command-intent-fast.sh command-intent-full.sh command-intent-rules.awk command-intent-words.awk)
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }

# check_libs <src> <copy>: print one line per problem; nothing only when every library exists, is non-empty, and matches.
check_libs() {
  local a="$1" b="$2" f
  for f in "${LIBS[@]}"; do
    [ -s "$a/$f" ] || { echo "original missing or empty: $a/$f"; continue; }
    [ -s "$b/$f" ] || { echo "copy missing or empty: $b/$f"; continue; }
    cmp -s "$a/$f" "$b/$f" || echo "differs: $f"
  done
}

out="$(check_libs "$SRC" "$COPY")"
if [ -z "$out" ]; then ok "the copied libraries match general-gates byte for byte"
else nok "copied libraries differ from general-gates:"; printf '%s\n' "$out" | head -20 | sed 's/^/# /'; fi

# Must-fail probes on scratch dirs (M5, M7).
T="$(mktemp -d)" && [ -d "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/a" "$T/b" "$T/empty"
for f in "${LIBS[@]}"; do printf '# %s\n' "$f" > "$T/a/$f"; cp "$T/a/$f" "$T/b/$f"; done
[ -z "$(check_libs "$T/a" "$T/b")" ] && ok "probe: identical scratch libraries pass" || nok "probe: identical scratch libraries reported a difference"
printf '# changed\n' > "$T/b/gated-repo.sh"
[ -n "$(check_libs "$T/a" "$T/b")" ] && ok "probe: one changed library is caught" || nok "probe: one changed library was not caught"
rm "$T/b/gated-repo.sh"
[ -n "$(check_libs "$T/a" "$T/b")" ] && ok "probe: a missing library is caught" || nok "probe: a missing library was not caught"
for f in "${LIBS[@]}"; do   # every library, including the files command-intent.sh sources, is covered
  cp "$T/a/$f" "$T/b/$f" 2>/dev/null; cp "$T/a/gated-repo.sh" "$T/b/gated-repo.sh"
  rm "$T/b/$f"
  [ -n "$(check_libs "$T/a" "$T/b")" ] && ok "probe: a missing $f is caught" || nok "probe: a missing $f was not caught"
  cp "$T/a/$f" "$T/b/$f"
done
[ -n "$(check_libs "$T/empty" "$T/empty")" ] && ok "probe: two empty directories do not pass" || nok "probe: two empty directories passed over nothing"
# The launcher (spec 14 3.2) is one file in every plugin that has a guard: the copies must stay identical.
for p in seat-safety sddflow; do
  if [ -s "$ROOT/plugins/general-gates/hooks/guard-run.sh" ] && cmp -s "$ROOT/plugins/general-gates/hooks/guard-run.sh" "${LAUNCHER_COPY_DIR:-$ROOT/plugins}/$p/hooks/guard-run.sh"; then ok "the launcher in $p matches general-gates byte for byte"
  else nok "the launcher in $p is missing, empty or differs from general-gates"; fi
done
exit "$bad"
