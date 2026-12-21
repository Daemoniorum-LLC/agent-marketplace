#!/usr/bin/env bash
# Bare repo (spec 9): a fixture with one source file, one commit, no remote, no manifest, no docs and no plugin files. Learn, autonomous and strict walk commit, push and PR open; the plugin writes only under the git directory (I1, I3).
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
R="$(mkrepo bare)"; rm -f "$R/README.md"; mkdir -p "$R/src"; echo 'int main(){return 0;}' > "$R/src/main.c"; git -C "$R" add -A; git -C "$R" commit -qm src --amend
[ -z "${BARE_PLANT:-}" ] || : > "$R/.sddflow"         # the must-fail run plants a plugin file here
files() { (cd "$R" && find . -path ./.git -prune -o -type f -print | sort | paste -sd, -); }
F0="$(files)"; is "$F0" "./src/main.c" "the fixture is one source file, no manifest, no docs, no plugin files"
git -C "$R" remote | grep -q . && nok "the fixture has a remote" || ok "the fixture has no remote"
git -C "$R" checkout -q -b work; EV="$R/.git/sddflow/work"; mkdir -p "$EV"
edit() { echo "/* $RANDOM */" >> "$R/src/main.c"; git -C "$R" add src/main.c; }
nrules() { jq -r --arg m "$1" 'select(.kind == null and .moment == $m) | .rule' "$R/.git/sddflow/ledger.jsonl" | sort -u | paste -sd, -; }
rm -f "$R/.git/sddflow/ledger.jsonl"
# learn: every moment exits 0 and writes a line for each of its rules
edit; SDDFLOW_MODE=learn gate "$R" "git commit -m x"; is "$RC" 0 "learn: commit exits 0"; is "$(nrules commit)" "R1,R10,R7,R8" "learn: a line for R1, R10, R7, R8 at commit"
has "$(ctx)" "S1 evidence" "learn: R1's explanation appears the first time"
git -C "$R" commit -qm one; edit; SDDFLOW_MODE=learn gate "$R" "git commit -m y"; has "$(ctx)" "S1 evidence" "learn repeats recovery"
git -C "$R" commit -qm two
SDDFLOW_MODE=learn gate "$R" "git push origin work"; is "$RC" 0 "learn: push exits 0"; is "$(nrules push)" "R2,R3,R4,R5,R6" "learn: a line for each push rule"
SDDFLOW_MODE=learn gate "$R" "gh pr create --title t --body x"; is "$RC" 0 "learn: PR open exits 0"; is "$(nrules pr-open)" "R5,R9" "learn: a line for R5 and R9"
# autonomous: commit and a work-branch push never block and write deferred lines; the final moments block with one message
rm -f "$R/.git/sddflow/ledger.jsonl"; edit
SDDFLOW_MODE=autonomous gate "$R" "git commit -m x"; is "$RC" 2 "autonomous commit blocked"; is "$(outcome "$R" R1)" refuse "R1 required immediately"
git -C "$R" commit -qm three
SDDFLOW_MODE=autonomous gate "$R" "git push origin work"; is "$RC" 0 "autonomous: a push to a work branch exits 0"; has "$(ctx)" "still owed" "with one line of what is owed"; lacks "$(ctx)" "Missing:" "and no explanation"
SDDFLOW_MODE=autonomous gate "$R" "gh pr create --title t --body x"; is "$RC" 2 "autonomous: PR open exits 2"
for r in R1 R2 R3 R4 R5 R6 R9; do has "$ERR" "sddflow $r" "the one message lists $r"; done
git -C "$R" checkout -q main; git -C "$R" merge -q work; SDDFLOW_MODE=autonomous gate "$R" "git push origin main"; is "$RC" 2 "autonomous: a push to the base branch is a final moment"; has "$ERR" "sddflow R1" "and lists what is owed"
git -C "$R" checkout -q work
for c in "git push origin HEAD:main" "git push origin work:main" "git push origin work:refs/heads/main" "git push origin +HEAD:main"; do
  SDDFLOW_MODE=autonomous gate "$R" "$c"; is "$RC" 2 "autonomous: the destination decides, not the source: $c"; done
SDDFLOW_MODE=autonomous gate "$R" "git push origin main:work"; is "$RC" 0 "autonomous: pushing main to a work branch is not a final moment"
# strict: every moment refuses with the four-part message, then evidence or waivers are added one rule at a time
edit; SDDFLOW_MODE=strict gate "$R" "git commit -m x"; is "$RC" 2 "strict: commit exits 2"; has "$ERR" "Ask the human lead" "with the recovery"
printf 'R1: bare repo, no spec\n' > "$EV/WAIVERS.md"; SDDFLOW_MODE=strict gate "$R" "git commit -m x"; is "$RC" 2 "strict: R1 cannot be waived"
git -C "$R" commit -qm four
for r in R2 R3 R4 R6; do SDDFLOW_MODE=strict gate "$R" "git push origin work"; is "$RC" 2 "strict: push still exits 2 with $r owed"; printf '%s: bare repo\n' "$r" >> "$EV/WAIVERS.md"; done
SDDFLOW_MODE=strict gate "$R" "git push origin work"; is "$RC" 0 "strict: push exits 0 once R2, R3, R4 and R6 are waived (R5 only advises at a push)"
SDDFLOW_MODE=strict gate "$R" "gh pr create --title t --body x"; is "$RC" 2 "strict: PR open exits 2"
printf 'R5: bare repo\n' >> "$EV/WAIVERS.md"; SDDFLOW_MODE=strict gate "$R" "gh pr create --title t --body x"; is "$RC" 2 "strict: PR open still exits 2 with the body missing R9's lines"
B="$T/body.md"; printf 'Worst: none\nCould not verify: all\nWaivers in force: R1 R2 R3 R4 R5 R6\n' > "$B"
SDDFLOW_MODE=strict gate "$R" "gh pr create --title t --body-file $B"; is "$RC" 0 "strict: PR open exits 0 with the waivers in force listed"
# the plugin changed nothing in the working tree and left no file in the repo (I3)
is "$(files)" "$F0" "no file was created in the working tree, and no plugin file is there"
is "$(git -C "$R" status --porcelain | wc -l | tr -d ' ')" 0 "nothing is modified or untracked"
is "$(ls "$R/.git/sddflow" | paste -sd, -)" "ledger.jsonl,work" "everything the plugin wrote is under the git directory's sddflow"
exit "$bad"
