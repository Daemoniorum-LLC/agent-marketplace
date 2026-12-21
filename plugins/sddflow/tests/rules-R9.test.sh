#!/usr/bin/env bash
# R9 (spec 3.2): the PR/MR body given on the command has a Worst line, a Could not verify line and each waiver in force; a body that cannot be read is could-not-look.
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
R="$(mkrepo r9)"; branch "$R"; put "$R" notes.md 2 words; commit "$R"; printf 'R5: docs only\n' > "$EV/WAIVERS.md"
pr() { SDDFLOW_MODE="${MODE:-strict}" gate "$R" "$1"; }
GOOD='Worst: none
Could not verify: nothing
Waivers: R5 (docs only)'
pr "gh pr create --title t --body \"$GOOD\""; is "$RC/$(outcome "$R" R9)" "0/pass" "a body with Worst, Could not verify and the waiver: pass"
printf '%s\n' "$GOOD" > "$T/b.md"; pr "gh pr create --title t --body-file $T/b.md"; is "$RC/$(outcome "$R" R9)" "0/pass" "--body-file is read"
# A quoted delimiter's body is literal text, so the heredoc inside $( ) is read (spec 05 3.5); an unquoted one is not.
pr "gh pr create --title t --body \"\$(cat <<'EOF'
$GOOD
EOF
)\""; is "$RC/$(outcome "$R" R9)" "0/pass" "a quoted-heredoc body inside a command substitution is read: pass"
pr "gh pr create --title t --body \"\$(cat <<'EOF'
Could not verify: nothing
Waivers: R5 (docs only)
EOF
)\""; is "$RC/$(outcome "$R" R9)" "2/refuse" "a quoted-heredoc body with no Worst line is refused, so R9 read it"; has "$ERR" "no 'Worst' line" "and it says so"
pr "gh pr create --title t --body \"\$(cat <<EOF
$GOOD
EOF
)\""; is "$RC/$(outcome "$R" "-")" "2/could-not-look" "an unquoted-delimiter heredoc inside a command substitution cannot be read: could-not-look, strict blocks"; has "$ERR" "quoting" "and says to simplify the quoting"
pr "glab mr create --title t --description \"$GOOD\""; is "$RC/$(outcome "$R" R9)" "0/pass" "glab --description is read"
pr "gh pr create --title t --body 'Could not verify: x. Waiver R5'"; is "$RC/$(outcome "$R" R9)" "2/refuse" "no Worst line: refused"; has "$ERR" "no 'Worst' line" "and it says so"
pr "gh pr create --title t --body 'Worst: none. Waiver R5'"; is "$(outcome "$R" R9)" refuse "no Could not verify line: refused"
pr "gh pr create --title t --body 'Worst: none
Could not verify: x'"; is "$(outcome "$R" R9)" refuse "a waiver in force that the body does not list: refused"; has "$ERR" "each waiver" "and it says so"
pr "gh pr create --fill"; is "$RC/$(outcome "$R" R9)" "2/could-not-look" "--fill: could-not-look, and strict blocks"; has "$ERR" "--body-file" "asking for --body-file"
MODE=learn pr "gh pr create --web"; is "$RC/$(outcome "$R" R9)" "0/could-not-look" "learn: --web is could-not-look, exit 0"
MODE=learn pr "gh pr create --title t --body 'nothing'"; is "$RC/$(outcome "$R" R9)" "0/advise" "learn: a bad body is advise, exit 0"
MODE=autonomous pr "gh pr create --title t --body 'nothing'"; is "$RC/$(outcome "$R" R9)" "2/refuse" "autonomous: a bad body blocks at the PR/MR open"
MODE=autonomous pr "gh pr create --title t --body \"$GOOD\""; is "$RC/$(outcome "$R" R9)" "0/pass" "autonomous: a good body passes"
# two or more waivers missing from the body: the check must not stop at the first one it finds
printf 'R1: x\nR2: x\nR5: docs only\n' > "$EV/WAIVERS.md"; printf 'Worst: none\nCould not verify: x\n' > "$T/two.md"
pr "gh pr create --title t --body-file $T/two.md"; is "$RC/$(outcome "$R" R9)" "2/refuse" "three waivers, none listed: refused"; has "$ERR" "missing: R1 R2 R5" "and all of them are named"
printf 'Worst: none\nCould not verify: x\nR1 R2 R5\n' > "$T/all.md"; pr "gh pr create --title t --body-file $T/all.md"; is "$(outcome "$R" R9)" pass "all three listed: pass"
# gh's -d is --draft, not a body; glab's -d is the description
pr "gh pr create --draft -d --title t --body-file $T/all.md"; is "$(outcome "$R" R9)" pass "gh -d is a flag and does not swallow the next word"
pr "glab mr create -d 'Worst: a
Could not verify: b R1 R2 R5'"; is "$(outcome "$R" R9)" pass "glab -d is the description"
# a pass line says what was read
pr "gh pr create --title t --body-file $T/all.md"; is "$(outcome "$R" R9)" pass "R9 pass again"
has "$(jq -r 'select(.kind == null and .rule == "R9") | .evidence // ""' "$R/.git/sddflow/ledger.jsonl" | tail -1)" "the PR/MR body given on the command" "the R9 pass line names the body it read"
# the review block (3.9 "R9 and the review block"): the body's Worst line must contain the block's worst, in any case
HS="$(git -C "$R" rev-parse HEAD)"; wb() { printf 'Worst: %s\nCould not verify: x\nR1 R2 R5\n' "$1" > "$T/w.md"; pr "gh pr create --title t --body-file $T/w.md"; }
record_write "$EV/CODE-REVIEW.md" review "$HS" '{"worst":"Correctness"}'
wb "correctness: one off-by-one"; is "$RC/$(outcome "$R" R9)" "0/pass" "the body's Worst line names the block's worst in another case: pass"
wb "design"; is "$RC/$(outcome "$R" R9)" "2/refuse" "the body's Worst line names a different category: refused"; has "$ERR" "Correctness" "the message gives the block's worst"; has "$ERR" "design" "and the body's Worst line"
printf '# Code review\n\nWorst: design\nCould not verify: x\n' > "$EV/CODE-REVIEW.md"
wb "design"; is "$RC/$(outcome "$R" R9)" "2/could-not-look" "a review record with no valid block: could-not-look"; has "$ERR" "no sddflow-record block" "and it says so"
# worst is compared exactly as the record holds it: a value with a newline or regex characters is one value, never a pattern
for wv in 'design\nnone' 'a|b'; do
  record_write "$EV/CODE-REVIEW.md" review "$HS" "{\"worst\":\"$wv\"}"
  wb "design"; is "$RC/$(outcome "$R" R9)" "2/refuse" "worst \"$wv\" (JSON) and a body Worst line of design: a miss, refused"
done
# a worst with no ASCII letter or digit fails the review schema, so the block is invalid and R9 cannot compare (3.9)
for wv in '\n' '.*'; do
  record_write "$EV/CODE-REVIEW.md" review "$HS" "{\"worst\":\"$wv\"}"
  wb "design"; is "$RC/$(outcome "$R" R9)" "2/could-not-look" "worst \"$wv\" (JSON) has no letter or digit: an invalid block, could-not-look"
done
# worst is compared with the white space around it removed
record_write "$EV/CODE-REVIEW.md" review "$HS" '{"worst":" security "}'
wb "Security: one injection path"; is "$RC/$(outcome "$R" R9)" "0/pass" "a worst padded with spaces and a body naming it: pass"
# an ESC in worst reaches stderr as a visible escape, never as a raw terminal control byte
record_write "$EV/CODE-REVIEW.md" review "$HS" '{"worst":"\u001b[31mred"}'; wb "design"
is "$RC/$(outcome "$R" R9)" "2/refuse" "a worst with an ESC in it and a body Worst line of design: refused"
grep -q $'\x1b' "$T/err" && nok "stderr carries a raw ESC byte" || ok "stderr carries no raw ESC byte"; has "$ERR" '\x1b[31mred' "the ESC is shown as \\x1b"
# a NUL in worst: compared and shown from inside jq, never decoded into a shell variable
record_write "$EV/CODE-REVIEW.md" review "$HS" '{"worst":"sec\u0000urity"}'; wb "design"
is "$RC/$(outcome "$R" R9)" "2/refuse" "a worst with a NUL in it and a body Worst line of design: refused"
is "$(grep -c 'warning:' "$T/err")" 0 "and stderr has no shell warning"; has "$ERR" 'sec\x00urity' "the NUL is shown as \\x00"
rm "$EV/CODE-REVIEW.md"; wb "design"; is "$RC/$(outcome "$R" R9)" "0/pass" "no review record: the body alone decides"
# a two-digit rule id: an R10 waiver is read, and R10 in the body is not R1
printf 'R10: no checklist for this fix\n' > "$EV/WAIVERS.md"; printf 'Worst: none\nCould not verify: x\n' > "$T/w10.md"
pr "gh pr create --title t --body-file $T/w10.md"; is "$RC/$(outcome "$R" R9)" "2/refuse" "an R10 waiver in WAIVERS.md that the body does not list: refused"; has "$ERR" "missing: R10" "and R10 is named"
printf 'Worst: none\nCould not verify: x\nWaivers: R10\n' > "$T/w10.md"; pr "gh pr create --title t --body-file $T/w10.md"; is "$(outcome "$R" R9)" pass "the body lists R10: pass"
printf 'R1: no spec\n' > "$EV/WAIVERS.md"; pr "gh pr create --title t --body-file $T/w10.md"
is "$RC/$(outcome "$R" R9)" "2/refuse" "an R1 waiver and a body that lists only R10: refused, R10 is not R1"; has "$ERR" "missing: R1 " "and R1 is named"
exit "$bad"
