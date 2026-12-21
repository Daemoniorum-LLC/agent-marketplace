# The ledger (spec 3.6, section 2). Sourced; sets no shell options. Needs jq and git.
#
# <git-common-dir>/sddflow/ledger.jsonl, append-only, one JSON object per line. A line with no "kind" is a rule check:
#   { at, mode, moment, rule, outcome, head, branch, evidence?, facts, reason? }
# Other lines carry a kind: run { command, status, tree, source }, gate { command }, red { command, failure },
# waive { rule, reason }; all have at and branch. Nothing here rewrites or truncates the file.

_LEDGER_OUTCOMES=" pass refuse advise deferred waived could-not-look off not-applicable "

ledger_path() {
  local c; c="$(git -C "$1" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return 1
  echo "$c/sddflow/ledger.jsonl"
}

# ledger_append <repo> <json>: one line, or a stderr report and return 1. The report is made on every failed call.
ledger_append() {
  local p line
  p="$(ledger_path "$1")" || { echo "sddflow: cannot write the ledger: $1 is not a git repository" >&2; return 1; }
  line="$(printf '%s' "$2" | jq -c . 2>/dev/null)" || { echo "sddflow: cannot write the ledger at $p: the line is not JSON" >&2; return 1; }
  # a line cut short by a killed hook has no newline; start on a fresh line so the new record is not glued to it
  if ! { mkdir -p "$(dirname "$p")" && { [ ! -s "$p" ] || [ -z "$(tail -c1 "$p")" ] || printf '\n' >> "$p"; } && printf '%s\n' "$line" >> "$p"; } 2>/dev/null; then
    echo "sddflow: cannot write the ledger at $p; this check is not recorded" >&2
    return 1
  fi
}

_ledger_now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

# ledger_check <repo> <mode> <moment> <rule> <outcome> <head> <branch> [evidence] [facts-json] [reason]
ledger_check() {
  local repo="$1" outcome="$5"
  case "$_LEDGER_OUTCOMES" in
    *" $outcome "*) ;;
    *) echo "sddflow: unknown outcome '$outcome'; nothing recorded" >&2; return 2 ;;
  esac
  ledger_append "$repo" "$(jq -nc --arg at "$(_ledger_now)" --arg mode "$2" --arg moment "$3" --arg rule "$4" \
    --arg outcome "$outcome" --arg head "$6" --arg branch "$7" --arg ev "${8:-}" --arg facts "${9:-}" --arg reason "${10:-}" '
    {at:$at, mode:$mode, moment:$moment, rule:$rule, outcome:$outcome, head:$head, branch:$branch}
    + (if $ev == "" then {} else {evidence:$ev} end)
    + {facts: (if $facts == "" then {} else ($facts | fromjson? // {}) end)}
    + (if $reason == "" then {} else {reason:$reason} end)')"
}

# ledger_run <repo> <command> <failed|passed> <tree> <observed|declared> <branch>
ledger_run() {
  ledger_append "$1" "$(jq -nc --arg at "$(_ledger_now)" --arg c "$2" --arg s "$3" --arg t "$4" --arg src "$5" --arg b "$6" \
    '{at:$at, kind:"run", branch:$b, command:$c, status:$s, tree:$t, source:$src}')"
}

# Declarations (sddflow:record): <repo> <branch> ...
ledger_declare_gate() { ledger_append "$1" "$(jq -nc --arg at "$(_ledger_now)" --arg b "$2" --arg c "$3" '{at:$at, kind:"gate", branch:$b, command:$c}')"; }
ledger_declare_red() { ledger_append "$1" "$(jq -nc --arg at "$(_ledger_now)" --arg b "$2" --arg c "$3" --arg f "$4" '{at:$at, kind:"red", branch:$b, command:$c, failure:$f}')"; }
ledger_declare_waiver() { ledger_append "$1" "$(jq -nc --arg at "$(_ledger_now)" --arg b "$2" --arg r "$3" --arg why "$4" '{at:$at, kind:"waive", branch:$b, rule:$r, reason:$why}')"; }

# _ledger_read <repo> <jq-filter> [jq args]: the parseable lines through a filter; nothing when there is no ledger.
_ledger_read() {
  local p repo="$1" f="$2"; shift 2
  p="$(ledger_path "$repo")" && [ -r "$p" ] || return 0
  jq -R -r "$@" "fromjson? | $f" "$p" 2>/dev/null
}

ledger_declared_gates() { _ledger_read "$1" 'select(.kind == "gate" and .branch == $b) | .command' --arg b "$2"; }
ledger_declared_reds() { _ledger_read "$1" 'select(.kind == "red" and .branch == $b) | [.command, .failure] | @tsv' --arg b "$2"; }
ledger_waivers() { _ledger_read "$1" 'select(.kind == "waive" and .branch == $b) | [.rule, .reason] | @tsv' --arg b "$2"; }

# ledger_line_count <repo>: every line in the file, parseable or not.
ledger_line_count() { local p; p="$(ledger_path "$1")" && [ -r "$p" ] && wc -l < "$p" || echo 0; }

# ledger_unreadable_count <repo>: lines that are not JSON. They are counted here, never dropped without a trace.
ledger_unreadable_count() {
  local p; p="$(ledger_path "$1")" && [ -r "$p" ] || { echo 0; return 0; }
  jq -R -n '[inputs | select((fromjson? // null) == null)] | length' "$p" 2>/dev/null || echo 0
}

# ledger_counts <repo> [branch]: "<rule>\t<outcome>\t<count>" per pair, rule checks only. No totals, no rate (3.6).
ledger_counts() {
  local b="${2:-}"
  _ledger_read "$1" 'select(.kind == null and ($b == "" or .branch == $b)) | [.rule, .outcome] | @tsv' --arg b "$b" | sort | uniq -c | awk '{print $2 "\t" $3 "\t" $1}'
}

# ledger_explained <repo> <branch> <rule>: true when a full explanation was already given for this rule on this branch.
# Explanations are printed in learn and strict (advise, refuse, could-not-look) and in autonomous only at a final
# moment (refuse). deferred, pass and a silent autonomous advise are not explanations.
ledger_explained() {
  [ -n "$(_ledger_read "$1" 'select(.kind == null and .branch == $b and .rule == $r
    and ((.mode != "autonomous" and (.outcome == "advise" or .outcome == "refuse" or .outcome == "could-not-look"))
      or (.mode == "autonomous" and .outcome == "refuse"))) | 1' --arg b "$2" --arg r "$3" | head -1)" ]
}
