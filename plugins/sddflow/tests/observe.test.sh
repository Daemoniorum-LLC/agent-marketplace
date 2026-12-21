#!/usr/bin/env bash
# observe.sh (spec 3.4 PostToolUse and PostToolUseFailure, 3.3 F7, 3.6, P1, P6): the event is the status, the tree is
# the working tree's tree hash computed through a temporary index, the repo's index is never touched, an unrecognised
# command leaves no Run, a declared gate command is recognised, a payload that is not JSON is never a pass.
# UNDER_TEST=<script> runs another implementation against the same cases (the must-fail stubs). TAP output.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OBS="${UNDER_TEST:-$HERE/../hooks/observe.sh}"
command -v jq >/dev/null 2>&1 && command -v git >/dev/null 2>&1 || { echo "ok 1 - jq or git missing # SKIP COULD-NOT-LOOK"; exit 0; }
T="$(mktemp -d)" && [ -d "$T" ] && T="$(cd "$T" && pwd -P)" && [ -n "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@e.test GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@e.test
mkdir -p "$HOME" "$XDG_CONFIG_HOME"
for v in $(compgen -e | grep '^SDDFLOW_'); do unset "$v"; done
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
is()  { [ "$1" = "$2" ] && ok "$3" || nok "$3: want '$2', got '$1'"; }

R="$T/r"; git init -q -b feat/issue-7-x "$R"; cd "$R" || exit 1
printf '{"name":"x"}\n' > package.json; echo a > a.txt; git add -A; git commit -qm init
LED="$R/.git/sddflow/ledger.jsonl"
runs() { [ -f "$LED" ] && jq -c 'select(.kind == "run")' "$LED" || true; }
nruns() { runs | grep -c . || true; }
# payloads as the probe saw them (spec 8 P1): a failure has "error" and no "tool_response"; a success has "tool_response"
fail_payload() { jq -nc --arg c "$1" --arg d "${2:-$R}" '{hook_event_name:"PostToolUseFailure",tool_name:"Bash",cwd:$d,tool_input:{command:$c},error:"Exit code 1"}'; }
pass_payload() { jq -nc --arg c "$1" --arg d "${2:-$R}" '{hook_event_name:"PostToolUse",tool_name:"Bash",cwd:$d,tool_input:{command:$c},tool_response:{stdout:"ok",stderr:"",interrupted:false}}'; }
obs() { bash "$OBS" 2>"$T/err"; }

# The event is the status
echo b > b.txt                                  # an untracked file: the tree must not include it
want_tree="$(GIT_INDEX_FILE="$T/ref-index" bash -c 'cp "$(git rev-parse --git-dir)/index" "$GIT_INDEX_FILE"; git add -u; git write-tree')"
before="$(sha256sum .git/index | cut -d' ' -f1)"
fail_payload "npm test" | obs; rc1=$?
pass_payload "npm test" | obs; rc2=$?
is "$rc1$rc2" 00 "observe exits 0 on both events"
is "$(nruns)" 2 "a PostToolUseFailure then a PostToolUse for a recognised command give two Runs"
is "$(runs | jq -r .status | paste -sd, -)" "failed,passed" "the failure event is failed, the success event is passed"
is "$(runs | jq -r .tree | sort -u)" "$want_tree" "each Run's tree is git write-tree of a copied index updated with git add -u"
is "$(runs | jq -r .tree | sort -u)" "$(git rev-parse 'HEAD^{tree}')" "an untracked file is not in it: with no tracked edit the tree is the tree of HEAD"
is "$(runs | jq -r '[.command,.source,.branch]|join("|")' | sort -u)" "npm test|observed|feat/issue-7-x" "a Run names the command, source observed and the branch"
is "$(sha256sum .git/index | cut -d' ' -f1)" "$before" "the repo's index is byte-identical before and after (P6)"
is "$(git status --porcelain | sort | paste -sd, -)" "?? b.txt" "nothing staged, nothing written to the working tree (I3)"
is "$(ls -A "$R/.git/sddflow")" "ledger.jsonl" "the ledger is the only thing written under the sddflow directory"
is "$(ls "$R/.git" | grep -c '^index\.')" 0 "no temporary index is left in the git directory"

# A tracked edit or a staged new file changes the tree; an untracked file does not
rm -f "$LED"; echo more >> a.txt
pass_payload "npm test" | obs
t2="$(runs | jq -r .tree)"
is "$([ -n "$t2" ] && [ "$t2" != "$want_tree" ] && echo differs)" differs "a tracked edit gives a different tree hash"
rm -f "$LED"; git checkout -q a.txt; git add b.txt
pass_payload "npm test" | obs
is "$(runs | jq -r .tree)" "$(git write-tree)" "a staged new file is in the tree: it equals the tree of the index"
git reset -q b.txt

# Recognition
rm -f "$LED"
pass_payload "echo hello" | obs
fail_payload "ls -la" | obs
is "$(nruns)" 0 "an unrecognised command, passed or failed, gives no Run"
pass_payload "cargo test" | obs                  # no Cargo.toml in this repo
is "$(nruns)" 0 "a runner whose manifest the repo lacks gives no Run"
. "$HERE/../hooks/lib/ledger.sh"
pass_payload "./deploy.sh --check" | obs; is "$(nruns)" 0 "a script that is not a known runner and not declared gives no Run"
ledger_declare_gate "$R" feat/issue-7-x "./deploy.sh --check"
fail_payload "./deploy.sh --check" | obs
is "$(runs | jq -r '[.command,.status]|join("|")')" "./deploy.sh --check|failed" "a declared gate command is then recognised"
ledger_declare_gate "$R" other-branch "./other.sh"
pass_payload "./other.sh" | obs; is "$(nruns)" 1 "a command declared for another branch is not recognised here"

# Where it runs
mkdir -p "$T/plain"; pass_payload "npm test" "$T/plain" | obs; rc=$?
is "$rc" 0 "outside a git repository observe still exits 0"
is "$(ls -A "$T/plain")" "" "outside a git repository nothing is written"

# Not JSON is not a pass (3.6)
rm -f "$LED"
printf 'this is not json' | obs; rc=$?
is "$rc$(nruns)" "00" "a payload that is not JSON gives no Run and does not fail the tool call"
[ -s "$T/err" ] && ok "a payload that is not JSON is said on stderr" || nok "a payload that is not JSON was silent"
printf '{"hook_event_name":"PostToolUse","tool_name":"Bash"}' | obs
is "$(nruns)" 0 "a payload with no command gives no Run"
jq -nc --arg d "$R" '{hook_event_name:"SessionStart",tool_name:"Bash",cwd:$d,tool_input:{command:"npm test"}}' | obs
is "$(nruns)" 0 "an event that is neither PostToolUse nor PostToolUseFailure gives no Run"
jq -nc --arg d "$R" '{hook_event_name:"PostToolUse",tool_name:"Read",cwd:$d,tool_input:{command:"npm test"}}' | obs
is "$(nruns)" 0 "a tool other than Bash gives no Run"

# The event decides, not the body
rm -f "$LED"
jq -nc --arg d "$R" '{hook_event_name:"PostToolUseFailure",tool_name:"Bash",cwd:$d,tool_input:{command:"npm test"},tool_response:{stdout:"all tests passed",exit_code:0}}' | obs
is "$(runs | jq -r .status)" failed "the status is the event, whatever the body says"

# off writes nothing; an unwritable ledger is said on stderr
rm -f "$LED"; pass_payload "npm test" | SDDFLOW_MODE=off obs
is "$(nruns)" 0 "mode off records no Run"
rm -rf "${R:?}/.git/sddflow"; : > "$R/.git/sddflow"
pass_payload "npm test" | obs; rc=$?
is "$rc" 0 "an unwritable ledger does not fail the tool call"
grep -q 'cannot write the ledger' "$T/err" && ok "an unwritable ledger is said on stderr" || nok "an unwritable ledger was silent"
# the command is read as it is: real newlines survive, and a missing cwd falls back to the hook's directory
rm -rf "${R:?}/.git/sddflow"; jq -nc '{hook_event_name:"PostToolUse",tool_name:"Bash",tool_input:{command:"cd . && npm test"},tool_response:{}}' | (cd "$R" && bash "$OBS" 2>/dev/null)
is "$(nruns)" 1 "a payload with no cwd is observed in the hook's own directory"
# a Run is recorded only for a command in which the gate decides the outcome
rm -rf "${R:?}/.git/sddflow"
for c in 'true || npm test' 'npm test; true' 'echo x | npm test' 'npm test --help' 'npm test -- --listTests' "$(printf 'echo a\nnpm test')"; do pass_payload "$c" | obs; done
is "$(nruns)" 0 "a gate that can have been skipped, masked or not run leaves no Run"
pass_payload 'cd . && npm test' | obs; fail_payload 'npm test && echo done' | obs; is "$(nruns)" 2 "an && chain still counts"
# a background job is not a gate run, and a gate behind && may never have run when the command failed
mkdir -p "$R/tests"; printf '#!/bin/sh\ntrue\n' > "$R/tests/run.sh"; rm -rf "${R:?}/.git/sddflow"
pass_payload 'bash tests/run.sh &' | obs; fail_payload 'bash tests/run.sh &' | obs
is "$(nruns)" 0 "a backgrounded gate run records nothing on either event"
fail_payload 'false && bash tests/run.sh' | obs
is "$(nruns)" 0 "a failure with && before the gate records no Run: the gate may never have run"
pass_payload 'bash tests/run.sh 2>&1' | obs; pass_payload 'bash tests/run.sh >/dev/null 2>&1' | obs
is "$(nruns)" 2 "a redirect such as 2>&1 is not a background job"
rm -rf "${R:?}/.git/sddflow"; pass_payload 'cd . && bash tests/run.sh' | obs
is "$(runs | jq -r .status)" passed "a pass with && before the gate records a passed Run"
# nothing reaches the repo's object store, and a secret in a leading assignment is not kept
rm -rf "${R:?}/.git/sddflow"; printf 'untracked content\n' > "$R/u.dat"; o0="$(find "$R/.git/objects" -type f | wc -l)"
pass_payload 'API_TOKEN=hunter2 npm test' | obs
is "$(find "$R/.git/objects" -type f | wc -l)" "$o0" "no object is written to the repo for untracked files"
is "$(runs | jq -r .command)" "npm test" "a leading NAME=value is not recorded"
lacks_secret="$(grep -c hunter2 "$LED")"; is "$lacks_secret" 0 "and the ledger does not contain it"
exit "$bad"
