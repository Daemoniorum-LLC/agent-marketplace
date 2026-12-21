#!/usr/bin/env bash
# R7 (spec 3.2): a local-only document cited by section without a ticket key or the word attach is advised in every mode, never refused or deferred; mentions, tracked paths and bundled-guide citations by section and heading pass.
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
R="$(mkrepo r7)"; branch "$R"; mkdir -p "$R/docs/methodologies"; cp "$HERE/../methodologies/CODE-REVIEW.md" "$R/docs/methodologies/"; echo "doc" > "$R/docs/SPEC.md"
git -C "$R" add -A; git -C "$R" commit -qm tracked
K="AB""C-12"
cite() { git -C "$R" reset -q; mkdir -p "$(dirname "$R/${2:-notes.md}")"; printf '%s\n' "$1" > "$R/${2:-notes.md}"; git -C "$R" add -A "${2:-notes.md}"; SDDFLOW_MODE="${MODE:-strict}" gate "$R" "git commit -m x"; }
miss() { cite "$1" "${2:-}"; is "$RC/$(outcome "$R" R7)" "0/advise" "miss, exits 0, advise: $1"; }
pass() { cite "$1" "${2:-}"; is "$RC/$(outcome "$R" R7)" "0/pass" "passes: $1"; }
miss "see SPEC.md §7 Q2"; miss "see SPEC.md Q2"; miss "see [spec](SPEC.md#open-questions)"
miss "CODE-REVIEW.md §4"                                  # a tracked file of that basename elsewhere does not excuse it (M18)
miss "CODE-REVIEW.md §4 Not A Heading In The Guide"       # right file, wrong heading (M20)
miss "CODE-REVIEW.md §9 When It's Required"               # the number alone is not enough (M20)
miss "TDD-ROADMAP.md §2"; miss "see E2E-TEST-RESULTS.md §3"; miss "BRUNO-RUN-REPORT.json#results"
miss "SPEC.md §7 Q2" docs/other/notes2.md
pass "see SPEC.md §7 Q2 ($K)"; pass "SPEC.md Q2 -- attached to the ticket"; pass "SPEC.md#open-questions $K"
pass "CODE-REVIEW.md §4 When It's Required"               # a bundled guide cited by section and heading
pass "docs/methodologies/CODE-REVIEW.md §4"               # a path naming a tracked file
pass "see SPEC.md"; pass "cat SPEC.md"; pass "the E2E-TEST-RESULTS.md record"   # a name with no section reference is a mention
MODE=learn pass "SPEC.md" .gitignore
pass "SPEC.md §7" docs/notes.md                           # docs/SPEC.md is tracked, next to the changed file
miss "SPEC.md §7" docs/other/notes.md                          # not next to it, not at the root
for m in strict learn autonomous; do MODE=$m cite "SPEC.md §7 Q2"; is "$RC/$(outcome "$R" R7)" "0/advise" "$m: R7 never refuses and never defers"; done
MODE=autonomous cite "SPEC.md §7 Q2"; is "$OUT" "" "autonomous at a commit: nothing printed"
is "$(jq -r 'select(.rule == "R7") | .outcome' "$R/.git/sddflow/ledger.jsonl" | grep -c deferred)" 0 "no R7 line is ever deferred (M24)"
# learn: the full form once, then one line; the message asks for the key and offers the inferred one
rm -f "$R/.git/sddflow/ledger.jsonl"; MODE=learn cite "SPEC.md §7 Q2"
has "$(ctx)" "Verify access." "learn asks for accessible evidence"
MODE=learn cite "SPEC.md §7 Q2"
has "$(ctx)" "notes.md:1 cites SPEC.md. Cite a repository path" "second recovery line"
# the final moment of autonomous: one line per miss, exit 0, nothing blocks
printf 'R5: docs only\n' > "$EV/WAIVERS.md"; printf 'Worst: none\nCould not verify: x\nWaiver R5 in force\n' > "$T/body.md"
git -C "$R" reset -q; printf 'SPEC.md §7 Q2\nTDD-ROADMAP.md §1\n' > "$R/notes.md"; git -C "$R" add notes.md; git -C "$R" commit -qm cite
SDDFLOW_MODE=autonomous gate "$R" "gh pr create --title t --body-file $T/body.md"
is "$RC" 0 "autonomous PR open with only R7 misses: exit 0"; is "$(ctx | grep -c 'Verify access')" 2 "one line for each miss"
lacks "$(ctx)" "sddflow:e2e" "the autonomous R7 line names no skill"
# a longer name that merely ends in a record's name is not that record; two citations on one line are each judged
pass "see FOO-SPEC.md §3 here"; pass "07-SDDFLOW-SPEC.md §3"
miss "docs/SPEC.md §1 then SPEC.md §7 Q2"; is "$(jq -r 'select(.rule == "R7") | .reason' "$R/.git/sddflow/ledger.jsonl" | tail -1)" "notes.md:1 cites SPEC.md" "the second, bare citation is the one named"
miss "SPEC.md §1 and TDD-ROADMAP.md §2"; has "$(jq -r 'select(.rule == "R7") | .reason' "$R/.git/sddflow/ledger.jsonl" | tail -1)" "TDD-ROADMAP.md" "both bare citations are named"
# R7 and R8 are advice that no waiver silences
printf 'R7: x\nR8: x\n' > "$EV/WAIVERS.md"; cite "SPEC.md §7 Q$RANDOM"; is "$(outcome "$R" R7)" advise "a WAIVERS.md line does not waive R7"
rm -f "$EV/WAIVERS.md"; ledger_declare_waiver "$R" feat/issue-7-x R7 "x"; cite "SPEC.md §7 Q$RANDOM"; is "$(outcome "$R" R7)" advise "a declared waiver does not waive R7"
# the label says what happened: strict advice is not "blocked"
rm -f "$R/.git/sddflow/ledger.jsonl"; MODE=strict cite "SPEC.md §7 Q$RANDOM"; has "$(ctx)" "[strict, not blocked]" "a strict R7 message is labelled not blocked"; lacks "$(ctx)" "strict, blocked" "and never blocked"
# a git that fails the one read the rule makes ($1 = the pattern in its arguments) and runs every other call as usual
failgit() { local d="$T/fail-$1"; mkdir -p "$d"; printf '#!/bin/sh\ncase "$*" in *"%s"*) exit 128 ;; esac\nexec %s "$@"\n' "$2" "$(command -v git)" > "$d/git"; chmod +x "$d/git"; echo "$d"; }
evidence() { jq -r --arg r "$2" 'select(.kind == null and .rule == $r) | .evidence // ""' "$1/.git/sddflow/ledger.jsonl" | tail -1; }
# a failed read is could-not-look, never pass (I6); the pass line says what was read
cite "see CODE-REVIEW.md here" ; is "$(outcome "$R" R7)" pass "R7 pass: a citation of a tracked file"
has "$(evidence "$R" R7)" "staged tree $(git -C "$R" write-tree)" "the R7 pass line names the staged tree it read"
# the staged tree in the evidence is hashed without writing to the repo's object store (I3): a new directory needs a new tree object
git -C "$R" reset -q; mkdir -p "$R/fresh$RANDOM"; d="$(ls -d "$R"/fresh* | tail -1)"; printf '%s\n' "see CODE-REVIEW.md here" > "$d/n.md"; git -C "$R" add -A "$d"
o0="$(find "$R/.git/objects" -type f | wc -l)"; SDDFLOW_MODE=strict gate "$R" "git commit -m x"
is "$(outcome "$R" R7)" pass "R7 pass on a file in a new directory"; has "$(evidence "$R" R7)" "staged tree" "its evidence names the staged tree"
is "$(find "$R/.git/objects" -type f | wc -l)" "$o0" "the commit gate writes no object to the repo (I3)"
git -C "$R" reset -q; rm -rf "$d"
git -C "$R" reset -q; printf '%s\n' "see SPEC.md Q2" > "$R/notes.md"; git -C "$R" add notes.md
PATH="$(failgit r7 -U0):$PATH" SDDFLOW_MODE=strict gate "$R" "git commit -m x"
is "$(outcome "$R" R7)" could-not-look "a git diff that fails: R7 is could-not-look, not pass"
# an empty scope at a push has nothing to read
E="$(mkrepo r7e)"; branch "$E"; SDDFLOW_MODE=autonomous gate "$E" "gh pr create --title t --body x"; is "$(outcome "$E" R7)" not-applicable "R7 at a push with no commits in scope: not-applicable"
exit "$bad"
