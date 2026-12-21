#!/usr/bin/env bash
# SessionStart (spec 3.1, 3.1.1, 3.3, 3.4): the mode and its source, each fact F1 to F8 with its state, waivers in force, the bundled documents' path, and per mode what is said; autonomous is one line, off is silent; nothing is written outside the ledger directory; the exit is always 0.
# UNDER_TEST=<script> runs another implementation against the same cases (the must-fail stubs). TAP output.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GATE="${UNDER_TEST:-$HERE/../hooks/session-start.sh}"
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
# ss <dir>: the hook as Claude Code starts it; sets RC, OUT, ERR
ss() { jq -nc --arg d "$1" '{hook_event_name:"SessionStart",source:"startup",cwd:$d}' | (cd "$1" && bash "$GATE") >"$T/out" 2>"$T/err"; RC=$?; OUT="$(cat "$T/out")"; ERR="$(cat "$T/err")"; }
R="$(mkrepo s1)"; branch "$R"; put "$R" src/a.js 3; commit "$R" work
# learn, the default: mode and source, every fact with its state, the documents, how to go strict, the skills by moment
ss "$R"
is "$RC$ERR" 0 "learn: exit 0, nothing on stderr"
has "$OUT" "mode learn (default)" "learn: the mode and where it came from"
for f in F1 F2 F3 F4 F5 F6 F7 F8; do has "$OUT" "sddflow $f " "learn: fact $f is printed"; done
has "$OUT" "F1 repo: inferred(hook cwd) <project>" "F1 with its state"
has "$OUT" "F2 base: fallback(main)" "F2 with its state"
has "$OUT" "F4 ticket key: inferred(issue-<n> in the branch name) issue-7" "F4 with its state and value"
has "$OUT" "F5 evidence dir: inferred(git directory) <evidence>/feat-issue-7-x" "F5 with its state"
has "$OUT" "F6 spec: failed(" "a failed fact is printed as failed, with why"
has "$OUT" "F7 gate commands: failed(" "F7 failed: no run recognised and none declared"
has "$OUT" "<package>/methodologies" "bundled documents use package label"
has "$OUT" "SDDFLOW_MODE=strict" "learn: says how to turn strict on"
for s in spec checklist tasks red review audit e2e constraints docs wellness; do has "$OUT" "sddflow:$s" "learn: lists the skill $s"; done
is "$(grep -c 'advise only' <<<"$OUT")" 1 "learn: marks the three advise-only skills in one place"
has "$OUT" "Keep compatible project rules" "compatible rules stay"
has "$OUT" "F8 project rules: fallback(none)" "F8 with no rule file: fallback(none)"
has "$OUT" "Stop on conflicts" "conflicts stop work"
put "$R" docs/PROJECT-RULES.md "" "# Project Rules"; commit "$R" rules; ss "$R"
has "$OUT" "F8 project rules: inferred(tracked) docs/PROJECT-RULES.md" "F8 with a tracked rule file: inferred, and the path"
has "$OUT" "Stop on conflicts" "same rule with project rule file"
# facts reflect state: a declared gate command, a spec, a run
ledger_declare_gate "$R" feat/issue-7-x "./deploy.sh --check"; mkdir -p "$R/docs/specs"; printf '# S\n**Status:** Review\n' > "$R/docs/specs/issue-7-x.md"
ss "$R"; has "$OUT" "F6 spec: inferred(ticket key issue-7 in a spec file name)" "F6 found by the ticket key"; has "$OUT" "F7 gate commands: fallback(declared) ./deploy.sh --check" "F7 lists a declared command"
# a failed fact from the environment
SDDFLOW_EVIDENCE_DIR="$T/nowhere" ss "$R"; has "$OUT" "F5 evidence dir: failed(SDDFLOW_EVIDENCE_DIR=<evidence> is not a writable directory)" "F5 failed: the unwritable directory is named"
# waivers in force, from both places
mkdir -p "$EV"; printf 'R3: no gate in this repo\n' > "$EV/WAIVERS.md"; ledger_declare_waiver "$R" feat/issue-7-x R6 "no running service"
ss "$R"; has "$OUT" "waiver R3: no gate in this repo" "a WAIVERS.md waiver is listed"; has "$OUT" "waiver R6: no running service" "a declared waiver is listed"
printf 'R10: no checklist yet\n' >> "$EV/WAIVERS.md"; ledger_declare_waiver "$R" feat/issue-7-x R10 "declared too"
ss "$R"; has "$OUT" "waiver R10: no checklist yet" "an R10 waiver in WAIVERS.md is listed: a two-digit rule id is read"
# source: env, then the user file
SDDFLOW_MODE=strict ss "$R"; has "$OUT" "mode strict (SDDFLOW_MODE)" "strict from the environment"; lacks "$OUT" "To turn strict on" "strict: no how-to-turn-strict-on text"; lacks "$OUT" "sddflow:wellness" "strict: no skill list"
mkdir -p "$XDG_CONFIG_HOME/agent-tools"; echo '{"sddflow":{"mode":"strict"}}' > "$XDG_CONFIG_HOME/agent-tools/gates.json"; ss "$R"; has "$OUT" "mode strict (gates.json)" "the user file is a source"; rm "$XDG_CONFIG_HOME/agent-tools/gates.json"
SDDFLOW_MODE=strikt ss "$R"; has "$OUT" "mode strict" "an unknown value is strict"; has "$OUT" "strikt" "and the value is named"
# the clarify sentence: in learn, strict and autonomous; off is silent (checked below)
CL='Before writing a spec, `sddflow:spec` asks what the request leaves open.'
for m in learn strict autonomous; do SDDFLOW_MODE=$m ss "$R"; has "$OUT" "$CL" "$m: says that sddflow:spec asks what the request leaves open"; done
SDDFLOW_MODE=off ss "$R"; lacks "$OUT" "asks what the request leaves open" "off: no clarify sentence"
# autonomous: exactly one line
SDDFLOW_MODE=autonomous ss "$R"; is "$(wc -l <<<"$OUT" | tr -d ' ')" 1 "autonomous: one line"
has "$OUT" "Autonomous mode checks S1 evidence at production commits. Other blocking checks remain due at handoff." "autonomous timing"
# off: no output (3.1: every hook exits 0 with no output)
SDDFLOW_MODE=off ss "$R"; is "$RC$OUT$ERR" 0 "off: exit 0, no output"
# not a git repository
mkdir -p "$T/plain"; ss "$T/plain"; is "$RC" 0 "outside a git repo: exit 0"; has "$OUT" "not a git repository" "and says nothing is enforced here"
# nothing is written outside the ledger directory
snap() { (cd "$R" && git status --porcelain; find . -path ./.git -prune -o -print | sort; find "$HOME" "$XDG_CONFIG_HOME" | sort; find "$R/.git" -path "$R/.git/sddflow" -prune -o -type f -newer "$T/mark" -print) | sha256sum; }
L0="$(wc -l < "$R/.git/sddflow/ledger.jsonl" | tr -d ' ')"; touch "$T/mark"; sleep 1; a="$(snap)"; for m in learn strict autonomous off; do SDDFLOW_MODE=$m ss "$R"; done; ss "$T/plain"; b="$(snap)"
is "$a" "$b" "nothing is written to the working tree, HOME, the config dir or the git directory (outside sddflow)"
is "$(wc -l < "$R/.git/sddflow/ledger.jsonl" | tr -d ' ')" "$L0" "and the ledger has no new line"
# jq missing: the payload's directory cannot be read, so no fact is printed for a repo nobody asked about
NOJQ="$T/nojq"; mkdir -p "$NOJQ"; for d in /usr/bin /bin; do for f in "$d"/*; do b="${f##*/}"; [ "$b" = jq ] || [ -e "$NOJQ/$b" ] || ln -s "$f" "$NOJQ/$b" 2>/dev/null; done; done
PAY="$(jq -nc --arg d "$R" '{hook_event_name:"SessionStart",source:"startup",cwd:$d}')"
OTHER="$(mkrepo other)"; nojq() { (cd "$OTHER" && printf '%s' "$PAY" | PATH="$NOJQ" "${@:-bash}" "$GATE") >"$T/out" 2>"$T/err"; RC=$?; OUT="$(cat "$T/out")"; ERR="$(cat "$T/err")"; }
PATH="$NOJQ" command -v jq >/dev/null && nok "the jq-less PATH still finds jq" || ok "the jq-less PATH has no jq"
nojq; is "$RC" 0 "no jq: exit 0"
has "$OUT" "jq is not installed" "no jq: a stdout line names jq as missing"; has "$OUT" "could not be read" "and says the facts could not be read"
lacks "$OUT" "sddflow F1 " "no jq: no F1 line (the hook's own directory is not the session's repo)"; lacks "$OUT" "sddflow F7 " "no jq: no F7 line either"
has "$OUT" "mode learn" "no jq: the mode line is still printed"; has "$OUT" "sddflow documents: " "no jq: and the documents path"
has "$ERR" "jq" "no jq: a stderr line says so too (spec 5)"
SDDFLOW_MODE=off nojq; is "$RC$OUT" 0 "no jq, off: still silent"
# an error is not swallowed: a stderr line, and still exit 0
mkdir -p "$T/gone"; (cd "$T/gone" && rm -rf "${T:?}/gone" && printf '%s' "$PAY" | bash "$GATE" >/dev/null 2>"$T/err"); is "$?" 0 "a vanished working directory: exit 0"
# no decision: garbage on stdin still exits 0
(cd "$R" && printf 'not json' | bash "$GATE" >/dev/null 2>&1); is "$?" 0 "a payload that is not JSON still exits 0"
exit "$bad"
