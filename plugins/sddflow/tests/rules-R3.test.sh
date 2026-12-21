#!/usr/bin/env bash
# R3 (spec 3.2): a passed Run whose tree equals the tree of the commit being pushed; the pushed ref decides; a waiver is waived, never pass.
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
pushrepo r3; run failed; run passed "1111111111111111111111111111111111111111"
SDDFLOW_MODE=strict gate "$R" "$P"
is "$(outcome "$R" R3)" refuse "a passed Run on another tree does not count"; has "$ERR" "${TREE:0:12}" "the refusal names the tree being pushed"
run passed; SDDFLOW_MODE=strict gate "$R" "$P"; is "$(outcome "$R" R3)" pass "a passed Run on the pushed tree: pass"
# a later commit changes the tree: the old Run no longer counts
put "$R" src/b.js 2; commit "$R" more; SDDFLOW_MODE=strict gate "$R" "$P"; is "$(outcome "$R" R3)" refuse "a Run on an older tree is not the pushed tree"
# the pushed ref decides, not the checked-out one
SDDFLOW_MODE=strict gate "$R" "git push origin HEAD~1:refs/heads/other"; is "$(outcome "$R" R3)" pass "pushing HEAD~1 is checked against HEAD~1's tree"
SDDFLOW_MODE=strict gate "$R" "git -C $R push"; is "$(outcome "$R" R3)" refuse "git -C repo push is judged against that repo"
printf 'R3: no quality gate\n' > "$EV/WAIVERS.md"; SDDFLOW_MODE=strict gate "$R" "$P"; is "$(outcome "$R" R3)" waived "a waiver: waived"
D="$(mkrepo r3d)"; branch "$D"; put "$D" notes.md 2 w; commit "$D"; SDDFLOW_MODE=strict gate "$D" "$P"; is "$(outcome "$D" R3)" not-applicable "docs only: not-applicable"
# options and values before the refs: -c k=v, -o value, --repo value do not become the pushed ref
rm -f "$R/.git/sddflow/feat-issue-7-x/WAIVERS.md"; run passed; SDDFLOW_MODE=strict gate "$R" "git -c core.x=y push origin feat/issue-7-x"; is "$(outcome "$R" R3)" refuse "git -c k=v push: the ref is still feat/issue-7-x (the passed run was on an older tree)"
has "$ERR" "feat/issue-7-x" "and the refusal names the ref, not core.x=y"
SDDFLOW_MODE=strict gate "$R" "git push -o ci.skip origin HEAD~1:refs/heads/other"; is "$(outcome "$R" R3)" pass "a push option value is not the remote"
# an untracked scratch file in the working tree does not make the passed run miss the pushed tree
pushrepo r3u; echo '{}' > "$R/package.json"; git -C "$R" add package.json; commit "$R" pkg; echo scratch > "$R/scratch.txt"
jq -nc --arg d "$R" '{hook_event_name:"PostToolUse",tool_name:"Bash",cwd:$d,tool_input:{command:"npm test"},tool_response:{}}' | bash "$HERE/../hooks/observe.sh"
printf 'R4: x\nR6: x\n' > "$EV/WAIVERS.md"; SDDFLOW_MODE=strict gate "$R" "$P"
is "$(outcome "$R" R3)" pass "R3 passes with an untracked scratch file present"
# a compound command: the push is read from the segment that holds the verb, not from the first segment
pushrepo r3c
for c in "git add -A && git push origin main" "git add -A; git push origin main" "git add -A || git push origin main"; do
  SDDFLOW_MODE=autonomous gate "$R" "$c"; is "$RC" 2 "autonomous: '$c' is a push to the base, a final moment"
done
SDDFLOW_MODE=autonomous gate "$R" "git push origin feat/issue-7-x; echo done"; is "$RC" 0 "autonomous: a push to the work branch followed by echo is not final"
run passed "$(git -C "$R" rev-parse 'HEAD~1^{tree}')"; printf 'R4: x\nR6: x\n' > "$EV/WAIVERS.md"
SDDFLOW_MODE=strict gate "$R" "git add -A && git push origin HEAD~1:refs/heads/other"; is "$(outcome "$R" R3)" pass "strict, compound: R3 compares the Run against the ref the push names (HEAD~1), not HEAD"
SDDFLOW_MODE=strict gate "$R" "git add -A && git push origin HEAD:refs/heads/other"; is "$(outcome "$R" R3)" refuse "strict, compound: pushing HEAD with a Run only on HEAD~1's tree is refused"
# the push is the segment that matches the git push command, not the first segment with the word push in it
for c in "git stash push && git push origin main" "echo push; git push origin main"; do
  SDDFLOW_MODE=autonomous gate "$R" "$c"; is "$RC" 2 "autonomous: '$c' is a push to the base, a final moment"
done
SDDFLOW_MODE=autonomous gate "$R" "git stash push && git push origin feat/issue-7-x"; is "$RC" 0 "autonomous: an earlier stash push does not make a push to the work branch final"
SDDFLOW_MODE=strict gate "$R" "git stash push && git push origin HEAD~1:main"; is "$(outcome "$R" R3)" pass "strict: after a stash push, R3 compares against HEAD~1, the ref the push names"
exit "$bad"
