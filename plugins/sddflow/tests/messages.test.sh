#!/usr/bin/env bash
# Messages (spec 3.2, 3.4, 3.5.6): each rule's refusal, learn explanation and autonomous final message name the rule's skill from the rule table; four parts; once per rule per branch; exit-0 text is JSON with nothing else on stdout.
# UNDER_TEST=<script> runs another gate against the same cases (the must-fail stubs). TAP output.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GATE="${UNDER_TEST:-$HERE/../hooks/gate.sh}"
command -v jq >/dev/null 2>&1 && command -v git >/dev/null 2>&1 || { echo "ok 1 - jq or git missing # SKIP COULD-NOT-LOOK"; exit 0; }
T="$(mktemp -d)" && [ -d "$T" ] && T="$(cd "$T" && pwd -P)" && [ -n "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@e.test GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@e.test
mkdir -p "$HOME" "$XDG_CONFIG_HOME"
for v in $(compgen -e | grep '^SDDFLOW_'); do unset "$v"; done
. "$HERE/../hooks/lib/ledger.sh"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
is()  { [ "$1" = "$2" ] && ok "$3" || nok "$3: want '$2', got '$1'"; }
has() { case "$1" in *"$2"*) ok "$3" ;; *) nok "$3: want '$2' in '$1'" ;; esac; }
lacks() { case "$1" in *"$2"*) nok "$3: found '$2'" ;; *) ok "$3" ;; esac; }
# mkrepo <name>: a repo on main with one commit; EV is its evidence dir for the feature branch feat/issue-7-x
mkrepo() { local r="$T/$1"; git init -q -b main "$r"; echo "# $1" > "$r/README.md"; git -C "$r" add -A; git -C "$r" commit -qm init; echo "$r"; }
branch() { git -C "$1" checkout -q -b feat/issue-7-x; EV="$1/.git/sddflow/feat-issue-7-x"; mkdir -p "$EV"; }
# put <repo> <path> [lines] [text]: write and stage a file
put() { mkdir -p "$(dirname "$1/$2")"; if [ -n "${3:-}" ]; then seq 1 "$3" > "$1/$2"; else printf '%s\n' "${4:-x}" > "$1/$2"; fi; git -C "$1" add "$2"; }
commit() { git -C "$1" commit -qm "${2:-c}"; }
# gate <repo> <command>: runs the hook as the tool would; sets RC, OUT, ERR
gate() { jq -nc --arg c "$2" --arg d "$1" '{hook_event_name:"PreToolUse",tool_name:"Bash",cwd:$d,tool_input:{command:$c}}' | bash "$GATE" >"$T/out" 2>"$T/err"; RC=$?; OUT="$(cat "$T/out")"; ERR="$(cat "$T/err")"; }
# outcome <repo> <rule> [n]: the outcome of the last (or nth from last) line for the rule
outcome() { jq -r --arg r "$2" 'select(.kind == null and .rule == $r) | .outcome' "$1/.git/sddflow/ledger.jsonl" 2>/dev/null | tail -n "${3:-1}" | head -1; }
nlines() { [ -f "$1/.git/sddflow/ledger.jsonl" ] && wc -l < "$1/.git/sddflow/ledger.jsonl" | tr -d ' ' || echo 0; }
ctx() { jq -r '.hookSpecificOutput.additionalContext // empty' <<<"$OUT" 2>/dev/null; }
# pushrepo <name>: main plus feat/issue-7-x with one product-code commit; sets R, EV, TREE
pushrepo() { R="$(mkrepo "$1")"; branch "$R"; put "$R" src/a.js 3; commit "$R" work; TREE="$(git -C "$R" rev-parse 'HEAD^{tree}')"; }
run() { ledger_run "$R" "npm test" "$1" "${2:-$TREE}" observed feat/issue-7-x; }
P="git push origin feat/issue-7-x"
MD="$(cd "$HERE/../methodologies" && pwd)"
# R1: a commit with code and no spec
C="$(mkrepo m1)"; branch "$C"; put "$C" src/a.js 3; S="$(mkrepo m0)"; branch "$S"; put "$S" src/a.js 3
SDDFLOW_MODE=strict gate "$S" "git commit -m x"
for part in "sddflow R1" "S1 evidence is missing" "Ask the human lead"; do has "$ERR" "$part" "R1 recovery"; done
is "$OUT" "" "a refusal puts nothing on stdout"
SDDFLOW_MODE=learn gate "$C" "git commit -m x"
has "$(ctx)" "not blocked" "advice"; has "$(ctx)" "Ask the human lead" "recovery"
is "$ERR" "" "a learn explanation puts nothing on stderr"
SDDFLOW_MODE=learn gate "$C" "git commit -m x"
has "$(ctx)" "Ask the human lead" "approval requirement remains visible"
SDDFLOW_MODE=strict gate "$S" "git commit -m x"; has "$ERR" "Ask the human lead" "a strict refusal is given in full every time"
SDDFLOW_MODE=strikt gate "$S" "git commit -m x"; is "$RC" 2 "an unknown mode is strict"; has "$ERR" "strikt" "and every message names the value"
# R10: a commit with code, a spec and no checklist
K="$(mkrepo m10)"; branch "$K"; put "$K" src/a.js 3; put "$K" docs/specs/issue-7-x.md "" "**Status:** Approved"
SDDFLOW_MODE=strict gate "$K" "git commit -m x"
for part in "sddflow R10" "Missing:" "Document:" "To satisfy:" "sddflow:checklist" "waive R10" "<package>/methodologies/SPEC-FORMATTING.md"; do has "$ERR" "$part" "strict R10 refusal has: $part"; done
K2="$(mkrepo m10l)"; branch "$K2"; put "$K2" src/a.js 3; put "$K2" docs/specs/issue-7-x.md "" "**Status:** Approved"
SDDFLOW_MODE=learn gate "$K2" "git commit -m x"; has "$(ctx)" "not blocked" "learn R10 explanation says not blocked"; has "$(ctx)" "sddflow:checklist" "and names sddflow:checklist"
SDDFLOW_MODE=learn gate "$K2" "git commit -m x"; is "$(ctx | grep 'R10')" "sddflow R10: still missing (how: sddflow:checklist)" "R10 once per branch: the second time is the one line"
# R2 to R6 at a push: a failed Run, a passed Run on another tree, no records
pushrepo m2; run failed; run passed 2222222222222222222222222222222222222222
SDDFLOW_MODE=strict gate "$R" "$P"
for s in sddflow:red sddflow:review sddflow:e2e sddflow:audit; do has "$ERR" "$s" "strict push names $s"; done
has "$ERR" "<package>/methodologies/AGENT-TDD.md" "and the bundled file's absolute path"
SDDFLOW_MODE=learn gate "$R" "$P"; for s in sddflow:red sddflow:review sddflow:e2e sddflow:audit; do has "$(ctx)" "$s" "learn push names $s"; done
SDDFLOW_MODE=learn gate "$R" "$P"; has "$(ctx)" "sddflow R4: still missing (how: sddflow:review)" "learn push, second time: the one line"
# PR/MR open: R5, R9
SDDFLOW_MODE=strict gate "$R" "gh pr create --title t --body x"; has "$ERR" "sddflow:audit" "strict PR open names sddflow:audit"; has "$ERR" "sddflow:review" "and sddflow:review for R9"
# the autonomous final message: one line per rule, section and skill, one message
SDDFLOW_MODE=autonomous gate "$R" "gh pr create --title t --body x"
is "$RC" 2 "autonomous PR open blocks"; is "$(grep -c "leaving your hands" <<<"$ERR")" 1 "one message, one header"
for s in "sddflow R1" sddflow:red sddflow:review sddflow:audit sddflow:e2e; do has "$ERR" "$s" "the autonomous final message names $s"; done
has "$ERR" "§" "and each rule's section"
# exit-0 text is JSON and nothing else is on stdout
SDDFLOW_MODE=learn gate "$R" "$P"
is "$(jq -r '.hookSpecificOutput.hookEventName' <<<"$OUT")" PreToolUse "exit-0 text is JSON with the hook event name"
is "$(jq -r '.hookSpecificOutput | keys | join(",")' <<<"$OUT")" "additionalContext,hookEventName" "and only those keys"
is "$(wc -l <<<"$OUT" | tr -d ' ')" 1 "one JSON document on stdout"
SDDFLOW_MODE=off gate "$R" "$P"; is "$RC$OUT$ERR" 0 "off: exit 0, no output"
# a refusal that could not resolve the repository still leaves one could-not-look line in the hook's own repository (I5)
R="$(mkrepo f1)"; n0="$(nlines "$R")"
SDDFLOW_MODE=strict gate "$R" "git -C /nonexistent push"
is "$RC" 2 "strict: git -C /nonexistent push is refused"; is "$(( $(nlines "$R") - n0 ))" 1 "and exactly one ledger line is added"
is "$(jq -r 'select(.kind == null) | .outcome' "$R/.git/sddflow/ledger.jsonl" | tail -1)" could-not-look "and it is could-not-look"
# R2 and R3 say that a piped or chained gate run is not recorded
pushrepo pc; SDDFLOW_MODE=strict gate "$R" "git push origin feat/issue-7-x"
has "$ERR" "Gate runs that are piped, chained with ; or ||, backgrounded with &, or on several lines are not recorded, and a failure after && is not recorded; run the gate command on its own." "R3 or R2 could-not-look names the piped and chained rule"
run failed; SDDFLOW_MODE=strict gate "$R" "git push origin feat/issue-7-x"
has "$ERR" "backgrounded with &, or on several lines are not recorded" "a miss (a failed Run, no passed Run) names it too"
# off mode: an ambiguous command writes its off line; the repo is the one the command acts on (I7); no repo, no line
A="$(mkrepo off1)"; B="$(mkrepo off2)"; mkdir -p "$T/plain"
SDDFLOW_MODE=off gate "$A" 'git push origin "main'; is "$RC" 0 "off, ambiguous command: exit 0"
is "$(outcome "$A" -)" off "off, ambiguous command: the off line is written"
SDDFLOW_MODE=off gate "$A" "git -C $B commit -m x"; is "$(outcome "$B" -)" off "off: the line goes to the repo the command acts on"; is "$(nlines "$A")" 1 "and not to the hook's cwd repo"
# strict, ambiguous, and nothing resolves to a repo: exit 0 (section 5)
SDDFLOW_MODE=strict gate "$T/plain" 'git push origin "main'; is "$RC" 0 "strict, ambiguous command outside any repo: exit 0"
exit "$bad"
