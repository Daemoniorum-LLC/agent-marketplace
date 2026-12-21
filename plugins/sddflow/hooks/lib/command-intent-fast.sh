# the classifier's fast tiers, its three kinds of "ambiguous", and its measurements. Sourced by
# lib/command-intent.sh. Everything here is pure bash: no child process, no network.
#
# THE SAFETY RULE. A fast tier is an optimisation, never a policy. For every command a tier answers, its answer
# equals the full classifier's. command-intent.fast.test.ts proves it over the classifier's own test tables and a
# generated corpus. A tier is narrow on purpose: a command that fits neither just takes the full path.
#
#   plain  only ordinary word characters, single spaces. No quote, backslash, `$`, backtick, brace, glob, pipe,
#          redirect, separator or newline, and no word that runs code. What the shell runs is exactly the text.
#   inert  nothing that can produce or run text that is not on the line: no `$`, backtick, brace, `<<`, `<(`, `>(`,
#          line continuation, and no word that runs code. If, with quotes and backslashes removed, none of the
#          gate's trigger words appears, the gate's action cannot be on the line.

# A plain command: words of these characters, one space apart, none leading or trailing (the full reader joins
# words with one space, so `git  push` and ` git push` must not be judged on their raw text).
_CI_PLAIN_RE='^[A-Za-z0-9_.:/=@+-]+( [A-Za-z0-9_.:/=@+-]+)*$'
# A word that runs code or reads code from somewhere else. Mirrors command-intent-rules.awk (process_cmd, do_url).
# `-K`, `--config` and `--split-string` are the curl and env options that take their input from stdin.
_CI_CODE_WORD_RE='(^|[^A-Za-z0-9_.-])(sh|bash|zsh|dash|ksh|csh|tcsh|fish|ash|eval|source|exec|xargs|env|trap|python[0-9.]*|node|nodejs|perl|ruby|php|lua|deno|bun|busybox|-K|--config|--split-string)([^A-Za-z0-9_.-]|$)'
_CI_DOT_WORD_RE='(^|[[:space:]])\.([[:space:]]|$)'

# _ci_runs_code <command> — 0 when a word could run or read code (so no fast tier may answer).
# It looks at the raw text AND the text with backslash-newlines, quotes and backslashes removed, so a split
# word (`bas''h`, `bas\h`) still shows as the word it will become.
_ci_runs_code() {
  local flat="$1"
  [[ $1 =~ $_CI_CODE_WORD_RE ]] || [[ $1 =~ $_CI_DOT_WORD_RE ]] && return 0
  flat="${flat//\\$'\n'/}"
  flat="${flat//[\'\"\\]/}"
  [[ $flat =~ $_CI_CODE_WORD_RE ]] || [[ $flat =~ $_CI_DOT_WORD_RE ]]
}

# _ci_is_plain <command> — 0 when the command is plain.
_ci_is_plain() {
  [[ $1 =~ $_CI_PLAIN_RE ]] && ! _ci_runs_code "$1"
}

# _ci_is_inert <command> — 0 when nothing on the line can produce or run text that is not on the line.
_ci_is_inert() {
  local c="$1"
  case "$c" in
    *'$'* | *'`'* | *'{'* | *'}'* | *'<<'* | *'<('* | *'>('* | *'\'$'\n'*) return 1 ;;
  esac
  ! _ci_runs_code "$c"
}

# _ci_names_literal <command> <literal>... — 0 when any literal is in the command with quotes and backslashes
# removed, so a split word (`g''it`) still shows.
_ci_names_literal() {
  local flat="$1" w
  flat="${flat//\\$'\n'/}"   # a backslash-newline continuation joins the words around it
  flat="${flat//[\'\"\\]/}"
  shift
  for w in "$@"; do
    case "$flat" in *"$w"*) return 0 ;; esac
  done
  return 1
}

# _ci_fast_plain <command> <ERE> — for a plain command, sets _CI_VERDICT (execute | none) and returns 0.
# Returns 1 when the command is not plain, or the pattern is not one bash's regex engine reads.
_ci_fast_plain() {
  local rc
  _ci_is_plain "$1" || return 1
  [[ $1 =~ $2 ]] && rc=0 || rc=$?
  case "$rc" in
    0) _CI_VERDICT="execute" ;;
    1) _CI_VERDICT="none" ;;
    *) return 1 ;;
  esac
  _CI_TIER="plain"
  return 0
}

# Kinds of ambiguity (spec 2): structure and too-complex are about the command; not-checked is about the machine.
# _ci_set_kind <structure|too-complex|not-checked> [<structure reason>] sets _CI_KIND and _CI_REASON.
_ci_set_kind() {
  _CI_KIND="$1"
  case "$1" in
    too-complex) _CI_REASON="it is over the gate's size or nesting limit" ;;
    not-checked) _CI_REASON="the machine was too busy to check it in time" ;;
    *) _CI_REASON="${2:-its quoting or heredoc structure is ambiguous}" ;;
  esac
}

# _ci_status_kind <status> — the kind for a `hard:<reason>` status: a depth, alternatives or work limit is
# too-complex; anything else (an interpreter fed code that cannot be read) is structure.
_ci_status_kind() {
  case "$1" in
    *"deeper than"* | *"more than 64"* | *"work limit"*) _ci_set_kind too-complex ;;
    *) _ci_set_kind structure "${1#hard:}" ;;
  esac
}

# _ci_refusal_message <what> — the text a refusal gives a session (spec 3.3). not-checked never says the command
# is at fault and never asks for it to be simplified (I5).
_ci_refusal_message() {
  local what="$1"
  case "${_CI_KIND:-structure}" in
    not-checked)
      printf '%s' "BLOCKED: The machine was too busy to check this command in time. Nothing is wrong with the command. Retry."
      ;;
    too-complex)
      printf '%s' "BLOCKED: could not check whether this command performs $what — it is over the gate's size or nesting limit, and by policy an unclear command is gated rather than assumed safe. Split it into smaller commands, or put it in a file and run that. If it does perform $what, this gate's own requirements still apply."
      ;;
    *)
      printf '%s' "BLOCKED: could not reliably tell whether this command performs $what — $_CI_REASON, and by policy an unclear command is gated rather than assumed safe. This is not a refusal of your work: if this command genuinely does not perform $what, simplify it (avoid an unterminated quote or heredoc; run the code directly or from a file rather than feeding it to an interpreter from a pipe or a variable) and retry; if it does perform $what, this gate's own requirements still apply."
      ;;
  esac
}
