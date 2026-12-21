#!/usr/bin/env bash
# R8 (spec 3.2): a staged file that crosses or grows past 300 lines is advised in every mode, never refused or deferred.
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
R="$(mkrepo r8)"; branch "$R"; put "$R" docs/old.txt 350; commit "$R" big
st() { SDDFLOW_MODE="${MODE:-strict}" gate "$R" "git commit -m x"; }
put "$R" docs/new.txt 301; st; is "$RC/$(outcome "$R" R8)" "0/advise" "a new file of 301 lines: advise, exit 0"; has "$ERR$(ctx)" "docs/new.txt is 301 lines" "the message names the file and its size"
git -C "$R" reset -q; put "$R" docs/new.txt 300; st; is "$RC/$(outcome "$R" R8)" "0/pass" "300 lines is not over the ceiling"
git -C "$R" reset -q; seq 1 360 > "$R/docs/old.txt"; git -C "$R" add docs/old.txt; st; is "$(outcome "$R" R8)" advise "a file already over, growing: advise"
git -C "$R" reset -q; seq 1 340 > "$R/docs/old.txt"; git -C "$R" add docs/old.txt; st; is "$(outcome "$R" R8)" pass "a file already over, shrinking: pass"
git -C "$R" reset -q; put "$R" docs/new.txt 301
for m in strict learn autonomous; do MODE=$m st; is "$RC/$(outcome "$R" R8)" "0/advise" "$m: R8 is advise and never blocks"; done
MODE=autonomous st; is "$OUT" "" "autonomous at a commit: nothing printed"
is "$(jq -r 'select(.rule == "R8") | .outcome' "$R/.git/sddflow/ledger.jsonl" | grep -c deferred)" 0 "no R8 line is ever deferred (M24)"
rm -f "$R/.git/sddflow/ledger.jsonl"; MODE=learn st; has "$(ctx)" "sddflow:constraints" "learn: the explanation names sddflow:constraints"
MODE=learn st; has "$(ctx)" "sddflow:constraints" "the repeat names it too"; lacks "$(ctx)" "Missing:" "and is one line"
# commit -a: an edited tracked file that grows past the ceiling is seen although nothing is staged
git -C "$R" reset -q; git -C "$R" commit -qam keep >/dev/null 2>&1; seq 1 360 > "$R/docs/old.txt"; SDDFLOW_MODE=strict gate "$R" "git commit -am x"
is "$(outcome "$R" R8)" advise "R8 sees the working-tree size under commit -a"
# a waiver does not silence R8, which only advises
git -C "$R" reset -q; put "$R" docs/new.txt 301; printf 'R8: x\n' > "$EV/WAIVERS.md"; ledger_declare_waiver "$R" feat/issue-7-x R8 "x"; st; is "$(outcome "$R" R8)" advise "a waiver does not waive R8"
# a path with a non-ASCII character is the file that exists
git -C "$R" reset -q; put "$R" "é.txt" 301; st; has "$ERR$(ctx)" "é.txt is 301 lines" "R8 sees a file with a non-ASCII name"
# a git that fails the one read the rule makes ($1 = the pattern in its arguments) and runs every other call as usual
failgit() { local d="$T/fail-$1"; mkdir -p "$d"; printf '#!/bin/sh\ncase "$*" in *"%s"*) exit 128 ;; esac\nexec %s "$@"\n' "$2" "$(command -v git)" > "$d/git"; chmod +x "$d/git"; echo "$d"; }
evidence() { jq -r --arg r "$2" 'select(.kind == null and .rule == $r) | .evidence // ""' "$1/.git/sddflow/ledger.jsonl" | tail -1; }
# a failed read is could-not-look, never pass (I6); the pass line says what was read
git -C "$R" reset -q; put "$R" docs/new.txt 300; st; is "$(outcome "$R" R8)" pass "R8 pass: 300 lines"
has "$(evidence "$R" R8)" "staged tree $(git -C "$R" write-tree)" "the R8 pass line names the staged tree it read"
git -C "$R" reset -q; put "$R" docs/new.txt 301
PATH="$(failgit r8 "show :docs/new.txt"):$PATH" SDDFLOW_MODE=strict gate "$R" "git commit -m x"
is "$(outcome "$R" R8)" could-not-look "a git show that fails: R8 is could-not-look, not pass"
# at a push the pass line names the scope range, and an empty scope is not-applicable
P8="$(mkrepo r8p)"; branch "$P8"; put "$P8" small.txt 5; commit "$P8"; SDDFLOW_MODE=autonomous gate "$P8" "gh pr create --title t --body x"; has "$(evidence "$P8" R8)" "scope " "the R8 pass line at a push names the scope range"
E="$(mkrepo r8e)"; branch "$E"; SDDFLOW_MODE=autonomous gate "$E" "gh pr create --title t --body x"; is "$(outcome "$E" R8)" not-applicable "R8 at a push with no commits in scope: not-applicable"
# the ledger reason for several misses joins them with ; and has no trailing ;
M="$(mkrepo r8m)"; branch "$M"; put "$M" a.txt 301; put "$M" b.txt 302; SDDFLOW_MODE=strict gate "$M" "git commit -m x"
is "$(jq -r 'select(.kind == null and .rule == "R8") | .reason' "$M/.git/sddflow/ledger.jsonl" | tail -1)" "a.txt is 301 lines (was 0);b.txt is 302 lines (was 0)" "R8 reason: two files joined by ;, no trailing ;"
exit "$bad"
