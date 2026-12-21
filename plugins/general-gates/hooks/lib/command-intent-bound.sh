# Limits for each awk pass of lib/command-intent.sh. Sourced by it.
#
# three different things can stop a pass, and each one means
# something different, so each gets its own answer.
#
#   1. WORK (about the command). A fixed input size here, and a step counter
#      inside the brace reader (command-intent-expand.awk). Over either is
#      `too-complex`, and it is the same on an idle machine and a loaded one.
#   2. PROCESSOR TIME (about the command). `ulimit -t` is a backstop for
#      runaway input: it does not grow with machine load the way wall-clock
#      does. A pass killed by it (SIGXCPU, exit 152) is `too-complex`.
#   3. ONE WALL-CLOCK DEADLINE (about the machine). Set once from the hook's own
#      timeout, with a margin, so a gate answers before the harness gives up on
#      it. A pass that is still running at the deadline (`timeout`, exit 124)
#      is `not-checked`: it still refuses, but it never blames the command.
#
# The old rule was a one-second clock on each pass. Under load, starting awk
# for a 30-character command could take longer than that, and the gate then
# told the session its command was "too large or too complex".
#
# Why a limit at all (found in review): 200KB of unquoted `{` took 13.8s, and a
# hook killed on its timeout lets the command through, so a gate must answer
# first. With no `timeout` binary (stock macOS) the pass runs in the background
# and a timer kills it.

# Pass sentinels. _CI_UNREAD = the deadline passed (not-checked);
# _CI_COMPLEX = over a work or processor-time limit (too-complex).
_CI_UNREAD="__GATES_CI_UNREAD__"
_CI_COMPLEX="__GATES_CI_COMPLEX__"
# Set here, never read from the environment. A test overrides it after
# sourcing to take the no-`timeout` path.
_CI_TIMEOUT_CMD=timeout

# Fixed work bounds. Plain or quoted text is linear (100KB in ~0.04s), so size alone is a safe ceiling.
_CI_MAX_BYTES=262144
_CI_CPU_SECS=10

# The hook timeout the gates run under. The registrations carry no `timeout`
# key, so the harness default applies; it is not readable from the repo, so it
# is stated here and can be overridden (preconditions, P2).
_CI_HOOK_TIMEOUT_S="${AGENT_TOOLS_GATE_HOOK_TIMEOUT_S:-60}"
case "$_CI_HOOK_TIMEOUT_S" in '' | *[!0-9]*) _CI_HOOK_TIMEOUT_S=60 ;; esac

# _ci_now_ms — sets _CI_NOW (milliseconds). No child process: EPOCHREALTIME is a bash 5 variable.
_ci_now_ms() {
  if [ -n "${EPOCHREALTIME:-}" ]; then
    _CI_NOW=$((${EPOCHREALTIME/[.,]/} / 1000))
  else
    _CI_NOW=$((SECONDS * 1000))
  fi
}
_ci_now_ms
# The one deadline: the hook timeout less a margin (10%, at least 2s), counted from when this gate started.
_CI_MARGIN_S=$((_CI_HOOK_TIMEOUT_S / 10)); [ "$_CI_MARGIN_S" -ge 2 ] || _CI_MARGIN_S=2
_CI_DEADLINE_MS=$((_CI_NOW + (_CI_HOOK_TIMEOUT_S - _CI_MARGIN_S) * 1000))

# _ci_remaining_s — sets _CI_REMAIN to the whole seconds left before the deadline, rounded up; 0 when passed.
_ci_remaining_s() {
  _ci_now_ms
  if [ "$_CI_NOW" -ge "$_CI_DEADLINE_MS" ]; then _CI_REMAIN=0; else _CI_REMAIN=$(((_CI_DEADLINE_MS - _CI_NOW + 999) / 1000)); fi
}

# _ci_awk <command> <awk args...> — the pass's output, or a sentinel.
_ci_awk() {
  local in="$1" out rc=0
  shift
  _ci_remaining_s
  [ "$_CI_REMAIN" -gt 0 ] || { printf '%s' "$_CI_UNREAD"; return 0; }
  if command -v "$_CI_TIMEOUT_CMD" >/dev/null 2>&1; then
    out=$(ulimit -S -t "$_CI_CPU_SECS" 2>/dev/null; printf '%s' "$in" | "$_CI_TIMEOUT_CMD" "$_CI_REMAIN" awk -v RS='\0' "$@") || rc=$?
  else
    out=$(ulimit -S -t "$_CI_CPU_SECS" 2>/dev/null; _ci_awk_bash_bound "$_CI_REMAIN" "$in" "$@") || rc=$?
  fi
  case "$rc" in
    0) printf '%s' "$out" ;;
    124) printf '%s' "$_CI_UNREAD" ;;   # the deadline (timeout's own code)
    152) printf '%s' "$_CI_COMPLEX" ;;  # SIGXCPU: the pass hit its work cap
    *) printf '%s' "$_CI_UNREAD" ;;     # OOM kill, fork failure, anything else: the machine, not the command
  esac
}

# _ci_awk_bash_bound <seconds> <command> <awk args...>
# Runs awk in the background with a timer that kills it. Exits 124 if the timer
# fired, else awk's own status (or 1 if the scratch file could not be made).
# The timer's fds go to /dev/null, so a hook's caller never waits on a leftover `sleep`.
_ci_awk_bash_bound() {
  local secs="$1" in="$2" dir pid rc=0
  shift 2
  dir=$(mktemp -d "${TMPDIR:-/tmp}/gates-ci.XXXXXX") || return 1
  printf '%s' "$in" >"$dir/in"
  awk -v RS='\0' "$@" <"$dir/in" >"$dir/out" 2>/dev/null &
  pid=$!
  (sleep "$secs"; kill -KILL "$pid"; : >"$dir/fired") </dev/null >/dev/null 2>&1 &
  wait "$pid" || rc=$?
  kill "$!" 2>/dev/null || true
  [ -e "$dir/fired" ] && rc=124
  [ "$rc" -eq 0 ] && cat "$dir/out"
  rm -rf "$dir"
  return "$rc"
}
