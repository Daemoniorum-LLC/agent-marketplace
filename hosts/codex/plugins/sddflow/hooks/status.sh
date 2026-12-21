#!/usr/bin/env bash
# sddflow:status (spec 3.5.1). Runs the rule code for each moment without recording, refusing or exiting non-zero, and
# prints what a commit, a push and a PR/MR open would be told now, then the ledger counts per rule and outcome (3.6).
# With a rule id (R1 and up, as in the rule table) it prints that rule's skill and the cited sections of the bundled documents instead.
# Reads files and git objects only: it never writes the ledger (I3, I4). Run it from inside the repo.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib/privacy.sh" || exit 3
_report() {

# shellcheck source=/dev/null
. "$HERE/lib/mode.sh"; . "$HERE/lib/infer.sh"; . "$HERE/lib/evidence.sh"; . "$HERE/lib/rules.sh"
MDIR="$(cd "$HERE/../methodologies" 2>/dev/null && pwd)" || MDIR="$HERE/../methodologies"

# _section <FILE> <number>: the section of a guide whose heading starts with that number; a fenced line is never a heading
_section() {
  awk -v n="$2" '
    { l = $0 }
    fence != "" { sp = 0; while (sp < 3 && substr(l, sp + 1, 1) == " ") sp++; t = substr(l, sp + 1)
      if (t ~ /^(````*|~~~~*)[ \t]*$/ && substr(t, 1, 1) == substr(fence, 1, 1) && length(t) >= length(fence)) fence = ""
      if (on) print l; next }
    { sp = 0; while (sp < 3 && substr(l, sp + 1, 1) == " ") sp++ }
    match(substr(l, sp + 1), /^(````*|~~~~*)/) { fence = substr(l, sp + 1, RLENGTH); if (on) print l; next }
    match(l, /^#+ +/) { lv = 0; while (substr(l, lv + 1, 1) == "#") lv++
      if (on && lv <= L) exit
      if (!on) { x = substr(l, RLENGTH + 1); split(x, w, " "); k = w[1]; sub(/[.]$/, "", k); if (k == n) { on = 1; L = lv } } }
    on { print l }' "$MDIR/$1"
}
rule_text() {
  local id="$1" f part sec
  [ -n "$(rule_field "$id" 1)" ] || { echo "sddflow: no rule '$id' (the rules: $(printf '%s\n' "$SDDFLOW_RULE_TABLE" | cut -d'|' -f1 | paste -sd' ' -))"; return 0; }
  echo "sddflow $id: $(rule_field "$id" 3)"; echo "skill: $(rule_field "$id" 2)"
  while IFS= read -r part; do
    f="$(grep -oE '^[[:space:]]*[[:upper:][:digit:]-]+[.]md' <<<"$part" | tr -d ' ')"; [ -n "$f" ] || continue
    for sec in $(grep -oE '§[0-9][0-9.]*' <<<"$part" | tr -d '§'); do
      echo; echo "== $f §$sec ($MDIR/$f)"; _section "$f" "${sec%.}"
    done
  done < <(rule_field "$id" 4 | tr ';' '\n')
}

if r="$(infer_repo "git status" git)"; then REPO="${r#*|}"; else echo "sddflow: not a git repository here; nothing is enforced here."; exit 0; fi
if [ -n "${1:-}" ]; then rule_text "$1"; exit 0; fi
IFS='|' read -r MODE MSRC MUNK MNOTE <<<"$(sddflow_resolve_mode)"; [ -z "$MNOTE" ] || echo "sddflow: $MNOTE."; [ -z "$MUNK" ] || echo "sddflow: SDDFLOW_MODE value '$MUNK' was not understood; treated as strict."
BRANCH="$(_infer_branch "$REPO")"; MCMD="git push"
r="$(infer_base "$REPO")"; BASE="${r#*|}"; r="$(infer_scope "$REPO" "$BASE")"; SCOPE="${r#*|}"
r="$(infer_key "$BRANCH")"; KEY="${r#*|}"; r="$(infer_evidence_dir "$REPO" "$BRANCH")"; EVSTATE="${r%%|*}"; EVDIR="${r#*|}"; EVOK=1; case "$EVSTATE" in failed*) EVOK=0 ;; esac
HEADSHA="$(git -C "$REPO" rev-parse -q --verify HEAD 2>/dev/null)"
echo "sddflow status: mode $MODE, branch ${BRANCH:-detached}, evidence dir $EVDIR"
FINAL=0; for MOMENT in commit push pr-open; do
  [ "$MODE" = autonomous ] && [ "$MOMENT" = pr-open ] && FINAL=1
  MCMD="git $MOMENT origin HEAD"; [ "$MOMENT" != commit ] || MCMD="git commit"
  prepare_selection || :
  echo "-- $MOMENT$([ "$FINAL" = 1 ] && echo ' (a final moment in autonomous mode: the whole set blocks)')"
  for id in $(rules_for "$MODE" "$MOMENT" "$FINAL"); do
    if [ "$id" = R9 ]; then echo "R9 not evaluated here: it is read from the body given on the command when the PR/MR is opened"; continue; fi
    rule_eval "$id" "$MOMENT"; why="${RL:-$RW}"; why="${why//$'\n'/; }"
    case "$RV" in
      pass) echo "$id pass${RE:+ ($RE)}" ;;
      na) echo "$id not-applicable: $RW" ;;
      waived) echo "$id waived: $RW" ;;
      *) rule_outcome "$id" "$MOMENT" "$MODE" "$FINAL" "$RV"
         case "$OUTC" in refuse) eff="would refuse" ;; advise) eff="would advise" ;; deferred) eff="deferred while working, blocks at a final moment" ;; *) eff="could-not-look" ;; esac
         echo "$id $eff: $why" ;;
    esac
  done
done
echo "ledger: $(ledger_path "$REPO")"
n="$(_ledger_read "$REPO" 'select(.kind == null) | 1' | wc -l | tr -d ' ')"; echo "ledger: $n check lines, $(ledger_unreadable_count "$REPO") unreadable"
ledger_counts "$REPO" | awk -F'\t' '{ c[$1] = c[$1] " " $2 "=" $3 } END { for (r in c) print "count " r c[r] }' | sort
exit 0

}
_report "$@" 2>/dev/null | _sddflow_redact
