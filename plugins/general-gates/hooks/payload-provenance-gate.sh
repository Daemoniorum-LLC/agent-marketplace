#!/bin/bash
# PreToolUse (Bash). Shared temporary files can be overwritten by another
# session. For literal curl body paths under a temporary root, check that
# the scratchpad path contains the calling session's ID.
#
# Limits of this check
#   * A path assembled in a shell variable — `F=/tmp/merge.json; curl -d @"$F"`
#     — is out of declared scope, the same hole every command-string gate has
#     (the tmux-destructive gate cannot see `T=kill-server; tmux $T` either).
#     Narrowing to literal temp-root paths is what keeps this gate from
#     refusing every legitimate `@"$payload"` an agent writes.
#   * Other tools, redirects, and request bodies outside curl's @-file syntax.
#   * `-d $'@/tmp/x'` — ANSI-C quoting around the operand. The trigger below
#     tolerates at most one ordinary quote between the flag and the `@`, and
#     `$'` is two characters. Widening it to "any two characters" would drag
#     `-d "user@example.com"` into the ambiguity bail's blast radius, which is
#     a worse trade for a form nobody writes. Named, not silently absent.
#   * A body built by COMMAND SUBSTITUTION from a shared temp file —
#     `--data "$(jq -Rs '{body: .}' < /tmp/x.md)"`. Same hazard, different
#     syntax; widening this gate's regex to cover it is a separate change.
#   * A cross-session POST that never touches a file at all. Only a check at
#     the receiving service closes that, at the destination rather than the
#     source.
set -euo pipefail

# Stand down entirely when this gate's own toggle is off in gates.json —
# before this script reads its input.
source "$(dirname "${BASH_SOURCE[0]}")/lib/gate-enabled.sh" || { echo "a library of this gate did not load (missing, or it does not parse): lib/gate-enabled.sh" >&2; exit 3; }
gate_enabled_or_exit

source "$(dirname "${BASH_SOURCE[0]}")/lib/command-intent.sh" || { echo "a library of this gate did not load (missing, or it does not parse): lib/command-intent.sh" >&2; exit 3; }
# For command_skeleton_dequoted only — the quote-preserving twin of
# command_skeleton, which lives there because lib/gated-repo.sh was its first
# caller (it reads the argument of a `cd`). Sourcing is idempotent: that file
# defines functions and one path variable, and sources command-intent.sh
# itself. Six other gates here already source it for the same reason.
source "$(dirname "${BASH_SOURCE[0]}")/lib/gated-repo.sh" || { echo "a library of this gate did not load (missing, or it does not parse): lib/gated-repo.sh" >&2; exit 3; }

# The hook payload is read ONCE and kept: this gate needs `.session_id` as well
# as `.tool_input.command`, and require_parseable_command consumes stdin.
PAYLOAD=$(cat)

# Reuse the shared reader rather than re-deriving it, so an unparseable payload
# still fails CLOSED with the lib's own message. It exits 2 from inside the
# pipeline's subshell, so the status is captured and re-raised rather than
# being flattened to 1 by `set -e`.
set +e
CMD=$(printf '%s' "$PAYLOAD" | require_parseable_command)
RC=$?
set -e
[ "$RC" -eq 0 ] || exit "$RC"

# curl's flags that make the request body the CONTENTS OF A FILE named after an
# `@`. Derived from `curl --help all` (8.5.0) and deliberately NOT exhaustive
# over "flags containing the word data":
#
#   --data-raw     EXCLUDED. It is the one member of the family that does NOT
#                  interpret `@` — `--data-raw @/tmp/x` sends the 11 literal
#                  characters. Gating it would refuse a command that reads no
#                  file at all, and would teach that this gate is noise.
#   --data-urlencode  EXCLUDED. Its `@` form is `name@file`, a FIELD, not the
#                  whole body, and it is vanishingly rare here. Stated rather
#                  than silently omitted.
#   -F/--form      EXCLUDED. Multipart uploads are a different shape and no
#                  endpoint this gate guards takes one.
#
# The short form allows a leading flag cluster (`-sSd @f` is what curl really
# accepts) — costing at most a pointless extra parse on an unrelated `-ld`,
# which then finds no `@` and exits 0.
BODY_OPT='(-[a-zA-Z]*d|--data|--data-binary|--data-ascii|--json)'

# THE TRIGGER, and why it carries the `@` when the COUNT below deliberately
# does not.
#
# A first draft triggered on the bare flag — `-d` with any separator after it.
# That is far too wide, and it bit inside an hour: `classify_command` bails to
# `ambiguous` (correctly) whenever a `$(...)` or `${...}` sits inside a
# double-quoted region, so ANY command that happened to contain `-d` somewhere
# AND used a command substitution was refused by this gate — twice, in this
# gate's own authoring session, on commands that read no file at all. A gate
# that cries wolf on unrelated work is a gate someone switches off, and then
# the failure it exists for is live again.
#
# So the trigger requires the shape that actually reads a file: a body flag,
# then optionally a separator, then optionally ONE quote, then `@`. The quote
# is what keeps `--data-binary "@/tmp/x.json"` in scope; without it the raw
# text does not match and the gate never wakes up.
TRIGGER_RE="(^|[[:space:]])${BODY_OPT}([[:space:]]+|=)?['\"]?@"

# The shared classifier (not reimplemented here), but the four outcomes
# are handled explicitly rather than through `gate_intent ... || exit 0`,
# because for THIS gate "mention" is not a safe exit. The stripping skeleton
# replaces an inert quoted region with <Q>, so the perfectly real
# `--data-binary "@/tmp/x.json"` is indistinguishable from prose at this stage
# — reading it as a mention and exiting 0 would be the false negative the gate forbids
# forbids. `none` is a sound cheap exit (a file-body read always carries a
# literal `@`), `ambiguous` gates (by policy), and everything else falls through to
# the skeleton analysis below, which is what actually decides.
case "$(classify_command "$CMD" "$TRIGGER_RE")" in
  none)
    exit 0
    ;;
  ambiguous)
    echo "BLOCKED: this command looks like it reads an HTTP request body from a file, but its quoting or heredoc structure could not be resolved, so where that body comes from is unknown — and by policy an unclear command is gated rather than assumed safe. Simplify the quoting (avoid an unterminated quote, a stacked heredoc, or a command substitution inside a double-quoted argument on this line) and retry." >&2
    exit 2
    ;;
esac

SKEL=$(command_skeleton "$CMD")
DEQ=$(command_skeleton_dequoted "$CMD")
if [ "$DEQ" = "GATE-AMBIGUOUS" ]; then
  echo "BLOCKED: could not resolve this command's quoting well enough to tell where its request body comes from, and by policy an unclear command is gated rather than assumed safe. Simplify the quoting and retry." >&2
  exit 2
fi

# WHICH SKELETON TO READ THE OPERAND OUT OF — the crux of this gate.
#
# The STRIPPING skeleton replaces inert quoted content with <Q>, which is what
# makes a MENTION invisible. That is what we want for deciding whether a body
# flag is real... and it also throws away the path in the perfectly ordinary
# `--data-binary "@/tmp/x.json"`.
#
# The DEQUOTED skeleton keeps quoted content, so it can read that path — but it
# also re-exposes a mention. `curl -d '{"body":"... --data-binary @/tmp/x ..."}'`
# is not hypothetical: it is how this very ticket's own Doc gets posted, and a
# gate that blocks its own write-up would be turned off within the hour.
#
# So: COUNT the real body flags in each. Dequoting can only ever ADD one (a
# flag that was hiding inside a quoted region), never remove one — the same
# argument lib/gated-repo.sh makes for `cd`. Equal counts prove nothing came
# out of a quoted region, and the dequoted skeleton is safe to read. Unequal
# counts mean something did, so fall back to the stripping skeleton, which
# still sees every unquoted `@path`.
#
# COUNTED ON THE BARE FLAG, NOT THE TRIGGER'S `@` SHAPE. This is the one place
# the wide pattern is the right one, and it is load-bearing: in the real quoted
# form the stripping skeleton holds `-d <Q>`, which carries no `@` at all, so
# counting the `@` shape would score it 0 against the dequoted skeleton's 1,
# call it a mention, and let `--data-binary "@/tmp/merge.json"` straight
# through. The bare flag survives stripping, so the two skeletons are
# comparable.
#
# TOKENISED rather than matched in place: `grep -oE` with a leading
# `(^|[[:space:]])` consumes the separator it matched, so back-to-back flags
# (`-d @a -d @b`) can undercount — and an undercount that lands differently on
# the two skeletons would pick the wrong source.
count_opts() {
  tr -s '[:space:]' '\n' <<<"$1" | grep -cE "^${BODY_OPT}([=@]|\$)" || true
}
N_SKEL=$(count_opts "$SKEL")
N_DEQ=$(count_opts "$DEQ")
if [ "$N_SKEL" = "$N_DEQ" ]; then SRC="$DEQ"; else SRC="$SKEL"; fi

# `<flag> @path` and the attached `<flag>@path` / `<flag>=@path` forms.
SPACED_RE="(^|[[:space:]])${BODY_OPT}[[:space:]]+@[^[:space:]]+"
ATTACHED_RE="(^|[[:space:]])${BODY_OPT}(=|)@[^[:space:]]+"

# A shell word ends at the first unquoted metacharacter, and `[^[:space:]]+`
# above does not know that. Found by LIVE VERIFICATION, not by a unit test:
# the real hook fired on `curl ... --data-binary @/tmp/lr243-live-probe.json;`
# and reported the path as `/tmp/lr243-live-probe.json;` — semicolon included.
# Cosmetic on a refusal, but the same greed would carry `&&`, a closing paren,
# or a following command into the path this gate then reasons about, so the
# operand is truncated at the first terminator instead.
#
# The backtick is deliberately NOT in this class: it must stay IN the path so
# the unresolvable-expansion check below sees it and refuses, rather than being
# quietly trimmed into a path that looks resolvable.
WORD_END='[;&|()<>"'"'"']'

# Everything from the `@` onwards, one path per line. `|| true` because grep
# exits 1 on no match and this script runs under `set -e`.
OPERANDS=$(
  {
    grep -oE "$SPACED_RE" <<<"$SRC" || true
    grep -oE "$ATTACHED_RE" <<<"$SRC" || true
  } | sed -E 's/^.*@//' | sed -E "s/${WORD_END}.*\$//" | sort -u
)

[ -n "$OPERANDS" ] || exit 0

SESSION_ID=$(printf '%s' "$PAYLOAD" | jq -r '.session_id // ""' 2>/dev/null || echo "")

# The remedy, named concretely. Prefer the scratchpad that REALLY EXISTS for
# this session — globbed, not constructed, so the message cannot describe a
# directory Claude Code does not actually use. The constructed fallback is for
# the case where it has not been created yet.
scratchpad_hint() {
  local found
  if [ -n "$SESSION_ID" ]; then
    for found in "${TMPDIR:-/tmp}"/claude-*/*/"$SESSION_ID"/scratchpad /tmp/claude-*/*/"$SESSION_ID"/scratchpad; do
      [ -d "$found" ] && { echo "$found"; return 0; }
    done
    echo "your session's own scratchpad — the directory whose path contains $SESSION_ID"
    return 0
  fi
  echo "your session's own scratchpad directory"
}

WHY="The request body determines which action the service performs."

refuse() {
  cat >&2 <<MSG
BLOCKED: this command reads its request body from
  $1
$2

Another session could overwrite a shared file before curl reads it. $WHY

Write the payload under YOUR OWN session scratchpad and name the path
literally on the command line:

  $(scratchpad_hint)/payload.json

That path contains this session's own id, which is what makes the body
attributable — and this gate checks it, so it is no longer only a convention.
MSG
  exit 2
}

UUID_RE='[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'

# A HERESTRING, not a pipe — and this one is load-bearing beyond the SIGPIPE
# reason given in lib/command-intent.sh. `refuse` ends in
# `exit 2`, and a piped `while` body runs in a SUBSHELL: the exit would end
# only that subshell, the loop would finish, and the script would fall through
# to its own `exit 0`. The gate would refuse nothing while looking like it
# worked. Do not "simplify" this into `printf ... | while`.
while IFS= read -r path; do
  [ -n "$path" ] || continue

  # IN SCOPE: the shared temp roots, where any session on this machine can
  # write. A body file anywhere else (the repo, $HOME, a mounted volume) is not
  # what this gate is about and is passed through — see the header's
  # "WHAT THIS DOES NOT COVER".
  case "$path" in
    /tmp/?* | /var/tmp/?* | /dev/shm/?*) ;;
    '$TMPDIR'* | '${TMPDIR}'*)
      refuse "$path" "which is under a shared temp directory named by an environment variable this gate cannot expand, so whether it is yours is unanswerable — and an unanswerable question gates rather than passes (by policy)."
      ;;
    *) continue ;;
  esac

  # A literal temp path carrying a live expansion: really in scope, and really
  # unresolvable. Same verdict, different sentence.
  if grep -qE '[$`]' <<<"$path"; then
    refuse "$path" "which is under a shared temp directory, and contains a shell expansion this gate cannot resolve — so whether it is yours is unanswerable, and an unanswerable question gates rather than passes (by policy)."
  fi

  # `..` can climb out of the scratchpad into a peer's. Refuse rather than
  # normalise: the file need not exist yet, so there is nothing to resolve
  # against, and a path that argues about its own segments is not evidence.
  case "/$path/" in
    */../*)
      refuse "$path" "which climbs out of its own directory with \`..\`, so the file it finally names cannot be attributed to this session."
      ;;
  esac

  if [ -z "$SESSION_ID" ]; then
    refuse "$path" "which is under a shared temp directory — but this hook's payload carried no \`session_id\`, so there is nothing to check the path against. Refusing rather than passing on an unknown."
  fi

  # THE CHECK. The session id as a whole path SEGMENT — a substring match would
  # accept `/tmp/<sid>-notes/` and, worse, `/tmp/x/<other-sid>/` never contains
  # ours anyway, so the segment form is both stricter and simpler.
  case "/$path" in
    */"$SESSION_ID"/*) continue ;;
  esac

  if grep -qE "$UUID_RE" <<<"$path"; then
    refuse "$path" "which is inside another session's scratchpad. Its name is unique and unguessable and that is not the point: a unique path nobody verifies is still trust-by-convention, and this one verifiably is not yours."
  fi

  refuse "$path" "which is a shared temp path any other session on this machine can write to."
done <<<"$OPERANDS"

exit 0
