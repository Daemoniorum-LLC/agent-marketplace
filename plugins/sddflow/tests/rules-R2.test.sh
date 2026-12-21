#!/usr/bin/env bash
# R2 (spec 3.2): a failed Run then a passed Run of a quality-gate command, or a declared red then a passed Run; could-not-look with no run at all; waived, not-applicable and deferred are never pass.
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
pushrepo r2
SDDFLOW_MODE=strict gate "$R" "$P"
is "$(outcome "$R" R2)" could-not-look "no run recognised or declared: could-not-look, not a pass"; is "$RC" 2 "strict blocks on it"
run passed
SDDFLOW_MODE=strict gate "$R" "$P"
is "$(outcome "$R" R2)" refuse "only a passed Run: R2 is refused (no red seen)"; has "$ERR" "no failed Run followed by a passed Run" "the refusal says what is missing"
SDDFLOW_MODE=learn gate "$R" "$P"; is "$(outcome "$R" R2)" advise "learn: advise"; is "$RC" 0 "learn: exit 0"
SDDFLOW_MODE=autonomous gate "$R" "$P"; is "$(outcome "$R" R2)" deferred "autonomous push to a work branch: deferred"; is "$RC" 0 "autonomous: exit 0 while working"
has "$OUT" "R2" "autonomous push prints one line listing what is still owed"
rm "$R/.git/sddflow/ledger.jsonl"; run failed "0000000000000000000000000000000000000000"; run passed
SDDFLOW_MODE=strict gate "$R" "$P"; is "$(outcome "$R" R2)" pass "a failed Run then a passed Run: pass"
is "$(jq -r 'select(.rule == "R2" and .outcome == "pass") | .evidence' "$R/.git/sddflow/ledger.jsonl" | tail -1)" "$R/.git/sddflow/ledger.jsonl" "the pass names the ledger as its evidence"
rm "$R/.git/sddflow/ledger.jsonl"; ledger_declare_red "$R" feat/issue-7-x "npm test" "1 failing"; run passed
SDDFLOW_MODE=strict gate "$R" "$P"; is "$(outcome "$R" R2)" pass "a declared red then a passed Run: pass"
rm "$R/.git/sddflow/ledger.jsonl"; run passed; run failed
SDDFLOW_MODE=strict gate "$R" "$P"; is "$(outcome "$R" R2)" refuse "passed then failed is not red-then-green"
printf 'R2: no quality gate in this repo\n' > "$EV/WAIVERS.md"; SDDFLOW_MODE=strict gate "$R" "$P"; is "$(outcome "$R" R2)" waived "a waiver: waived, not pass"
rm "$EV/WAIVERS.md"
# docs only in scope: not applicable
D="$(mkrepo r2d)"; branch "$D"; put "$D" notes.md 2 words; commit "$D"; SDDFLOW_MODE=strict gate "$D" "$P"
is "$(outcome "$D" R2)" not-applicable "a docs-only scope: R2 is not-applicable"
# tests only in scope: no product code, so not R2
Q="$(mkrepo r2t)"; branch "$Q"; put "$Q" tests/a.test.js 2; commit "$Q"; SDDFLOW_MODE=strict gate "$Q" "$P"
is "$(outcome "$Q" R2)" not-applicable "a tests-only scope: R2 is not-applicable (product code only)"
# a command that is not a gated moment writes nothing
n0="$(nlines "$R")"; SDDFLOW_MODE=strict gate "$R" "git status"; is "$RC$(nlines "$R")" "0$n0" "git status is not a gated moment: exit 0, no ledger line"
# the time floor and the order: Runs are judged by when they happened, not by where they sit in the file
rl() { jq -nc --arg a "$1" --arg s "$2" --arg t "$TREE" '{at:$a,kind:"run",branch:"feat/issue-7-x",command:"npm test",status:$s,tree:$t,source:"observed"}' >> "$R/.git/sddflow/ledger.jsonl"; }
fut1="$(date -u -d '+1 hour' +%Y-%m-%dT%H:%M:%SZ)"; fut2="$(date -u -d '+2 hours' +%Y-%m-%dT%H:%M:%SZ)"
rm -f "$R/.git/sddflow/ledger.jsonl"; rl 2001-01-01T00:00:00Z failed; rl "$fut1" passed
SDDFLOW_MODE=strict gate "$R" "$P"; is "$(outcome "$R" R2)" refuse "a failed Run from before the scope began does not make a red"
rm -f "$R/.git/sddflow/ledger.jsonl"; rl "$fut2" passed; rl "$fut1" failed
SDDFLOW_MODE=strict gate "$R" "$P"; is "$(outcome "$R" R2)" pass "failed at one time, passed at a later one: a red then a green, whatever order the lines were written"
rm -f "$R/.git/sddflow/ledger.jsonl"; rl "$fut1" passed; rl "$fut2" failed
SDDFLOW_MODE=strict gate "$R" "$P"; is "$(outcome "$R" R2)" refuse "passed at one time, failed at a later one: not a red then a green"
exit "$bad"
