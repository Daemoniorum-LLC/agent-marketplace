#!/usr/bin/env bash
# The plugin's own rules, for a session manager that clears sessions (spec Ph2), so it never keeps a second copy:
#   cli.sh state-dir <cwd>           the worktree's state dir
#   cli.sh measure <transcript>      "<tokens>|<model>|<turn-id>" of the newest main assistant turn
#   cli.sh threshold <model> <cwd>   "<threshold> <window> <known|unknown>" under that repo's settings; fails when off
#   cli.sh check <md> <turn>         exit 0 when the handoff passes; otherwise the problems, exit 1
#   cli.sh state <cwd> <sid>         that session's state-<sid>.json; fails when there is none
#   cli.sh ceiling <model> <cwd>     the hard ceiling in tokens (ceilingTokens, default 300000); fails when off; when not above the threshold prints "invalid <ceiling> <threshold>" and fails
#   cli.sh hard-ceiling <model> <cwd>  the hard limit in tokens (hardCeilingTokens, default 1.5 x ceilingTokens); fails when off or not above the ceiling
#   cli.sh force <cwd> <sid> [rotate]  writes <sid>.force: the next Stop demands a handoff even if one was retired;
#                                    with rotate, request a restart handoff at any context size
#   cli.sh unrotate <cwd> <sid>      calls the rotation off: removes a pending rotate marker and writes <sid>.unrotate; the next Stop drops the rotate mark
#   cli.sh max-age <cwd>             handoffMaxAgeMinutes under that repo's settings: an older handoff is not loaded
# Exit 2 for an unknown command.
LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$LIB/config.sh"
. "$LIB/measure.sh"
. "$LIB/handoff.sh"

case "${1:-}" in
  state-dir)
    cf_state_dir "$2" ;;
  measure)
    cf_last_usage "$2" ;;
  threshold)
    cf_load_config "$(git -C "$3" rev-parse --show-toplevel 2>/dev/null)"
    cf_enabled || exit 1
    out=$(cf_threshold "$2")
    [[ -n "$out" ]] || exit 1
    echo "$out" ;;
  ceiling)
    cf_load_config "$(git -C "$3" rev-parse --show-toplevel 2>/dev/null)"
    cf_enabled || exit 1
    read -r thr _ < <(cf_threshold "$2")
    ceil=$(cf_setting ceilingTokens 300000)
    # A ceiling at or below the threshold would clear before the ordinary rule had its say: refuse it.
    [[ "$thr" =~ ^[0-9]+$ ]] || exit 1
    # Printed, not silent: the server records "ceiling-invalid" with both numbers (exit stays 1, a rule's own "no").
    (( ceil > thr )) || { echo "invalid $ceil $thr"; exit 1; }
    echo "$ceil" ;;
  hard-ceiling)
    cf_load_config "$(git -C "$3" rev-parse --show-toplevel 2>/dev/null)"
    cf_enabled || exit 1
    ceil=$(cf_setting ceilingTokens 300000)
    hard=$(cf_setting hardCeilingTokens $(( ceil * 3 / 2 )))
    (( hard > ceil )) || exit 1
    echo "$hard" ;;
  force)
    d=$(cf_state_dir "$2")
    [[ -z "${4:-}" || "$4" == rotate ]] || { echo "force: the only reason is rotate" >&2; exit 2; }
    mkdir -p "$d" 2>/dev/null && printf '%s' "${4:-}" > "$d/$3.force" || exit 1
    # A rotate call after an unrotate wins: the later call is the manager's decision.
    [[ "${4:-}" == rotate ]] && rm -f "$d/$3.unrotate" 2>/dev/null
    exit 0 ;;
  unrotate)
    d=$(cf_state_dir "$2")
    mkdir -p "$d" 2>/dev/null || exit 1
    [[ "$(cat "$d/$3.force" 2>/dev/null)" == rotate ]] && rm -f "$d/$3.force" 2>/dev/null
    : > "$d/$3.unrotate" 2>/dev/null || exit 1
    exit 0 ;;
  check)
    cf_check_handoff "$2" "$3" ;;
  max-age)
    cf_load_config "$(git -C "$2" rev-parse --show-toplevel 2>/dev/null)"
    cf_setting handoffMaxAgeMinutes 60 ;;
  state)
    f="$(cf_state_dir "$2")/state-$3.json"
    [[ -f "$f" ]] || exit 1
    cat "$f" ;;
  *)
    echo "usage: cli.sh state-dir|measure|threshold|check|state|max-age|ceiling|hard-ceiling|force|unrotate ..." >&2
    exit 2 ;;
esac
