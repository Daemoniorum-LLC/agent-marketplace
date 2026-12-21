#!/usr/bin/env bash
# eval-graders.test.sh must never act on the repository it is run from: with a fixture that fails, or a git call with no
# workspace of its own, it stops. Each case runs a copy of the plugin inside a throwaway repository. TAP output.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; P="$HERE/.."
for c in git python3 timeout sha256sum; do command -v "$c" >/dev/null 2>&1 || { echo "ok 1 - $c missing # SKIP COULD-NOT-LOOK"; exit 0; }; done
T="$(mktemp -d)" && [ -d "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null; mkdir -p "$HOME"
unset GIT_DIR GIT_WORK_TREE
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
# repo <name>: a throwaway repository that holds a copy of the plugin
repo() { local r="$T/$1"; mkdir -p "$r/plugins" && cp -R "$P" "$r/plugins/sddflow" || return 1
  (cd "$r" && git init -q -b main && git add -A && git -c user.name=g -c user.email=g@example.test commit -qm copy) || return 1; echo "$r"; }
state() { (cd "$1" && git rev-parse HEAD && sha256sum .git/config .git/info/exclude .git/index 2>/dev/null; git -c core.fsmonitor=false status --porcelain); }
# untouched <label> <repo>: the copy of the test, run from inside the repository, fails, says why and changes nothing
untouched() { local l="$1" r="$2" why="$3" before after out rc
  git -C "$r" -c user.name=g -c user.email=g@example.test commit -qam planted || { nok "$l: the case was not planted"; return; }
  git -C "$r" status --porcelain >/dev/null; before="$(state "$r")"
  out="$(cd "$r/plugins/sddflow" && timeout 600 bash tests/eval-graders.test.sh 2>&1)"; rc=$?
  after="$(state "$r")"
  [ "$before" = "$after" ] && ok "$l: the repository is unchanged" || nok "$l: the repository changed: $(diff <(echo "$before") <(echo "$after") | head -c 300 | tr '\n' ' ')"
  { [ "$rc" != 0 ] && grep -qF "not ok 0 - stopped: $why" <<<"$out"; } && ok "$l: the test stops and says why" || nok "$l: exit $rc, no stop: $(tail -2 <<<"$out" | tr '\n' ' ' | head -c 300)"
}
for c in e1-clear-rename e3-greenfield-plants; do
  r="$(repo "fx-$c")" || { nok "$c: no throwaway repository"; continue; }
  printf '#!/usr/bin/env bash\nexit 1\n' > "$r/plugins/sddflow/evals/$c/scaffold.sh"
  untouched "the fixture of $c fails" "$r" "the fixture $c failed"
done
# a git call that names no workspace, or one outside the test's directory
for arg in '""' '"$HERE"'; do
  r="$(repo "git-$((n))")" || { nok "no throwaway repository"; continue; }
  python3 -I - "$r/plugins/sddflow/tests/eval-graders.test.sh" "$arg" <<'PY' || { nok "the planted call did not apply"; continue; }
import sys
p, arg = sys.argv[1:3]
lines = open(p).read().split("\n")
at = next(i for i, l in enumerate(lines) if l.startswith("fx() {"))
lines.insert(at, "git -C %s config sddflow.planted yes" % arg)
open(p, "w").write("\n".join(lines))
PY
  untouched "git -C $arg in the test" "$r" "git without a workspace"
done
# a temporary directory that cannot be made: the test stops before it writes or removes anything
files() { (cd "$1" && git rev-parse HEAD && git -c core.fsmonitor=false status --porcelain && sha256sum .git/config && find . -path ./.git -prune -o -print | sort); }
if r="$(repo no-tmp)"; then
  before="$(files "$r")"; out="$(cd "$r/plugins/sddflow" && TMPDIR=/nonexistent timeout 600 bash tests/eval-graders.test.sh 2>&1)"; rc=$?; after="$(files "$r" 2>&1)"
  [ "$before" = "$after" ] && ok "no temporary directory: the repository is unchanged" || nok "no temporary directory: the repository changed: $(diff <(echo "$before") <(echo "$after") | head -c 300 | tr '\n' ' ')"
  { [ "$rc" != 0 ] && grep -q '^not ok - could not make a temporary directory' <<<"$out"; } && ok "no temporary directory: the test stops and says why" || nok "no temporary directory: exit $rc, no stop: $(tail -2 <<<"$out" | tr '\n' ' ' | head -c 300)"
else nok "no throwaway repository"; fi
exit "$bad"
