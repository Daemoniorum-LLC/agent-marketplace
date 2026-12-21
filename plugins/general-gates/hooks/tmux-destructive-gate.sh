#!/bin/bash
# PreToolUse hook (matcher: Bash). Blocks a destructive tmux verb
# (kill-server/kill-session/kill-window/kill-pane) unless the command names
# its socket explicitly with -L/-S on the command line.
#
# An empty TMUX_TMPDIR or a nonexistent directory can select the default
# socket. Require an explicit target for every destructive command because
# even a single pane or window can belong to another session.
set -euo pipefail

# Stand down entirely when this gate's own toggle is off in gates.json —
# before this script reads its input. See lib/gate-enabled.sh.
source "$(dirname "${BASH_SOURCE[0]}")/lib/gate-enabled.sh" || { echo "a library of this gate did not load (missing, or it does not parse): lib/gate-enabled.sh" >&2; exit 3; }
gate_enabled_or_exit

source "$(dirname "${BASH_SOURCE[0]}")/lib/command-intent.sh" || { echo "a library of this gate did not load (missing, or it does not parse): lib/command-intent.sh" >&2; exit 3; }

cmd=$(require_parseable_command)

# tmux accepts any unambiguous prefix of a command name (`kill-ser` kills the server; measured, tmux 3.4), so a
# verb is any word that is a prefix of kill-server, kill-session, kill-window or kill-pane, one character past
# `kill-` or more, plus the aliases killw and killp. A word tmux would reject as ambiguous (`kill-s`) is refused too.
KILL_VERBS='killw|killp'
for full in kill-server kill-session kill-window kill-pane; do
  for ((len = 6; len <= ${#full}; len++)); do KILL_VERBS="$KILL_VERBS|${full:0:len}"; done
done
DESTRUCTIVE_RE="tmux.*[[:space:]](${KILL_VERBS})([[:space:]]|\$)"

# Mention-vs-execute (a doc body or curl payload citing "tmux kill-server" is
# not a real kill) and ambiguity fail-closed come from the shared
# classifier, not reimplemented here.
gate_intent "$cmd" "$DESTRUCTIVE_RE" "a destructive tmux command (kill-server/kill-session/kill-window/kill-pane)" || exit 0

# From here the command really does invoke a destructive tmux verb
# somewhere. The -L/-S check below is scoped to EACH tmux invocation
# independently, not the whole command line: `curl -sS` is a common
# idiom, so a naive whole-line scan for "-S" would read an
# earlier, unrelated `curl -sS` as license for a bare `tmux kill-server`
# chained after it — exactly the mistake this guard exists to catch.
# Operates on the SKELETON (quotes/heredocs neutralized to <Q>), so a -L/-S
# sitting inside a quoted payload can't manufacture an allow either.
skeleton=$(command_skeleton "$cmd")

found_destructive_segment=0
allowed=1
while IFS= read -r segment; do
  [ -z "$segment" ] && continue
  # Herestring, never a pipe. These two invert fail-CLOSED (the
  # found_destructive_segment guard below catches it), but the shared
  # classifier this gate calls FIRST did not — see lib/command-intent.sh.
  grep -qE "$DESTRUCTIVE_RE" <<<"$segment" || continue
  found_destructive_segment=1
  # A literal -L or -S token belonging to THIS tmux invocation (attached
  # value like -Lfoo or space-separated like -L foo both count).
  if ! grep -qE '(^|[[:space:]])-(L|S)([[:space:]]|$|[^-[:space:]])' <<<"$segment"; then
    allowed=0
  fi
done < <(echo "$skeleton" | grep -oE 'tmux[^;|&]*' || true)

# gate_intent said "execute" but the per-segment split found no segment
# carrying the verb — that is a gap in the split, not proof of safety.
# Safety beats convenience: treat the mismatch as unsafe, same as a real
# missing -L/-S.
# A kill verb that appears only inside code the command runs (bash -c, eval, $( ), text piped to a shell) is
# refused whether or not that nested tmux names its socket: the intent reading lists each nested command on a
# line of its own, so it holds more destructive tmux commands than the top-level reading does.
top_count=$(grep -oE 'tmux[^;|&]*' <<<"$skeleton" | grep -cE "$DESTRUCTIVE_RE" || true)
_ci_part_set "$cmd" intent
read_count=$(grep -oE 'tmux[^;|&]*' <<<"$_CI_PART_OUT" | grep -cE "$DESTRUCTIVE_RE" || true)
nested=0
if [ "$read_count" -gt "$top_count" ] || [ "$found_destructive_segment" = 0 ]; then nested=1; fi
if [ "$found_destructive_segment" = 1 ] && [ "$allowed" = 0 ]; then
  echo "BLOCKED: tmux <verb> without -L/-S can affect the default server. An empty or missing TMUX_TMPDIR can select the default socket. Use tmux -L <unique-label> <verb> or tmux -S <path> <verb>." >&2
  exit 2
fi
if [ "$nested" = 1 ]; then
  echo "BLOCKED: a tmux kill verb inside nested code (bash -c, eval, \$( ), or text piped to a shell) cannot be checked for its socket, even when it names one. Run the tmux command directly, with -L <unique-label> (or -S <path>), not inside bash -c, eval or \$( )." >&2
  exit 2
fi

exit 0
