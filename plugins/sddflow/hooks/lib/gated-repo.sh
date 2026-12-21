# Resolve the repository the gated Git command will use. A session's starting
# directory can differ from the target of a push or commit. Start at the
# hook's working directory and apply relocations such as an inline cd or git -C.
# Callers check scope and intent first. Refuse unresolved relocations so a
# check cannot silently use another repository's history.

_GATES_GR_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# command-intent.sh defines command_skeleton() and gate_intent(). Sourcing it
# here is idempotent (it only defines functions and one path variable), so a
# caller that already sourced it is unaffected, and one that sources only this
# file still gets a working command_skeleton.
# shellcheck source=/dev/null
source "$_GATES_GR_LIB_DIR/command-intent.sh" || return 1

# The DEQUOTED skeleton: the same hardened quote/heredoc state machine
# command_skeleton uses, but inert quoted content is kept verbatim rather than
# replaced by <Q>. Needed because `cd "/abs/path"` is an entirely ordinary way
# to write a relocation and <Q> throws the path away. NEVER used to classify
# intent — see command-skeleton.awk's own KEEP_INERT note for why that
# distinction is load-bearing.
command_skeleton_dequoted() {
  printf '%s' "$1" | awk -v RS='\0' -v KEEP_INERT=1 -f "$_GATES_GR_LIB_DIR/command-skeleton.awk"
}

# Splits a command into segments at the separators that can start a new
# command word. Deliberately crude: it runs over a SKELETON, where quoted and
# heredoc regions have already been neutralised or accounted for, so a
# separator seen here is a real one.
_gr_segments() {
  printf '%s\n' "$1" | sed -E 's/(\|\||&&|;;|;|\||\(|\)|\{|\}|&)/\n/g'
}

# Strips the prefixes that can legally sit between a segment boundary and the
# actual command word — shell keywords, a leading `!`, `time`, and any number
# of `VAR=value` assignments — then echoes what is left. Anything not
# recognised is left alone, so an unexpected prefix simply means the segment
# is not seen as a `cd`/`git` (a miss, never a wrong directory).
_gr_strip_prefixes() {
  local seg="$1"
  # shellcheck disable=SC2086 # deliberate word-splitting; the skeleton is not a path
  set -- $seg
  while [ "$#" -gt 0 ]; do
    case "$1" in
      if | then | else | elif | while | until | do | done | fi | '!' | time | nohup | exec | command | builtin) shift ;;
      *=*) shift ;; # a leading VAR=value assignment
      *) break ;;
    esac
  done
  echo "$*"
}

# Drops redirection tokens, which are not operands. Without this, `cd /x 2>&1`
# reads as a `cd` with two operands and is refused as unreadable — a redirect
# is common enough after a directory change that refusing it would be a real
# regression, and dropping it cannot change WHICH directory is named.
# `2>&1` arrives here already split into `2>` and `1` by _gr_segments (which
# breaks on `&`), so an operator with nothing after its own characters also
# consumes the following word.
_gr_strip_redirections() {
  local out=() w
  # shellcheck disable=SC2086
  set -- $1
  while [ "$#" -gt 0 ]; do
    w="$1"
    case "$w" in
      [0-9]*'>'* | [0-9]*'<'* | '>'* | '<'* | '&>'*)
        case "$w" in
          *'>' | *'<' | *'>&' | *'>>') shift 2 2>/dev/null || shift ;; # operator alone: its target is the next word
          *) shift ;;
        esac
        continue
        ;;
    esac
    out+=("$w")
    shift
  done
  echo "${out[*]}"
}

# Echoes the words of a segment that are relevant to relocation, in the form
# "<kind> <arg…>":
#   cd <target>       — a relocation with exactly one resolvable operand
#   cd! <words…>      — a relocation this file will not read (see below)
#   gitc <dir> <rest…> — `git -C <dir> …`
#   git <rest…>       — a plain git invocation
#   ""                — anything else
#
# `cd!` exists for one specific hazard. The dequoted skeleton emits quoted
# content space-padded and unquoted, so `cd "/path with space"` arrives here as
# four words and a naive read would take `/path` — a DIFFERENT directory that
# could well exist. Since resolving to the wrong existing directory is the
# exact defect this file closes, an operand count other than one is treated
# as unreadable rather than approximated. `cd` with no operand is $HOME, which
# is a real answer and is kept.
_gr_classify_segment() {
  local stripped dir
  stripped=$(_gr_strip_redirections "$(_gr_strip_prefixes "$1")")
  [ -z "$stripped" ] && return 0
  # shellcheck disable=SC2086
  set -- $stripped
  case "$1" in
    cd | pushd)
      shift
      case "$#" in
        0) echo "cd $HOME" ;;
        1) echo "cd $1" ;;
        *) echo "cd! $*" ;;
      esac
      ;;
    git)
      shift
      if [ "${1:-}" = "-C" ]; then
        dir="${2:-}"
        [ -z "$dir" ] && { echo "cd! git -C with no directory"; return 0; }
        shift
        shift
        echo "gitc $dir $*"
      else
        echo "git $*"
      fi
      ;;
  esac
}

# Counts the segments that could RELOCATE a git call — a `cd`/`pushd`, or a
# `git -C`. Compared between the stripping and dequoting skeletons: dequoting
# can only ever ADD an apparent relocation (a quoted mention of `cd` that the
# stripping skeleton correctly hid), never remove one, so equal counts prove
# no phantom relocation is being read out of a quoted payload.
_gr_count_relocators() {
  local seg kind count=0
  while IFS= read -r seg; do
    kind=$(_gr_classify_segment "$seg")
    case "$kind" in
      cd\ * | 'cd!'\ * | gitc\ *) count=$((count + 1)) ;;
    esac
  done < <(_gr_segments "$1")
  echo "$count"
}

# _gr_resolve_path <base-dir> <token>
# Echoes the absolute, symlink-resolved directory <token> names when evaluated
# from <base-dir>. Returns 1 — never a guess — for anything whose value this
# file cannot know: an unexpanded variable, a command substitution, a glob, or
# `cd -` (the shell's previous directory, which lives in a shell this process
# is not).
#
# `$HOME`/`${HOME}`/`~` ARE expanded: HOME is this process's own environment,
# not an inference, and a home-relative path is far too common to refuse.
_gr_resolve_path() {
  local base="$1" tok="$2" p
  case "$tok" in
    - | --) return 1 ;;
  esac
  case "$tok" in
    '~') tok="$HOME" ;;
    '~/'*) tok="$HOME/${tok#\~/}" ;;
    '$HOME') tok="$HOME" ;;
    '$HOME/'*) tok="$HOME/${tok#\$HOME/}" ;;
    '${HOME}') tok="$HOME" ;;
    '${HOME}/'*) tok="$HOME/${tok#\$\{HOME\}/}" ;;
  esac
  case "$tok" in
    *'$'* | *'`'* | *'*'* | *'?'* | *'['*) return 1 ;;
  esac
  case "$tok" in
    /*) p="$tok" ;;
    *) p="$base/$tok" ;;
  esac
  [ -d "$p" ] || return 1
  (cd "$p" 2>/dev/null && pwd -P) || return 1
}

# gated_git_dir <raw-command> <extended-regex-for-the-gated-git-verb>
# Echoes the absolute directory the gated git command will run in.
# On failure echoes `!<code>|<detail>` and returns 1. Codes:
#   !ambiguous   — quoting/heredoc structure could not be resolved at all
#   !phantom     — a quoted region contains what looks like a relocation, so
#                  the real ones cannot be told from the mentioned ones
#   !unresolved  — a relocation target this file cannot evaluate
#   !split       — the command runs the gated action in two different
#                  directories, so there is no single answer
# A target naming a directory that does not exist is reported as !unresolved
# too: "I cannot evaluate this path" and "this path is not there" are the same
# fact from this function's position, and both refuse.
gated_git_dir() {
  local cmd="$1" pattern="$2"
  local skel deq n_skel n_deq

  skel=$(command_skeleton "$cmd")
  [ "$skel" = "GATE-AMBIGUOUS" ] && { echo '!ambiguous|'; return 1; }
  deq=$(command_skeleton_dequoted "$cmd")
  [ "$deq" = "GATE-AMBIGUOUS" ] && { echo '!ambiguous|'; return 1; }

  n_skel=$(_gr_count_relocators "$skel")
  n_deq=$(_gr_count_relocators "$deq")
  if [ "$n_skel" != "$n_deq" ]; then
    echo "!phantom|$n_deq quoted-or-real vs $n_skel real"
    return 1
  fi

  # Nothing in the command relocates anything: the git verb runs where the
  # shell already is, and the hook's cwd IS that directory (verified live —
  # see this file's header). That is an ANSWER, not an unknown, so it must not
  # refuse: every correctly-configured session pushing from its own lane
  # arrives here.
  if [ "$n_skel" = "0" ]; then
    printf '%s' "$PWD"
    return 0
  fi

  local dir="$PWD" seg kind target rest hit="" resolved
  while IFS= read -r seg; do
    kind=$(_gr_classify_segment "$seg")
    case "$kind" in
      'cd!'\ *)
        echo "!unresolved|${kind#cd! }"
        return 1
        ;;
      cd\ *)
        target="${kind#cd }"
        resolved=$(_gr_resolve_path "$dir" "$target") || {
          echo "!unresolved|$target"
          return 1
        }
        dir="$resolved"
        ;;
      gitc\ * | git\ *)
        if [ "${kind%% *}" = "gitc" ]; then
          rest="${kind#gitc }"
          target="${rest%% *}"
          rest="${rest#"$target"}"
        else
          target=""
          rest="${kind#git}"
        fi
        # A second -C, or an explicit --git-dir/--work-tree, redirects git in a
        # way this file does not model. Refuse rather than answer with a
        # directory that is not the one git will actually use.
        case " $rest " in
          *" -C "* | *--git-dir* | *--work-tree*)
            echo "!unresolved|$kind"
            return 1
            ;;
        esac
        # Match the caller's own verb pattern against a NORMALISED invocation,
        # so `git -C <dir> push` is recognised by the same `git[[:space:]]+push`
        # pattern gate_intent already used to decide this command acts at all.
        # herestring, never a pipe — `grep -q` + pipefail returns
        # 141 on a MATCH once the writer outruns the 64KB pipe buffer.
        grep -qE "$pattern" <<<"git$rest" || continue
        if [ -n "$target" ]; then
          resolved=$(_gr_resolve_path "$dir" "$target") || {
            echo "!unresolved|$target"
            return 1
          }
        else
          resolved="$dir"
        fi
        if [ -n "$hit" ] && [ "$hit" != "$resolved" ]; then
          echo "!split|$hit and $resolved"
          return 1
        fi
        hit="$resolved"
        ;;
    esac
  done < <(_gr_segments "$deq")

  # The command relocates, but this scan never matched the gated verb to a
  # segment — the caller's own gate_intent already proved the verb executes,
  # so the two disagree and the directory is not established.
  [ -z "$hit" ] && { echo "!unresolved|the gated command was not matched to a directory"; return 1; }

  printf '%s' "$hit"
}

# require_gated_git_dir <raw-command> <verb-pattern> <human-name-for-the-action>
# Echoes the absolute directory the gated git command will run in, and exits 2
# with a BLOCKED message if it cannot be established (P2) — the same
# "this is not a return value, ambiguity is not something a caller may treat as
# false" contract gate_intent() uses for its own unknown.
require_gated_git_dir() {
  local cmd="$1" pattern="$2" what="${3:-this git command}" out code detail git_err
  if out=$(gated_git_dir "$cmd" "$pattern"); then
    if ! git -C "$out" rev-parse --git-dir >/dev/null 2>&1; then
      # Distinguish a non-repository from other Git errors so the refusal
      # gives the correct remedy. Repeat the query only on failure.
      git_err=$(git -C "$out" rev-parse --git-dir 2>&1 >/dev/null || true)
      case "$git_err" in
        *"not a git repository"*)
          echo "BLOCKED: $what would run in \"$out\", which is not inside a git repository — so this gate has no repository to check and cannot tell whether its requirement applies. Refusing rather than falling back to whatever directory this hook happens to be standing in, which is the defect this file exists to close." >&2
          ;;
        *)
          echo "BLOCKED: $what would run in \"$out\", but git could not tell this gate anything about that directory: \"$git_err\". That is NOT the same fact as \"this is not a git repository\", so this gate cannot rule out that a real push or commit is about to happen unchecked. Refusing rather than passing on an unknown (invariant P2). Run \`git -C \"$out\" status\` by hand to see what git is objecting to, fix it, and retry." >&2
          ;;
      esac
      exit 2
    fi
    printf '%s' "$out"
    return 0
  fi
  code="${out%%|*}"
  detail="${out#*|}"
  case "$code" in
    '!ambiguous')
      echo "BLOCKED: could not resolve which repository $what would run in — the command's quoting or heredoc structure could not be parsed at all, so neither the action nor its directory can be established. An unclear command is gated rather than assumed safe. Simplify the quoting and retry." >&2
      ;;
    '!phantom')
      echo "BLOCKED: could not tell which repository $what would run in — this command mentions a directory change inside a quoted string or heredoc as well as (or instead of) performing one, so the real relocations cannot be told from the quoted ones ($detail). Refusing rather than guessing (invariant P2). Put the git command in its own tool call, or name the repository explicitly with \`git -C <dir>\`, and retry." >&2
      ;;
    '!unresolved')
      echo "BLOCKED: could not resolve which repository $what would run in — this gate cannot evaluate the directory \"$detail\" (an unexpanded variable, a command substitution, a glob, or \`cd -\` names a value that lives in a shell this hook is not). Refusing rather than checking whichever repository this hook happens to be standing in, which is exactly the defect this file exists to close. Write the path literally, or name the repository with \`git -C /absolute/path\`, and retry." >&2
      ;;
    '!split')
      echo "BLOCKED: this command performs $what in more than one repository ($detail), so there is no single repository for this gate to check. Refusing rather than checking one and letting the other through (invariant P2). Split it into one tool call per repository and retry." >&2
      ;;
    *)
      echo "BLOCKED: could not resolve which repository $what would run in ($out). Refusing rather than passing on an unknown (invariant P2)." >&2
      ;;
  esac
  exit 2
}
