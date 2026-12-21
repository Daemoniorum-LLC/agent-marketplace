#!/usr/bin/env bash
# SessionStart (spec 3.1, 3.1.1, 3.3, 3.4). Prints, as plain stdout (which Claude Code adds to the session's context),
# the mode and where it came from, each fact F1 to F8 with its state, the waivers in force, where the bundled documents
# are, and in learn mode how to turn strict on and the distilled skills by moment. Autonomous prints one line; off
# prints nothing. It makes no decision, always exits 0, and writes nothing at all (I3). An error goes to stderr, never
# into the session's context and never as a failure; with no jq the payload cannot be read, so no fact is printed.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib/privacy.sh" || exit 3

# shellcheck source=/dev/null
. "$HERE/lib/mode.sh"; . "$HERE/lib/infer.sh"; . "$HERE/lib/evidence.sh"
MDIR="$(cd "$HERE/../methodologies" 2>/dev/null && pwd)" || MDIR="$HERE/../methodologies"

IFS='|' read -r MODE SRC UNK NOTE <<<"$(sddflow_resolve_mode)"
case "$SRC" in env) src=SDDFLOW_MODE ;; file) src=gates.json ;; *) src=default ;; esac
[ "$MODE" != off ] || exit 0
CLARIFY='Before writing a spec, `sddflow:spec` asks what the request leaves open.'
if [ "$MODE" = autonomous ]; then
  echo "sddflow: mode autonomous ($src): Autonomous mode checks S1 evidence at production commits. Other blocking checks remain due at handoff. $CLARIFY"
  exit 0
fi
NOJQ=0
if ! command -v jq >/dev/null 2>&1; then
  NOJQ=1; echo "sddflow: jq is not installed, so the hook's directory could not be read and the facts F1-F8 could not be read; nothing is known here about this repo."
  echo "sddflow: jq is missing; the session-start facts are not printed" >&2
fi
if [ -n "$UNK" ]; then echo "sddflow: mode strict ($src); the value '$UNK' was not understood, so it is treated as strict."
else echo "sddflow: mode $MODE ($src)"; fi
[ -z "$NOTE" ] || echo "sddflow: $NOTE."
echo "sddflow: $CLARIFY"

cwd=""; [ "$NOJQ" = 1 ] || cwd="$(jq -r '.cwd // empty' 2>/dev/null)"
[ -n "$cwd" ] && [ -d "$cwd" ] && cd "$cwd"
_report() {
if [ "$NOJQ" = 1 ]; then echo "sddflow documents: $MDIR"; exit 0; fi
if ! r="$(infer_repo "git status" git)"; then
  echo "sddflow: not a git repository here (${r%%|*}); nothing is enforced here."; exit 0
fi
fact() { echo "sddflow $1 $2: ${3%%|*} ${3#*|}"; }
REPO="${r#*|}"; BRANCH="$(_infer_branch "$REPO")"
fact F1 repo "$r"
b="$(infer_base "$REPO")"; fact F2 base "$b"
s="$(infer_scope "$REPO" "${b#*|}")"; fact F3 scope "$s"
k="$(infer_key "$BRANCH")"; fact F4 "ticket key" "$k"
e="$(infer_evidence_dir "$REPO" "$BRANCH")"; fact F5 "evidence dir" "$e"
sp="$(infer_spec "$REPO" "${s#*|}" "${k#*|}" "${e#*|}")"; fact F6 spec "$sp"
gates="$(ledger_declared_gates "$REPO" "$BRANCH" | paste -sd, -)"
runs="$(_ledger_read "$REPO" 'select(.kind == "run" and .branch == $b) | 1' --arg b "$BRANCH" | wc -l | tr -d ' ')"
if [ -n "$gates" ]; then echo "sddflow F7 gate commands: fallback(declared) $gates"
elif [ "${runs:-0}" -gt 0 ]; then echo "sddflow F7 gate commands: inferred(observed) $runs run(s) seen on this branch"
else echo "sddflow F7 gate commands: failed(no quality-gate run recognised and none declared yet; one is recognised when it runs, or declare it with sddflow:record gate) "; fi
rf="$(infer_rules_file "$REPO")"; fact F8 "project rules" "$rf"

{ sed -nE 's/^[[:space:]]*(-[[:space:]]*)?(R[0-9]+):[[:space:]]*(.+)$/\2\t\3/p' "${e#*|}/WAIVERS.md" 2>/dev/null; ledger_waivers "$REPO" "$BRANCH"; } \
  | awk -F'\t' '$1 != "R1" && !seen[$1]++ { print "sddflow waiver " $1 ": " $2 }'
echo "sddflow documents: $MDIR"
own="CLAUDE.md, AGENTS.md, REVIEW.md and spec documents"
case "$rf" in "inferred("*) own="CLAUDE.md, AGENTS.md, REVIEW.md, project rule file ${rf#*|} and spec documents" ;; esac
echo "Keep compatible project rules, including stricter ones. Stop on conflicts and ask the human lead."
if [ "$MODE" = learn ]; then
  echo "Learn mode explains and never blocks. To turn strict on: set SDDFLOW_MODE=strict in your environment, or {\"sddflow\": {\"mode\": \"strict\"}} in $(sddflow_config_path)."
  echo "Skills by moment: before code sddflow:spec, then sddflow:checklist, and sddflow:tasks to split the work; before the fix sddflow:red; after the last commit sddflow:review; before the work is called done sddflow:audit; when a running service is touched sddflow:e2e; advise only: sddflow:constraints, sddflow:docs, sddflow:wellness."
fi
exit 0

}
_report 2>/dev/null | _sddflow_redact
