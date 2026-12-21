#!/usr/bin/env bash
# payload-provenance gate (TAP). The gate reads only the command text and the payload's session_id; no curl runs
# and no file has to exist.
set -uo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
G=payload-provenance-gate.sh
SID=b7824804-dddb-43f1-ad69-3e089ff93e34
OTHER=0e6c1f22-9a44-4d1b-8f30-6b2d7c5e1a99
SLUG=-home-someone-development-projects-demo
MINE=/tmp/claude-1003/$SLUG/$SID/scratchpad
THEIRS=/tmp/claude-1003/$SLUG/$OTHER/scratchpad
POST="curl -sS -X POST http://example.test/api/merge -H 'Content-Type: application/json'"
e() { local want="$1" desc="$2" cmd="$3" sid="${4:-$SID}"; expect "$want" "$desc" $G "$cmd" "$sid"; }

# The incident: a request body read from a bare /tmp file that another session could have written.
e 2 "blocks a request posted from a bare /tmp payload" "$POST --data-binary @/tmp/merge.json"
[[ "$ERR" == *BLOCKED* ]] && ok "the block says BLOCKED" || nok "no BLOCKED"
{ [[ "$ERR" == *"$SID"* ]] && [[ "$ERR" == *scratchpad* ]]; } && ok "the block names the session id and the scratchpad remedy" || nok "remedy missing: ${ERR:0:200}"
e 0 "allows the same POST when the payload is in this session's own scratchpad" "$POST --data-binary @$MINE/merge.json"
e 2 "a peer's scratchpad path is unique and unguessable, and is still refused" "$POST --data-binary @$THEIRS/merge.json"
[[ "$ERR" == *"another session"* ]] && ok "diagnosed as another session's" || nok "not diagnosed as another session's"
e 2 "refuses a path that climbs out of the scratchpad with .." "$POST --data-binary @$MINE/../../$OTHER/scratchpad/merge.json"

# The curl surface that reads a body from a file.
for flag in -d --data --data-binary --data-ascii --json; do e 2 "covers $flag @file" "$POST $flag @/tmp/merge.json"; done
e 2 "covers the attached form -d@file" "$POST -d@/tmp/merge.json"
e 2 "covers --data=@file" "$POST --data=@/tmp/merge.json"
e 2 "covers --data-binary=@file" "$POST --data-binary=@/tmp/merge.json"
e 2 'sees through double quoting: "@/tmp/..."' "$POST --data-binary \"@/tmp/merge.json\""
e 2 "sees through single quoting: '@/tmp/...'" "$POST --data-binary '@/tmp/merge.json'"
e 0 "allows a quoted scratchpad path" "$POST --data-binary \"@$MINE/merge.json\""
e 0 "--data-raw does not read a file, so there is nothing to attribute" "$POST --data-raw @/tmp/merge.json"
e 2 "truncates the operand at a shell separator" "$POST --data-binary @/tmp/merge.json; echo done"
{ [[ "$ERR" == *"/tmp/merge.json"$'\n'* ]] && [[ "$ERR" != *"/tmp/merge.json;"* ]]; } && ok "the reported path stops before the separator" || nok "reported path wrong: ${ERR:0:200}"
e 2 "a separator cannot smuggle this session's id onto someone else's path" "$POST --data-binary @/tmp/merge.json&&x=/$SID/"
e 2 "blocks /var/tmp" "$POST -d @/var/tmp/merge.json"
e 2 "blocks /dev/shm" "$POST -d @/dev/shm/merge.json"
e 2 "blocks a shared temp path with an expansion it cannot resolve (\$USER)" "$POST --data-binary @/tmp/\$USER-merge.json"
e 2 "blocks a path under \$TMPDIR it cannot expand" "$POST --data-binary @\$TMPDIR/merge.json"

# What it must not block.
e 0 "an ordinary inline JSON body" "$POST -d '{\"lane\":\"adhoc-2\"}'"
e 0 "a payload that MENTIONS the forbidden command instead of running it" "curl -sS -X POST http://example.test/api/docs -H 'Content-Type: application/json' -d '{\"title\":\"t\",\"body\":\"The incident command was: curl --data-binary @/tmp/merge.json\"}'"
e 0 "control: a mention with no body flag in front of the @" "curl -X POST http://x/api/docs -d '{\"body\":\"the file was @/tmp/merge.json\"}'"
e 2 "control: a mention does not launder a REAL @/tmp read in the same command" "curl -X POST http://x/api/docs -d '{\"body\":\"we ran --json @/tmp/old.json\"}' --data-binary @/tmp/merge.json"
e 0 "a body file outside any shared temp directory (relative)" "$POST --data-binary @payload.json"
e 0 "a body file outside any shared temp directory (./)" "$POST --data-binary @./payload.json"
e 0 "a body file under the home directory" "$POST --data-binary @/home/someone/notes/payload.json"
e 0 "a body flag next to a command substitution, with no file read" "curl -sS -X PATCH \"\$url\" -d \"\$(jq -n --arg x y '{x:\$x}')\""
e 0 "ls -ld \"\$(pwd)\"" "ls -ld \"\$(pwd)\""
e 0 "a command with no request body" "curl -sS http://example.test/api/health"
e 0 "git status" "git status"
e 0 "stdin-fed bodies (@-)" "$POST -d @-"

# Refusing rather than guessing.
e 2 "blocks an in-scope path when the payload carries no session_id" "$POST --data-binary @/tmp/merge.json" -
[[ "$ERR" == *session_id* ]] && ok "the refusal names session_id" || nok "refusal does not name session_id"
e 0 "does not block an out-of-scope path just because session_id is missing" "$POST --data-binary @payload.json" -
e 2 "blocks a command whose quoting cannot be resolved" "$POST -d '@/tmp/merge.json"
run_raw $G 'not json at all'
{ [ "$RC" -eq 3 ] && [[ "$ERR" != BLOCKED* ]]; } && ok "unparseable hook JSON: the gate says it cannot decide (exit 3, no refusal word); the launcher decides" || nok "unparseable hook JSON: exit $RC"

# gates.json: absent file means on; a file turning the gate off means exit 0 and no output.
rm -rf "${XDG_CONFIG_HOME:?}/agent-tools"
e 2 "gates.json absent: the gate is on" "$POST --data-binary @/tmp/merge.json"
mkdir -p "$XDG_CONFIG_HOME/agent-tools"
echo '{"gates":{"payload-provenance":{"enabled":false}}}' > "$XDG_CONFIG_HOME/agent-tools/gates.json"
run $G "$POST --data-binary @/tmp/merge.json" "$SID"
{ [ "$RC" -eq 0 ] && [ -z "$OUT" ] && [ -z "$ERR" ]; } && ok "gates.json turning the gate off: exit 0, no output" || nok "off switch: exit $RC out=[$OUT] err=[$ERR]"
echo '{"gates":{"tmux-destructive":{"enabled":false}}}' > "$XDG_CONFIG_HOME/agent-tools/gates.json"
e 2 "gates.json turning a DIFFERENT gate off leaves this one on" "$POST --data-binary @/tmp/merge.json"
exit "$bad"
