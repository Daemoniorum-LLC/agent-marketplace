#!/usr/bin/env bash
# status.sh (spec 3.5.1, 3.6): prints per moment what the gate would say now, without recording or refusing; the ledger is byte-identical before and after and the exit is 0; counts per rule and outcome equal the ledger lines; with a rule it prints that rule's document section.
# UNDER_TEST=<script> runs another implementation against the same cases. TAP output.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATUS="${UNDER_TEST:-$HERE/../hooks/status.sh}"; GATE="$HERE/../hooks/gate.sh"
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
st() { (cd "$1" && shift && bash "$STATUS" "$@") >"$T/out" 2>"$T/err"; RC=$?; OUT="$(cat "$T/out")"; ERR="$(cat "$T/err")"; }
gate() { jq -nc --arg c "$2" --arg d "$1" '{hook_event_name:"PreToolUse",tool_name:"Bash",cwd:$d,tool_input:{command:$c}}' | bash "$GATE" >/dev/null 2>&1; }
R="$(mkrepo st)"; branch "$R"; put "$R" src/a.js 3
LEDGER="$R/.git/sddflow/ledger.jsonl"; h() { [ -f "$LEDGER" ] && sha256sum "$LEDGER" | cut -d' ' -f1 || echo none; }
# a known refuse case is named, and nothing is recorded or refused
H0="$(h)"; SDDFLOW_MODE=strict st "$R"
is "$RC$ERR" 0 "status: exit 0, nothing on stderr"
has "$OUT" "R1" "status names R1"; has "$OUT" "would refuse" "in strict, a missing spec is named as one that would refuse"; has "$OUT" "no spec found" "and says what is missing"
has "$OUT" "commit" "status prints the commit moment"; has "$OUT" "push" "and the push moment"; has "$OUT" "pr-open" "and the PR/MR moment"
is "$(h)" "$H0" "the ledger is byte-identical before and after (absent stays absent)"
SDDFLOW_MODE=learn st "$R"; has "$OUT" "R1" "learn: R1 named"; has "$OUT" "would advise" "learn: advise, not blocked"
SDDFLOW_MODE=autonomous st "$R"; has "$OUT" "deferred" "autonomous: a miss while working is deferred"
# a satisfied rule is a pass; a waiver is waived
printf '# S\n\n**Status:** Review\n' > "$EV/SPEC.md"; SDDFLOW_MODE=strict st "$R"; has "$OUT" "R1 would refuse" "unselected Review: R1 would refuse"
rm "$EV/SPEC.md"; printf 'R1: no spec for a prototype\n' > "$EV/WAIVERS.md"; st "$R"; has "$OUT" "R1 would advise" "R1 cannot be waived"; rm "$EV/WAIVERS.md"
st "$R"; has "$OUT" "R9" "R9 is listed"; has "$OUT" "body" "and says it is read from the body given on the command"
# the counts equal the ledger lines, per rule and outcome
SDDFLOW_MODE=learn gate "$R" "git commit -m x"; SDDFLOW_MODE=strict gate "$R" "git commit -m x"; SDDFLOW_MODE=strict gate "$R" "git push origin feat/issue-7-x"
H1="$(h)"; st "$R"
is "$(h)" "$H1" "status leaves a ledger with lines unchanged"
N="$(jq -r 'select(.kind == null) | .rule' "$LEDGER" | wc -l | tr -d ' ')"
is "$(sed -n 's/^ledger: \([0-9]*\) check lines.*/\1/p' <<<"$OUT")" "$N" "the printed number of check lines equals the ledger's (asserting the number read)"
SUM="$(sed -n 's/^count R[0-9]* \(.*\)$/\1/p' <<<"$OUT" | tr ' ' '\n' | sed -n 's/^[a-z-]*=\([0-9]*\)$/\1/p' | awk '{s+=$1} END{print s+0}')"
is "$SUM" "$N" "and the per-rule, per-outcome counts add up to it"
has "$OUT" "count R1 " "counts are per rule"; has "$OUT" "refuse=" "with each outcome on its own"; lacks "$OUT" "rate" "no rate"; lacks "$OUT" "score" "and no score"
# one rule: its document section
st "$R" R1; has "$OUT" "The Sign-offs" "status R1 prints the rule's section"; has "$OUT" "SPEC" "from the bundled document"; has "$OUT" "sddflow:spec" "and names its skill"
st "$R" R2; has "$OUT" "Test Nobody Has Seen Fail" "status R2 prints its section"
st "$R" R7; has "$OUT" "4.1" "status R7 prints its section"
st "$R" R99; is "$RC" 0 "an unknown rule: exit 0"; has "$OUT" "no rule" "and says so"; has "$OUT" "R1 R2 R3 R4 R5 R6 R7 R8 R9" "and lists the rules from the table"
is "$(h)" "$H1" "still no ledger line written"
mkdir -p "$T/plain"; st "$T/plain"; is "$RC" 0 "outside a git repo: exit 0"; has "$OUT" "not a git repository" "and says so"
# the record skill's own one-liners write the lines the rules read
REC="$HERE/../skills/record/SKILL.md"; export CLAUDE_PLUGIN_ROOT="$HERE/.."
rec() { local c; c="$(grep -F "$1" "$REC" | head -1 | sed -E 's/^- [^:]*: `//; s/`$//')"; c="${c//<command>/npm test}"; c="${c//<failure line>/1 failing}"; c="${c//R<n>/R1}"; c="${c//<reason>/trivial change}"; (cd "$R" && eval "$c"); }
rec ledger_declare_gate; rec ledger_declare_red; rec ledger_declare_waiver
is "$(jq -r 'select(.kind != null) | .kind' "$LEDGER" | paste -sd, -)" "gate,red,waive" "the record skill's three one-liners each write their line"
SDDFLOW_MODE=strict st "$R"; has "$OUT" "R1 would refuse" "declared R1 waiver is ineffective"
# autonomous: status shows what the gate does, including the whole set at a PR/MR open and R5 deferred at a push
SDDFLOW_MODE=autonomous st "$R"; has "$OUT" "a final moment in autonomous mode" "status marks the PR/MR open as a final moment"
is "$(sed -n '/^-- pr-open/,$p' <<<"$OUT" | grep -cE '^R([1-8]|10) ')" 9 "and lists R1 to R8 and R10 there, as the gate evaluates them (R9 is read from the body)"
is "$(sed -n '/^-- push/,/^-- pr-open/p' <<<"$OUT" | grep '^R5 ' | cut -c1-12)" "R5 deferred " "R5 is deferred at a push while working"
exit "$bad"
