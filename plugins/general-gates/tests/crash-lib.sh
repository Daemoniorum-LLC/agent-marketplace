# Shared helpers for the crash tests (sourced; TAP output). A guard is broken on purpose in a scratch copy of its
# plugin, or run with one program missing from the search path, and the guard is started the way hooks.json starts
# it: through hooks/guard-run.sh. Every case runs twice: a command the guard refuses when healthy, expecting exit 2
# and a message that names the failure, and `ls`, expecting exit 0.
#
# Nothing here runs a command taken from a fixture: each command is text on standard input and nothing else.
# A program is "missing" only in a restricted PATH built under the scratch directory; nothing on this machine is
# removed or renamed. Needs PLUG (the plugin directory name) set before this file is sourced.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
T="$(mktemp -d /tmp/plugin-crash.XXXXXX)" && [ -d "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg"; mkdir -p "$HOME" "$XDG_CONFIG_HOME"
unset AGENT_TOOLS_GATES_CONFIG; for v in $(compgen -e | grep '^SDDFLOW_'); do unset "$v"; done
command -v jq >/dev/null 2>&1 || { echo "ok 1 - jq missing # SKIP COULD-NOT-LOOK no jq to build payloads"; exit 0; }
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
NSC=0
# scratch: a fresh copy of the plugin; sets SC.
scratch() { NSC=$((NSC+1)); SC="$T/p$NSC"; cp -r "$ROOT/plugins/$PLUG" "$SC"; }
# mkbin <name> <program>...: a search path with every program of /usr/bin and /bin except those named; sets BIN.
mkbin() {
  local name="$1" f b skip; shift
  BIN="$T/bin-$name"; [ -d "$BIN" ] && return 0
  mkdir -p "$BIN"
  for f in /usr/bin/* /bin/*; do
    b="${f##*/}"; skip=0
    for p in "$@"; do [ "$b" = "$p" ] && skip=1; done
    [ "$skip" = 1 ] || [ -e "$BIN/$b" ] || ln -s "$f" "$BIN/$b"
  done
}
# payload <command> [cwd]
payload() { jq -nc --arg c "$1" --arg d "${2:-$T}" '{tool_name:"Bash",cwd:$d,tool_input:{command:$c}}'; }
# launch <plugin-dir> <guard-file> <stdin-text> [PATH-dir]: sets RC, OUT, ERR.
launch() {
  local dir="$1" guard="$2" in="$3" path="${4:-$PATH}"
  # CRASH_LAUNCHER=<script>: run <script> <hooks-dir> <guard-file> instead of the real launcher. The red runs use a
  # pass-through script, which is what hooks.json did before the launcher existed.
  if [ -n "${CRASH_LAUNCHER:-}" ]; then
    OUT="$(printf '%s' "$in" | env PATH="$path" sh "$CRASH_LAUNCHER" "$dir/hooks" "$guard" 2>"$T/err")"; RC=$?
  else
    OUT="$(printf '%s' "$in" | env PATH="$path" sh "$dir/hooks/guard-run.sh" "$guard" 2>"$T/err")"; RC=$?
  fi
  ERR="$(cat "$T/err")"
}
# both <case> <plugin-dir> <guard-file> <guarded-text> <ls-text> <must-name> [PATH-dir]
# The guarded half: exit 2 and a message that holds <must-name> (a word that names the cause). The ls half: exit 0.
both() {
  local case="$1" dir="$2" guard="$3" g="$4" l="$5" name="$6" path="${7:-$PATH}"
  launch "$dir" "$guard" "$g" "$path"
  if [ "$RC" -eq 2 ] && [[ "$ERR" == *"$name"* ]]; then ok "$case: the guarded command is refused and the cause is named"
  else nok "$case: the guarded command: want exit 2 naming '$name', got $RC: ${ERR:0:240}"; fi
  launch "$dir" "$guard" "$l" "$path"
  if [ "$RC" -eq 0 ]; then ok "$case: ls goes ahead"; else nok "$case: ls: want exit 0, got $RC: ${ERR:0:240}"; fi
}
# break <file> <kind>: damage one file of the scratch copy. syntax puts a parse error on the second line.
break_file() {
  case "$2" in
    remove) rm -f "$1" ;;
    syntax-sh) { sed -n 1p "$1"; echo 'fi fi ( then'; sed -n '2,$p' "$1"; } > "$1.new" && mv "$1.new" "$1" ;;
    syntax-py) { sed -n 1p "$1"; echo 'def ( :'; sed -n '2,$p' "$1"; } > "$1.new" && mv "$1.new" "$1" ;;
  esac
}
# bgrun <plugin-dir> <guard-file> <stdin-text> <tag>: runs the launcher in the background (the hang cases);
# writes the exit code to $T/<tag>.rc and standard error to $T/<tag>.err. Call `wait` before reading them.
bgrun() {
  local dir="$1" guard="$2" in="$3" tag="$4"
  (
    if [ -n "${CRASH_LAUNCHER:-}" ]; then printf '%s' "$in" | sh "$CRASH_LAUNCHER" "$dir/hooks" "$guard" >/dev/null 2>"$T/$tag.err"
    else printf '%s' "$in" | sh "$dir/hooks/guard-run.sh" "$guard" >/dev/null 2>"$T/$tag.err"; fi
    echo $? >"$T/$tag.rc"
  ) &
}
