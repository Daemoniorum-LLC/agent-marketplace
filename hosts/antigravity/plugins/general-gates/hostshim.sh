#!/bin/sh
# hostshim.sh <event> <command...>: spec 34 §2 payload shim, generated into each host plugin that has hooks.
# HOST below is the only line hostbuild.py changes. Do not edit generated copies; edit
# marketplace/adapters/hostshim.sh and regenerate.
#
# The plugin's hook scripts are the Claude Code ones, unchanged. They read a Claude-shaped payload on stdin and
# refuse with exit 2 and a message on stderr. This shim translates in both directions:
#   1. Read the host payload (at most 65536 bytes) and rewrite it into the Claude shape.
#   2. Run the original command with that payload and CLAUDE_PLUGIN_ROOT set to the plugin folder.
#   3. On PreToolUse, turn a refusal (exit 2, or a Claude "permissionDecision": "deny") into the host's deny.
#
# Failure follows spec 14 (narrow fail-closed), as amended by spec 34 §3.3:
#   - A PreToolUse payload is read only when it is one JSON object whose toolCall.name is run_command and whose
#     toolCall.args.CommandLine is a string. Anything else (another shape, several documents, not JSON, empty, or
#     no jq to read it with) is handed to the hook as text it cannot parse: the raw input behind a line that is
#     not JSON. Every agy PreToolUse hook is guard-run.sh (the generator refuses any other), so the guard cannot
#     decide and the launcher applies the narrow rule to the raw text: refuse if it holds the guard's trigger
#     words, let it go ahead otherwise. A missing jq therefore never refuses the command that installs it.
#   - Only three cases deny whatever the command is: input over 65536 bytes, no hook command, and a launcher that
#     itself exits other than 0 or 2. Antigravity fails open on hook errors, so these cannot be left to it.
#   - Other events never deny; their output passes through.
# Needs sh, head, wc, sed, tr; jq to read a payload. No temporary files.
HOST=antigravity
event="${1:-}"
[ $# -gt 0 ] && shift
LIMIT=65536

# json_string <text>: <text> as a JSON string literal, without jq. Control characters other than newline are
# dropped, tab becomes a space.
json_string() {
    s=$(printf '%s' "$1" | tr '\t' ' ' | tr -d '\000-\010\013-\037' | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' \
        -e '$!s/$/\\n/' | tr -d '\n')
    printf '"%s"' "$s"
}
# deny <reason>: the host's refusal on stdout, exit 0 (Antigravity ignores exit 2).
deny() {
    printf '{"decision": "deny", "reason": %s}\n' "$(json_string "$1")"
    exit 0
}
# fail <reason>: one of the three blanket cases on PreToolUse; other events report on stderr and carry on.
fail() {
    [ "$event" = PreToolUse ] && deny "hostshim ($HOST): $1. The command was refused because the guard could not run."
    printf 'hostshim (%s): %s\n' "$HOST" "$1" >&2
    exit 0
}

[ $# -gt 0 ] || fail "no hook command given"
input=$(head -c $((LIMIT + 1)); printf x)
input=${input%x}
[ "$(printf '%s' "$input" | wc -c)" -le "$LIMIT" ] || fail "hook input is larger than $LIMIT bytes"

# unreadable <why>: the raw input behind a line that is not JSON, so the guard cannot parse it (see above).
# The narrow rule searches text, and JSON escapes can hide a trigger word from it (Go's encoding/json, which agy
# uses, writes & < > as backslash-u escapes). So the text also carries the input with those escapes and \/ undone
# (sed, no jq needed) and, when jq is there and the input parses, every decoded string and object key.
unreadable() {
    plain=$(printf '%s' "$input" | sed -e 's/\\u0026/\&/g' -e 's/\\u003[cC]/</g' -e 's/\\u003[eE]/>/g' \
        -e 's#\\/#/#g')
    decoded=
    command -v jq >/dev/null 2>&1 &&
        decoded=$(printf '%s' "$input" | jq -r '.. | (strings, (objects | keys[]))' 2>/dev/null)
    claude=$(printf 'hostshim (%s): the payload could not be read, %s. Raw input, then the same with escapes undone, then its decoded strings.\n%s\n%s\n%s' \
        "$HOST" "$1" "$input" "$plain" "$decoded")
}

case "$HOST" in
    antigravity)
        if ! command -v jq >/dev/null 2>&1; then
            [ "$event" = PreToolUse ] || fail "jq is not installed"
            unreadable "jq is not installed"
        else
            shape='true'
            [ "$event" = PreToolUse ] && shape='type == "object" and (.toolCall | type) == "object"
                and .toolCall.name == "run_command" and (.toolCall.args | type) == "object"
                and (.toolCall.args.CommandLine | type) == "string"'
            claude=$(printf '%s' "$input" | jq -cs --arg ev "$event" "
                if length == 1 and (.[0] | $shape) then .[0] | {
                    session_id: (.conversationId // \"\"),
                    transcript_path: (.transcriptPath // \"\"),
                    cwd: (.cwd // \"\"),
                    hook_event_name: (.hookEventName // \$ev),
                    tool_name: ((.toolCall.name // \"\") | if . == \"run_command\" then \"Bash\" else . end),
                    tool_input: {command: (.toolCall.args.CommandLine // \"\")},
                    tool_use_id: (.toolCall.id // \"\")
                } + (if .source then {source: .source} else {} end)
                else error(\"shape\") end" 2>/dev/null) && [ -n "$claude" ] || {
                [ "$event" = PreToolUse ] || fail "the hook input is not the JSON this shim expects"
                unreadable "it is not one run_command call with a string CommandLine"
            }
        fi ;;
    *)
        claude=$input ;;
esac

CLAUDE_PLUGIN_ROOT="${PLUGIN_ROOT:-$(pwd)}"
export CLAUDE_PLUGIN_ROOT
# The hook's standard error goes to the outer capture, its standard output and exit code to the inner one.
all=$({
    o=$(printf '%s' "$claude" | "$@" 2>&3 3>&-; printf '@@hostshim-rc@@%s' "$?")
    printf '@@hostshim-out@@%s' "$o"
} 3>&1)
err=${all%%@@hostshim-out@@*}
rest=${all#*@@hostshim-out@@}
rc=${rest##*@@hostshim-rc@@}
out=${rest%@@hostshim-rc@@*}

if [ "$event" = PreToolUse ]; then
    case $rc in
        0)
            if command -v jq >/dev/null 2>&1 &&
                printf '%s' "$out" | jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null 2>&1; then
                deny "$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecisionReason // "refused"')"
            fi
            [ -z "$err" ] || printf '%s\n' "$err" >&2
            exit 0 ;;
        2) deny "${err:-refused}" ;;
        *) fail "the hook launcher exited $rc: $(printf '%s' "$err" | head -c 2000)" ;;
    esac
fi
[ -z "$out" ] || printf '%s\n' "$out"
[ -z "$err" ] || printf '%s\n' "$err" >&2
exit 0
