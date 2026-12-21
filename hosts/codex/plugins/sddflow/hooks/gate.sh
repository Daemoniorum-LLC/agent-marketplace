#!/usr/bin/env bash
# PreToolUse on Bash (spec 3.2, 3.4, 5, I1 to I9). Classifies the command (a real git commit, git push, gh pr create or
# glab mr create), runs the moment's rules (lib/rules.sh), writes one ledger line per rule BEFORE it exits (I5), then
# exits 2 with the refusal on stderr, or exits 0 with any text as JSON hookSpecificOutput.additionalContext (P2).
# Reads files and git objects; never runs a test, a build or a review (I4).
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib/privacy.sh" || exit 3

# shellcheck source=/dev/null
# The mode library first: without it the mode is unknown. Exit 3 is "cannot decide"; hooks/guard-run.sh then uses
# SDDFLOW_MODE from the environment when it is learn or off, and otherwise treats the mode as strict (spec 14 3.3).
. "$HERE/lib/mode.sh" || { echo "sddflow: the mode library did not load (lib/mode.sh is missing or does not parse), so the mode is unknown" >&2; exit 3; }
IFS='|' read -r MODE MSRC MUNK MNOTE <<<"$(sddflow_resolve_mode)"
# The other libraries, each checked as it is loaded. A library that did not load (missing, or it does not parse) is
# could-not-look: learn explains and allows, off does nothing, strict and autonomous cannot decide (exit 3).
for _lib in infer evidence rules git-globals; do
  . "$HERE/lib/$_lib.sh" && continue
  [ "$MODE" = off ] && exit 0
  echo "sddflow: lib/$_lib.sh did not load (missing, or it does not parse); nothing is checked" >&2
  [ "$MODE" = learn ] && exit 0
  exit 3
done
MDIR="$(cd "$HERE/../methodologies" 2>/dev/null && pwd)" || MDIR="$HERE/../methodologies"
# A global option's argument may be quoted: `git -c 'user.name=a b' commit` is still a commit. _W is one
# shell word made of bare, single-quoted and double-quoted pieces.
_W="([^[:space:]'\"]+|'[^']*'|\"[^\"]*\")+"
_O="(-C[[:space:]]+$_W|-c[[:space:]]+$_W|--(git-dir|work-tree|namespace|super-prefix|config-env|exec-path)[[:space:]]+$_W|--?$_W)"
_E='([^[:alnum:]_.-]|$)'      # what may follow a verb: space, ; & | ( ) and the like, never a longer word such as commit-tree
P_commit="git([[:space:]]+$_O)*[[:space:]]+commit$_E"
P_push="git([[:space:]]+$_O)*[[:space:]]+push$_E"
P_pr="(gh[[:space:]]+pr|glab[[:space:]]+mr)[[:space:]]+create$_E"
say() { echo "sddflow: $*" >&2; }
emit() { jq -nc --arg t "$1" '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$t}}'; }

payload="$(cat)"
# without jq, git or awk nothing can be checked; strict refuses only a command that carries a commit, push or PR/MR trigger (the raw payload is searched), so `apt install jq` still runs.
# Each is looked for as a program (type -P): the git function that gated-repo.sh defines would satisfy command -v.
need=""; for _p in jq git awk; do type -P "$_p" >/dev/null 2>&1 || need="$need $_p"; done
[ -z "$need" ] || {
  if [[ $MODE = learn || $MODE = off ]]; then say "jq, git and awk are needed (missing:$need); nothing is checked${MNOTE:+ ($MNOTE)}"; exit 0; fi
  grep -qE "$P_commit|$P_push|$P_pr" <<<"$payload" || exit 0
  say "jq, git and awk are needed (missing:$need); nothing is checked${MNOTE:+ ($MNOTE)}"; exit 2; }
jq -e . <<<"$payload" >/dev/null 2>&1 || {
  say "the hook payload is not JSON; could-not-look"
  if r="$(git rev-parse --show-toplevel 2>/dev/null)"; then ledger_check "$r" "$MODE" unknown "-" could-not-look "" "" "" "" "payload is not JSON" || true; fi
  [[ $MODE = strict || $MODE = autonomous ]] && exit 3; exit 0; }   # strict cannot decide: the launcher refuses a command that could be a commit, push or PR/MR
# one jq call per field: a tab-separated read collapses an empty cwd and turns real newlines into the two characters \n
tool="$(jq -r '.tool_name // ""' <<<"$payload" 2>/dev/null)"; cwd="$(jq -r '.cwd // ""' <<<"$payload" 2>/dev/null)"
MCMD="$(jq -r '.tool_input.command // ""' <<<"$payload" 2>/dev/null)"
[ "$tool" = Bash ] && [ -n "$MCMD" ] || exit 0
[ -n "$cwd" ] && [ -d "$cwd" ] && cd "$cwd"
moments=(); amb=0; ambpat=""
for m in commit push pr; do
  p="P_$m"; case "$(classify_command "$MCMD" "${!p}")" in execute) moments+=("${m/pr/pr-open}") ;; ambiguous) amb=1; [ -n "$ambpat" ] || ambpat="${!p}" ;; esac
done
[ "${#moments[@]}" -gt 0 ] || [ "$amb" = 1 ] || exit 0

PFX=""; [ -n "$MUNK" ] && PFX="SDDFLOW_MODE value '$MUNK' was not understood; treated as strict."$'\n'
[ -n "$MNOTE" ] && PFX="$PFX$MNOTE."$'\n'
BLOCK=0; LEDFAIL=0; OUT=""; ERR=""
led() { ledger_check "$REPO" "$MODE" "$MOMENT" "$@" || LEDFAIL=1; }
final_exit() {
  [[ $MODE != off ]] || exit 0
  local clean
  clean="$(printf '%s\n' "$PFX$ERR$OUT" | _sddflow_redact)" || {
    if [[ $BLOCK == 1 || $LEDFAIL == 1 ]]; then
        echo "sddflow: $S1_UNAVAILABLE" >&2
        exit 2
    fi
    emit "$S1_UNAVAILABLE"
    exit 0
  }
  [ "$LEDFAIL" = 1 ] && [[ $MODE = strict || $MODE = autonomous ]] && { echo "${clean}sddflow: the ledger could not be written, so this check cannot be recorded (strict)." >&2; exit 2; }
  if [ "$BLOCK" = 1 ]; then printf '%s\n' "$clean" >&2; exit 2; fi
  [ -n "$OUT" ] && emit "$clean"
  exit 0
}
if [ "${#moments[@]}" -eq 0 ]; then   # a trigger is present but the quoting cannot be read
  r="$(infer_repo "$MCMD" "$ambpat")"; REPO="${r#*|}"; MOMENT=ambiguous   # the repo the command acts on (I7); an unreadable command falls back to the hook's cwd; no repo at all: nothing to record or enforce here
  [ -n "$REPO" ] || REPO="$(git rev-parse --show-toplevel 2>/dev/null)"
  if [ "$MODE" = off ]; then [ -z "$REPO" ] || led "-" off "" "" "$(_infer_branch "$REPO")" "" "" ""; exit 0; fi
  [ -z "$REPO" ] || led "-" could-not-look "" "" "$(_infer_branch "$REPO")" "" "" "the command's quoting could not be read"
  msg="the command's quoting or heredoc structure could not be read, so it is not known whether it commits, pushes or opens a PR/MR. Simplify the quoting (no unterminated quote or heredoc on the line) and retry."
  if { [ "$MODE" = strict ] || { [ "$MODE" = autonomous ] && grep -qE "$P_commit|$P_push|$P_pr" <<<"$MCMD"; }; } && [ -n "$REPO" ]; then BLOCK=1; ERR="sddflow: blocked: $msg"; else OUT="sddflow: could-not-look (not blocked): $msg"; fi
  final_exit
fi

_msg_full() { # <id> <what> <note>
  local files; files="$(rule_field "$1" 4 | grep -oE '[[:upper:][:digit:]-]+[.]md' | sort -u | sed "s|^|$MDIR/|" | paste -sd' ' -)"
  printf 'sddflow %s [%s]: %s\n  Missing: %s\n  Document: %s (bundled: %s)\n  To satisfy: produce the evidence with %s, or waive it: sddflow:record waive %s "<reason>"' \
    "$1" "$3" "$(rule_field "$1" 3)" "$2" "$(rule_field "$1" 4)" "$files" "$(rule_field "$1" 2)" "$1"
}
_line() { printf 'sddflow %s: still missing (how: %s)' "$1" "$(rule_field "$1" 2)"; }
_r7_line() { printf 'sddflow R7: %s. Cite a repository path at a revision, a stable run link or an accessible attachment with its work-item key. Verify access.' "$1"; }

MCMD_RAW="$MCMD"
for MOMENT in "${moments[@]}"; do
  MCMD="$MCMD_RAW"
  pat="P_${MOMENT/pr-open/pr}"
  if [ "$MODE" = off ]; then
    r="$(infer_repo "$MCMD" "${!pat}")"; REPO="${r#*|}"
    [ -z "$REPO" ] || led "-" off "" "" "$(_infer_branch "$REPO")" "" "" ""
    continue
  fi
  if grep -qE '(^|[^[:alnum:]_])GIT_(DIR|WORK_TREE)=|--(git-dir|work-tree)' <<<"$(command_skeleton_dequoted "$MCMD")"; then
    r="failed(the command picks its repository with GIT_DIR, GIT_WORK_TREE, --git-dir or --work-tree, which this gate does not follow)|"
  else
    # git's global options before the verb (-c k=v, -C chains, --no-pager) fold into one `git -C <dir>`, so repo
    # inference and selection read `git -c k=v commit` as `git commit` (spec 07 §3.11). A form it cannot read keeps
    # the original command, which stays an unknown selection.
    case "$MOMENT" in commit | push) _n="$(git_globals_normalize "$MCMD_RAW" "$MOMENT")" && MCMD="$_n" ;; esac
    r="$(infer_repo "$MCMD" "${!pat}")"
  fi
  if [ -z "${r#*|}" ]; then
    say "no repository could be resolved for this command (${r%%|*})"
    # a refusal below is counted: the hook's own repository, when the cwd is in one, gets the could-not-look line (I5)
    case "$r" in *"not a git repository"*) ;; *) if REPO="$(git rev-parse --show-toplevel 2>/dev/null)"; then led "-" could-not-look "" "" "$(_infer_branch "$REPO")" "" "" "${r%%|*}"; fi ;; esac
    case "$r" in *"not a git repository"*) ;; *) { [ "$MODE" = strict ] || { [ "$MODE" = autonomous ]; }; } && { BLOCK=1; ERR="sddflow: blocked: ${r%%|*}. Write the directory literally or use git -C <dir>."; } ;; esac
    continue
  fi
  F1="${r%%|*}"; REPO="${r#*|}"; BRANCH="$(_infer_branch "$REPO")"; HEADSHA="$(git -C "$REPO" rev-parse -q --verify HEAD 2>/dev/null)"
  r="$(infer_base "$REPO")"; F2="${r%%|*}"; BASE="${r#*|}"
  r="$(infer_scope "$REPO" "$BASE")"; F3="${r%%|*}"; SCOPE="${r#*|}"
  r="$(infer_key "$BRANCH")"; F4="${r%%|*}"; KEY="${r#*|}"
  r="$(infer_evidence_dir "$REPO" "$BRANCH")"; F5="${r%%|*}"; EVDIR="${r#*|}"; EVSTATE="$F5"; EVOK=1; case "$F5" in failed*) EVOK=0 ;; esac
  if ! prepare_selection; then
    F3="failed(unknown selection)"
    if [ "$MOMENT" = push ]; then BRANCH=""; HEADSHA=""; F4="unknown"; F5="unknown"; fi
  fi
  facts="$(jq -nc --arg a "$F1" --arg b "$F2" --arg c "$F3" --arg d "$F4" --arg e "$F5" '{F1:$a,F2:$b,F3:$c,F4:$d,F5:$e}')"
  FINAL=0
  if [ "$MODE" = autonomous ]; then
    if [ "$MOMENT" = pr-open ]; then FINAL=1
    elif [ "$MOMENT" = push ]; then
      t="$DEST"; [ "$DEST_KNOWN" = 1 ] || FINAL=1
      base_name="${BASE#origin/}"
      if [ "$F2" = 'inferred(upstream)' ]; then
        merge="$(_sel_git config --get "branch.$(_infer_branch "$REPO").merge")" || FINAL=1
        base_name="${merge#refs/heads/}"
      fi
      case "$base_name" in "") case "$t" in develop | main | master) FINAL=1 ;; esac ;; *) [ "$t" = "$base_name" ] && FINAL=1 ;; esac
    fi
  fi
  rules="$(rules_for "$MODE" "$MOMENT" "$FINAL")"
  word="$MODE"; case "$MODE" in learn) word="learn, not blocked" ;; strict) word="strict, blocked" ;; esac
  [ -n "$MUNK" ] && word="strict, blocked"
  DEFERRED=""; FINALMSG=""; UNCERTAIN=""; STOPPED=0
  for id in $rules; do
    rule_eval "$id" "$MOMENT"
    case "$RV" in
      pass) led "$id" pass "$HEADSHA" "$BRANCH" "$RE" "$facts" ""; continue ;;
      na) led "$id" not-applicable "$HEADSHA" "$BRANCH" "" "$facts" "$RW"; continue ;;
      waived) led "$id" waived "$HEADSHA" "$BRANCH" "" "$facts" "$RW"; continue ;;
    esac
    # a miss or a could-not-look: the outcome by rule, mode and moment
    rule_outcome "$id" "$MOMENT" "$MODE" "$FINAL" "$RV"; out="$OUTC"; blk="$BLK"; soft="$SOFT"
    [ "$blk" = 1 ] && BLOCK=1
    wd="$word"; [ "$blk" = 0 ] && wd="${word/, blocked/, not blocked}"
    why="$RW"; [ -n "$RL" ] && why="$(paste -sd';' <<<"$RL")"
    expl=0; ledger_explained "$REPO" "$BRANCH" "$id" && expl=1
    if [ "$UNKNOWN" = 1 ] || { [ "$TREE_ONLY" = 1 ] && [ "$id" != R3 ]; }; then
      UNCERTAIN="$UNCERTAIN $id"; RECOVERY="$RW"; if [ "$blk" = 1 ]; then STOPPED=1; fi
    elif [ "$id" = R1 ]; then
      if [ "$blk" = 1 ]; then
        ERR="${ERR}sddflow R1 [$MODE, blocked]: $(rule_field R1 3). $RW"$'\n'
      else
        OUT="${OUT}sddflow R1 [learn, not blocked]: $(rule_field R1 3). $RW"$'\n'
      fi
    elif [ "$MODE" = autonomous ]; then
      if [ "$FINAL" = 1 ] && { [ "$blk" = 1 ] || [ "$soft" = 1 ] || [ "$RV" = cnl ]; }; then
        if [ "$id" = R7 ]; then while IFS= read -r l; do FINALMSG="$FINALMSG$(_r7_line "$l")"$'\n'; done <<<"$RL"
        else FINALMSG="${FINALMSG}sddflow $id: $(rule_field "$id" 3) -- ${RL:-$RW} -- $(rule_field "$id" 4) -- $(rule_field "$id" 2)"$'\n'; fi
      elif [ "$out" = deferred ]; then DEFERRED="$DEFERRED $id"; fi
    elif [ "$id" = R7 ]; then
      if [ "$expl" = 1 ]; then while IFS= read -r l; do OUT="$OUT$(_r7_line "$l")"$'\n'; done <<<"$RL"
      else OUT="$OUT$(printf 'sddflow R7 [%s]: %s\n  Cite a repository path at a revision, a stable run link or an accessible attachment with its work-item key. Verify access.\n  Document: %s (bundled: %s/LIVE-E2E-VERIFICATION.md)\n  %s' "$wd" "$(paste -sd';' <<<"$RL")" "$(rule_field R7 4)" "$MDIR" "$(rule_field R7 2)")"$'\n'; fi
    elif [ "$expl" = 1 ] && [ "$blk" = 0 ]; then
      if [ "$id" = R8 ]; then OUT="$OUT$(printf 'sddflow R8: %s (how: sddflow:constraints)' "$RL")"$'\n'; else OUT="$OUT$(_line "$id")"$'\n'; fi
    elif [ "$blk" = 1 ]; then ERR="$ERR$(_msg_full "$id" "${RL:-$RW}" "$wd")"$'\n'
    else OUT="$OUT$(_msg_full "$id" "${RL:-$RW}" "$wd")"$'\n'; fi
    led "$id" "$out" "$HEADSHA" "$BRANCH" "$RE" "$facts" "$why"
  done
  # Record every affected rule, but speak the common recovery only once.
  if [ -n "$UNCERTAIN" ]; then
    if [ "$STOPPED" = 1 ]; then ERR="${ERR}sddflow$UNCERTAIN [blocked]: $RECOVERY"$'\n'
    elif [ "$MODE" = learn ]; then OUT="${OUT}sddflow$UNCERTAIN [learn, not blocked]: $RECOVERY"$'\n'
    elif [ "$MOMENT" = push ]; then DEFERRED="$DEFERRED$UNCERTAIN"; fi
  fi
  if [ "$MODE" = autonomous ]; then
    if [ "$FINAL" = 1 ] && [ -n "$FINALMSG" ]; then
      if [ "$BLOCK" = 1 ]; then ERR="${ERR}sddflow (autonomous): this work is leaving your hands; owed before it can go:"$'\n'"$FINALMSG"; else OUT="$OUT$FINALMSG"; fi
    elif [ "$MOMENT" = push ] && [ -n "$DEFERRED" ]; then OUT="${OUT}sddflow (autonomous): still owed before a PR/MR or a push to the base:$DEFERRED"$'\n'; fi
  fi
done
OUT="${OUT%$'\n'}"; ERR="${ERR%$'\n'}"
final_exit
