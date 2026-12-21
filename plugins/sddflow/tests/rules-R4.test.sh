#!/usr/bin/env bash
# R4 (spec 3.2, 3.9): a current CODE-REVIEW.md with a valid block whose commit names the latest commit in scope; missing and
# stale records are refused; a record with no valid block, unfilled or written before the block existed, is could-not-look.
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
pushrepo r4; run failed; run passed
f() { SDDFLOW_MODE=strict gate "$R" "$P"; }
f; is "$(outcome "$R" R4)" refuse "no review record: refused"; has "$ERR" "<evidence>" "the refusal names the path looked at"
printf '# Code review\n\n**Worst:** none\n\nsome findings\n' > "$EV/CODE-REVIEW.md"; touch -d '+1 hour' "$EV/CODE-REVIEW.md"
f; is "$RC/$(outcome "$R" R4)" "2/could-not-look" "a record with no block: could-not-look, and strict blocks"; has "$ERR" "no sddflow-record block" "and it says so"; has "$ERR" "sddflow:review" "naming the skill that rewrites it"
record_write "$EV/CODE-REVIEW.md" review "$(git -C "$R" rev-parse HEAD)"; touch -d '+1 hour' "$EV/CODE-REVIEW.md"
f; is "$(outcome "$R" R4)" pass "a current record with the line: pass"
touch -d '2001-01-01' "$EV/CODE-REVIEW.md"; f
is "$(outcome "$R" R4)" refuse "a record older than the latest commit in scope: stale, refused"; has "$ERR" "older than the latest commit" "the message says stale"; has "$ERR" "epoch" "and gives both times"
printf '# Code review\n\n## Findings\n\n<fill in>\n\n' > "$EV/CODE-REVIEW.md"; touch -d '+1 hour' "$EV/CODE-REVIEW.md"; f
is "$(outcome "$R" R4)" could-not-look "an unfilled template has no valid block: could-not-look, never pass"
SDDFLOW_MODE=learn gate "$R" "$P"; is "$RC" 0 "learn: exit 0"
# commit must name the latest commit in scope, in full or as a prefix of at least 7 hex digits, and the file must be at least as new
C1="$(git -C "$R" rev-parse HEAD)"; put "$R" src/b.js 2; commit "$R" more; C2="$(git -C "$R" rev-parse HEAD)"; run failed "$(git -C "$R" rev-parse 'HEAD^{tree}')"; run passed "$(git -C "$R" rev-parse 'HEAD^{tree}')"
record_write "$EV/CODE-REVIEW.md" review "$C1"; touch -d '+1 hour' "$EV/CODE-REVIEW.md"; f
is "$(outcome "$R" R4)" refuse "commit names an earlier commit in scope, the file newer than the latest: stale, refused"; has "$ERR" "${C1:0:12}" "the message gives the record's commit"; has "$ERR" "${C2:0:12}" "and the latest commit in scope"
record_write "$EV/CODE-REVIEW.md" review "${C2:0:7}"; touch -d '+1 hour' "$EV/CODE-REVIEW.md"; f; is "$(outcome "$R" R4)" pass "commit a 7-digit prefix of the latest commit in scope: pass"
record_write "$EV/CODE-REVIEW.md" review "$C2"; touch -d '2001-01-01' "$EV/CODE-REVIEW.md"; f; is "$(outcome "$R" R4)" refuse "commit names the latest, the file older than it: stale, refused"
has "$ERR" "the record's commit ${C2:0:12}" "the file-time message names the record's commit, labelled"; has "$ERR" "the latest commit in scope ${C2:0:12}" "and the latest commit in scope, labelled, though they are equal"
rm "$EV/CODE-REVIEW.md"; printf 'R4: trivial change\n' > "$EV/WAIVERS.md"; f; is "$(outcome "$R" R4)" waived "a waiver: waived"
D="$(mkrepo r4d)"; branch "$D"; put "$D" notes.md 2 w; commit "$D"; SDDFLOW_MODE=strict gate "$D" "$P"; is "$(outcome "$D" R4)" not-applicable "docs only: not-applicable"
exit "$bad"
