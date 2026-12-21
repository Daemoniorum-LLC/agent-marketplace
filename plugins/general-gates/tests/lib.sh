# Shared helpers for the general-gates tests (sourced; TAP output). A gate is run as a child process with a hook
# payload on stdin. XDG_CONFIG_HOME is pinned to a throwaway directory so the machine's real gates.json can never
# turn a "blocks" or "allows" check vacuous.
GG="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOKS="$GG/hooks"
command -v jq >/dev/null 2>&1 || { echo "ok 1 - jq missing # SKIP COULD-NOT-LOOK no jq"; exit 0; }
TMP="$(mktemp -d)" && [ -d "$TMP" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$TMP"' EXIT
export XDG_CONFIG_HOME="$TMP/xdg"; mkdir -p "$XDG_CONFIG_HOME"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
# run <script> <command> [session_id]: sets RC, OUT, ERR. A session_id of "-" omits the field.
run() {
  local script="$1" cmd="$2" sid="${3:-}" payload
  if [ -z "$sid" ] || [ "$sid" = "-" ]; then payload=$(jq -nc --arg c "$cmd" '{tool_name:"Bash",tool_input:{command:$c}}')
  else payload=$(jq -nc --arg c "$cmd" --arg s "$sid" '{tool_name:"Bash",session_id:$s,tool_input:{command:$c}}'); fi
  run_raw "$script" "$payload"
}
run_raw() {
  "$HOOKS/$1" <<<"$2" >"$TMP/out" 2>"$TMP/err"; RC=$?; OUT="$(cat "$TMP/out")"; ERR="$(cat "$TMP/err")"
  # Every refusal starts its message with the refusal word: the launcher takes exit 2 for a refusal only then.
  if [ "$RC" -eq 2 ] && [[ "${ERR%%$'\n'*}" != BLOCKED* ]]; then nok "a refusal whose message does not begin with BLOCKED: ${ERR:0:120}"; fi
  # GG_VIA_LAUNCHER=1: the same command through hooks/guard-run.sh must give the same exit code and the same bytes
  # on standard output and standard error (launcher-same.test.sh runs every gate test this way).
  # (A guard that exits 3 is not healthy: the launcher answers for it, and crash.test.sh holds that.)
  if [ "${GG_VIA_LAUNCHER:-0}" = 1 ] && [ "$RC" -ne 3 ]; then
    sh "$HOOKS/guard-run.sh" "$1" <<<"$2" >"$TMP/out2" 2>"$TMP/err2"; local rc2=$?
    if [ "$rc2" -ne "$RC" ] || ! cmp -s "$TMP/out" "$TMP/out2" || ! cmp -s "$TMP/err" "$TMP/err2"; then
      nok "through the launcher the result differs (exit $RC then $rc2): ${ERR:0:100}"; fi
  fi
}
# expect <want-rc> <description> <script> <command> [session_id]
expect() {
  local want="$1" desc="$2"; shift 2
  run "$@"
  if [ "$RC" -eq "$want" ]; then ok "$desc (exit $RC)"; else nok "$desc: want exit $want, got $RC; stderr: ${ERR:0:200}"; fi
}
