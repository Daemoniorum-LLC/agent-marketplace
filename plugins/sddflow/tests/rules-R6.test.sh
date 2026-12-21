#!/usr/bin/env bash
# R6 (spec 3.2, 3.9): E2E-TEST-RESULTS.md with a valid block whose ran_against is a commit in scope; a missing or out-of-scope
# record is refused; a record with no valid block (unfilled, no ran_against) is could-not-look; a waiver is waived.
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
. "$HERE/../hooks/lib/ledger.sh"; . "$HERE/records.sh"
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
pushrepo r6; run failed; run passed; SHA="$(git -C "$R" rev-parse HEAD)"; OLD="$(git -C "$R" rev-parse main)"
f() { SDDFLOW_MODE=strict gate "$R" "$P"; }
f; is "$(outcome "$R" R6)" refuse "no live evidence: refused"; has "$ERR" "E2E-TEST-RESULTS.md" "the refusal names the file"
record_write "$EV/E2E-TEST-RESULTS.md" e2e "$SHA"; f; is "$(outcome "$R" R6)" pass "evidence naming a commit in scope: pass"
record_write "$EV/E2E-TEST-RESULTS.md" e2e "$SHA" "{\"ran_against\":\"$OLD\"}"; f; is "$(outcome "$R" R6)" refuse "a commit outside scope: refused"; has "$ERR" "outside the scope" "and says so"
printf '# E2E\n\nit worked, trust me, ran against %s\n' "$SHA" > "$EV/E2E-TEST-RESULTS.md"; f; is "$(outcome "$R" R6)" could-not-look "no block, though the prose names a commit in scope: could-not-look, never pass"; has "$ERR" "no sddflow-record block" "and says so"
record_write "$EV/E2E-TEST-RESULTS.md" e2e "$SHA" "{\"ran_against\":\"${SHA:0:7}\"}"; f; is "$(outcome "$R" R6)" pass "ran_against a 7-digit prefix of a commit in scope: pass"
record_write "$EV/E2E-TEST-RESULTS.md" e2e "$SHA" '{"ran_against":"0000000"}'; f; is "$(outcome "$R" R6)" refuse "ran_against that is no commit at all: refused"
printf '# E2E\n\n<paste output>\n' > "$EV/E2E-TEST-RESULTS.md"; f; is "$(outcome "$R" R6)" could-not-look "an unfilled template has no valid block: could-not-look"
rm "$EV/E2E-TEST-RESULTS.md"; printf 'R6: no running-service boundary\n' > "$EV/WAIVERS.md"; f; is "$(outcome "$R" R6)" waived "a waiver stating there is no boundary: waived"
Q="$(mkrepo r6t)"; branch "$Q"; put "$Q" tests/a.test.js 2; commit "$Q"; SDDFLOW_MODE=strict gate "$Q" "$P"; is "$(outcome "$Q" R6)" not-applicable "tests only: not-applicable"
exit "$bad"
