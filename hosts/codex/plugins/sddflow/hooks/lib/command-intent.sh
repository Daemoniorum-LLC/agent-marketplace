# Shared classifier for PreToolUse gate scripts that decide whether
# tool_input.command performs a specific consequential action (a real `git
# push`, a real MR-reply POST, a real merge-enqueue call, ...) — as opposed to
# merely MENTIONING that action's text inside a quoted payload, heredoc body,
# or citation. The rule is "gates must match what a command DOES, not
# what it mentions"; the invariants:
#
#   P1: NO FALSE NEGATIVE. A command that would really perform the action is
#       ALWAYS gated. Safety beats convenience.
#   P2: A reference inside a data payload, heredoc, or quoted string is a
#       MENTION and must not gate.
#   P3: Genuine ambiguity gates — and the refusal names why and what to do.
#
# Match executable commands so a quoted example in a request body
# cannot trigger the corresponding gate.
#
# Usage, from any gate script:
#   source "$(dirname "${BASH_SOURCE[0]}")/lib/command-intent.sh"
#   cmd=$(require_parseable_command)          # was: cat | jq -r '...command // ""'
#   gate_intent "$cmd" 'git[[:space:]]+push' "a git push" || exit 0
#   ...rest of the gate's own logic, unchanged...

_GATES_CI_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Prints the command's "skeleton": the words the shell would actually
# execute, with single-quoted content, double-quoted content, and heredoc
# bodies replaced by a neutral placeholder <Q> — UNLESS that content contains
# a live command-substitution marker ($ or a backtick), in which case it is
# left untouched (a hidden `git push` inside `-d "$(git push origin main)"`
# still has to be seen). Prints the literal GATE-AMBIGUOUS and nothing else
# if quoting/heredoc structure could not be resolved (unterminated quote or
# heredoc) — see command-skeleton.awk's own header for the full algorithm.
command_skeleton() {
  printf '%s' "$1" | awk -v RS='\0' -f "$_GATES_CI_LIB_DIR/command-skeleton.awk"
}

# ---------------------------------------------------------------------------
# code run by an interpreter is code, not a mention.
#
# Replacing quoted text with <Q> is right for DATA (`curl -d '...'`) and was
# wrong for text an interpreter RUNS. command-intent-words.awk and
# command-intent-rules.awk read the command a second way, and
# classify_command takes the stricter of the two readings:
#
#   - Interpreter positions. The code argument of bash/sh/zsh/dash/ksh `-c`
#     (also behind env, command, exec, nice, nohup, timeout, xargs, sudo), of
#     `eval`, and the body of $(...) / backticks is read as a command of its
#     own, to a depth of 4. Deeper is ambiguous.
#   - Script runners. The code argument of python `-c`, node `-e`/`--eval`/
#     `-p`, perl `-e`/`-E` and ruby `-e` is kept whole. A gate cannot parse
#     that code, so ANY trigger text inside it counts as execute — no attempt
#     is made to tell a string from a call. `python3 -c "print('gh pr
#     create')"` gates. That is by design.
#   - Stdin. A shell or runner with no code argument, fed by a pipe,
#     herestring or heredoc, runs that text; it is read as code. If the text
#     cannot be read before it runs (`echo "$X" | bash`, `curl URL | sh`,
#     `cat f | bash`), the command is ambiguous FOR EVERY PATTERN, so every
#     gate refuses it.
#   - Words are dequoted before matching: `"gh" pr create`, `g''h pr create`,
#     `\gh pr create`, and a backslash-newline continuation.
#   - URL targets. For curl, wget, fetch and httpie a quoted URL is a target.
#     Only the values of data flags (-d, --data*, --json, -F/--form, -H, -T,
#     --upload-file) stay masked.
#   - First pass. The opening "does this match at all" test runs on the raw
#     text AND on the continuation-joined, per-word-dequoted text, so a
#     quote-split or line-continued trigger reaches the classifier at all.
#
# Added after a security review (each form a test row):
#   - Stdin by another name: an interpreter or `source` given /dev/stdin,
#     /dev/fd/0 or /proc/self/fd/0 reads stdin. Any other fd path, and a
#     `<&N` redirect, cannot be traced: ambiguous for every pattern.
#   - Process substitution: `bash <(echo ...)`, `bash < <(...)`,
#     `source <(...)`. A literal echo/printf body is read as code; anything
#     else is ambiguous for every pattern.
#   - xargs: readable stdin is appended to the command xargs runs and matched.
#     An interpreter under xargs with unreadable stdin is ambiguous.
#   - `curl -K -` reads the request from stdin; `trap 'code' SIG` and
#     `env -S 'cmd'` hold code.
#   - What a word EXPANDS to (command-intent-expand.awk): every $'...'
#     escape is decoded; printf's %s and escapes are applied to piped text;
#     brace expansion `{gh,} pr` is expanded (nested, letter-range or over 64
#     alternatives is ambiguous); a word is also read with each $(...)
#     replaced by its output when that is a literal echo/printf, else by "".
#   - Option clusters: `bash -co pipefail CODE`, `sudo -iu root`,
#     `stdbuf -o 0`, `python3 -c"code"`.
#
# KNOWN LIMITATIONS — not gated, not ambiguous, on purpose:
#   - Code read from a FILE: `bash script.sh`, `bash < file`, `source "$f"`,
#     `python3 x.py`. A gate cannot read the file at decision time without a
#     race, and gating every script run would brick sessions.
#   - A parameter expansion supplying the command or the code: `$g pr create`,
#     `"$PY" x.py`, `bash -c "$CMD"`, `eval "$X"`. The trigger text is not in
#     the command line to match.
#     A plain `X='gh pr create'; bash -c "$X"` is caught only because the
#     assignment's text is on the line; `export`/`declare`/`local X=...` is
#     not. Do not rely on either.
#   - A substitution whose output cannot be read, used as the command word
#     or as arguments: `$(cat f) pr create`, `cat f | xargs gh pr`.
#   - A positional parameter inside the code: `sh -c 'gh pr "$1"' _ create`.
# The raw grep this lib replaced missed these too.
# ---------------------------------------------------------------------------

# Limits for each awk pass (work, processor time, one deadline): see command-intent-bound.sh.
# The fast tiers, the kinds of ambiguity and the measurements: see command-intent-fast.sh.
source "$_GATES_CI_LIB_DIR/command-intent-bound.sh" || return 1
source "$_GATES_CI_LIB_DIR/command-intent-fast.sh" || return 1

# _ci_part <command> <status|intent|flat> — see command-intent-rules.awk.
# Each pass is read once per command, not once per pattern.
_ci_part() {
  _ci_part_set "$1" "$2"
  printf '%s' "$_CI_PART_OUT"
}
# _ci_part_set <command> <status|intent|flat|skel|legacy> — sets _CI_PART_OUT, cached per command.
_ci_part_set() {
  local k="_CI_KEY_$2" v="_CI_VAL_$2" d="$_GATES_CI_LIB_DIR" out
  if [ "${!k-}" != "$1" ] || [ -z "${!v+x}" ]; then
    case "$2" in
      skel) out=$(_ci_awk "$1" -f "$d/command-skeleton.awk") ;;
      legacy) out=$(_ci_awk "$1" -v HERESTRING_AS_HEREDOC=1 -f "$d/command-skeleton.awk") ;;
      *) out=$(_ci_awk "$1" -v PART="$2" -f "$d/command-intent-expand.awk" -f "$d/command-intent-words.awk" -f "$d/command-intent-rules.awk") ;;
    esac
    printf -v "$v" '%s' "$out"
    printf -v "$k" '%s' "$1"
  fi
  _CI_PART_OUT="${!v}"
}

# _ci_unread — 0 (and sets _CI_KIND, _CI_REASON) when _CI_PART_OUT is a sentinel: the deadline passed
# (not-checked) or a work or processor-time limit was hit (too-complex).
_ci_unread() {
  case "$_CI_PART_OUT" in
    "$_CI_UNREAD") _ci_set_kind not-checked ;;
    "$_CI_COMPLEX") _ci_set_kind too-complex ;;
    *) return 1 ;;
  esac
  return 0
}

# Sets _CI_VERDICT (execute | mention | none | ambiguous), _CI_KIND and _CI_REASON (why, when ambiguous), and
# _CI_TIER (plain | inert | full). Not run in a subshell, so gate_intent can name the reason (P3).
# A fast tier (command-intent-fast.sh) answers first, in-process; the size bound comes before it so a tier's
# answer is always the full classifier's.
_ci_classify() {
  _CI_KIND=""; _CI_TIER="full"
  if [ "${#1}" -gt "$_CI_MAX_BYTES" ]; then
    _CI_VERDICT="ambiguous"; _ci_set_kind too-complex
  elif ! _ci_fast_plain "$1" "$2"; then
    _ci_classify_full "$1" "$2"
  fi
}

# The full classifier (four bounded awk passes) lives in command-intent-full.sh.
source "$_GATES_CI_LIB_DIR/command-intent-full.sh" || return 1

# classify_command <raw-command> <extended-regex-pattern>
# Echoes exactly one of: execute | mention | none | ambiguous
#   execute   - the pattern matches outside any inert quoted/heredoc region,
#               or inside code an interpreter runs (above):
#               this command really does the thing.
#   mention   - the pattern matches ONLY inside an inert quoted/heredoc
#               region: a payload, citation, or embedded doc talking ABOUT
#               the thing, not doing it.
#   none      - the pattern doesn't match anywhere, mention or otherwise.
#   ambiguous - quoting/heredoc structure couldn't be resolved, or an
#               interpreter is fed code that cannot be read;
#               callers MUST gate on this (P1/P3), never read it as "no match".
# BOTH searches below use a HERESTRING, never `echo "$x" | grep -q`.
#
# This file sets no shell options of its own, but it is SOURCED by gate scripts
# that set `set -euo pipefail` (both general-gates gates do). A sourced function
# runs under the CALLER's options (verified empirically, not inferred), so the
# piped form inverted under them.
#
# Mechanism: `grep -q` exits the instant it matches, `echo` is still writing,
# `echo` dies of SIGPIPE, and pipefail surfaces 141 for the pipeline. A MATCH
# therefore returned non-zero — indistinguishable from NO MATCH. It bites only
# once the writer outruns the 64KB pipe buffer, so every small fixture passed:
# measured on this machine, ~70KB is a coin flip and >=150KB inverts every time.
#
# Both sites failed OPEN, which is why this one mattered: a >64KB command that
# really performs the action was classified "none" (first search) or "mention"
# (second), and the calling gate no-opped via `|| exit 0`. That is a false
# negative, which P1 at the top of this file forbids outright.
#
# Padding a command can make an early grep exit break the writer's pipe.
# Under pipefail that can turn a real match into a false negative.
#
# A herestring is a real fd, not a pipe, so `grep -q` closing early has nothing
# to SIGPIPE. Do not "simplify" either of these back into a pipe.
classify_command() {
  _ci_classify "$1" "$2"
  echo "$_CI_VERDICT"
}

# gate_intent <raw-command> <extended-regex-pattern> [<description-for-the-ambiguity-message>]
# Returns 0 (true) iff the command really performs the action <pattern>
# describes — the gate calling this should proceed with ITS OWN checks.
# Returns 1 (false) iff the command doesn't (no match, or mention-only) — the
# gate calling this should no-op, same as the old `... || exit 0` idiom.
# Exits 2 directly, with a BLOCKED message naming the reason and the remedy
# (P3), if the command is ambiguous — this is NOT a return value, because
# ambiguity is not something a caller may treat as false (P1 dominates: an
# unclear command is gated, not passed).
gate_intent() {
  local what="${3:-this action}"
  _ci_classify "$1" "$2"
  case "$_CI_VERDICT" in
    execute) return 0 ;;
    mention | none) return 1 ;;
    ambiguous)
      # the text depends on WHY (structure, too-complex, not-checked): see _ci_refusal_message.
      echo "$(_ci_refusal_message "$what")" >&2
      exit 2
      ;;
  esac
}

# gate_cmd_mentions <command> <literal>...
# A cheap pre-filter for the identity lookup (a gate reads who the session is only when the command could
# be its trigger). Returns 0 when any literal appears in the command text, with quotes and backslashes
# removed so a split word ("g''it") still shows. It never decides a gate: a gate that gets 0 still runs
# its own gate_intent. Returns 1 only when the command cannot possibly match, so the gate exits 0.
gate_cmd_mentions() {
  local cmd="$1"
  shift
  # the inert tier decides in-process, with no awk and no child process. Anything else (an oversize
  # command, text that can expand into a trigger word, or a word that runs code) could be the trigger,
  # so it reaches the gate's own gate_intent, which decides or refuses it with the reason. The old fallback here
  # read the words of `c$()ommit` and `$'comm\x69t'` as not mentioning `commit`, and passed them.
  if [ "${#cmd}" -le "$_CI_MAX_BYTES" ] && _ci_is_inert "$cmd" && ! _ci_names_literal "$cmd" "$@"; then
    return 1
  fi
  return 0
}

# require_parseable_command
# Reads the PreToolUse hook JSON from stdin and echoes .tool_input.command.
# Exits 3, with a one-line reason on standard error, when the gate cannot decide: no jq, no awk, an awk program
# file that is not there, or a payload that is not JSON. Exit 3 is not a refusal: guard-run.sh turns it into a
# refusal of a command that could be the kind this gate guards, and lets every other command go ahead. An
# unreadable command is still ambiguity and ambiguity still gates, but the launcher decides which commands
# that can be (the old exit 2 here refused every command, including the one that would repair the gate).
# A payload that DOES parse but has no tool_input.command (e.g. a non-Bash
# tool call) still yields an empty string here, same as before — that is a
# real, resolvable answer ("no command"), not ambiguity.
require_parseable_command() {
  local raw out f
  raw=$(cat)
  command -v jq >/dev/null 2>&1 || { echo "jq is not installed, so this gate cannot read the command it is asked about" >&2; exit 3; }
  command -v awk >/dev/null 2>&1 || { echo "awk is not installed, so this gate cannot classify the command it is asked about" >&2; exit 3; }
  for f in command-skeleton.awk command-intent-expand.awk command-intent-words.awk command-intent-rules.awk; do
    [ -r "$_GATES_CI_LIB_DIR/$f" ] || { echo "the gate's awk program file is missing or unreadable: $_GATES_CI_LIB_DIR/$f" >&2; exit 3; }
  done
  if ! out=$(printf '%s' "$raw" | jq -r '.tool_input.command // ""' 2>/dev/null); then
    echo "this hook's own input is not JSON, so the command about to run is unknown" >&2
    exit 3
  fi
  printf '%s' "$out"
}
