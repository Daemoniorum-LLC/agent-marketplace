#!/bin/sh
# guard-run.sh <guard-file>: starts one guard hook and decides what a failure of that guard means.
# hooks.json names this launcher, with the guard's file name (relative to this directory) as the argument.
# Written for plain sh; it uses only cat, grep, printf and, when present, timeout.
#
# The rule: a guard that cannot do its job refuses a command that could be the kind it guards, judged by a plain
# text search of the raw input for the guard's trigger words, and lets every other command go ahead. A broken guard
# therefore refuses more than a healthy one, never less, and never refuses the command that would repair it.
#
# 1. The input is read once and kept.
# 2. The guard runs with that input, under `timeout 10` when that program exists.
# 3. Exit 0: the guard's standard output and standard error pass on unchanged.
# 4. Exit 2 is a refusal ONLY when the first line the guard wrote on standard error begins with the guard's refusal
#    word. Bash also exits 2 on a parse error, python exits 2 on a file it cannot open: neither starts with the word.
#    A refusal passes on unchanged.
# 5. Anything else (another exit code, a signal, a time-out, a missing interpreter or file, an exit 2 without the
#    word, an exit 3 which is how a guard says it cannot decide) is a failure: the narrow rule applies.
#
# This file is the same in every plugin that has a guard; tests/lib-sync.test.sh keeps the copies identical.
# Environment: SDDFLOW_MODE=learn or off lets the evidence gate's failure go ahead with a note (the mode itself may
# be what could not be read).

guard="${1:-}"
[ $# -gt 0 ] && shift

# Per guard: refusal word, interpreter, what to look for, how to repair or switch off.
interp=bash
case "${guard##*/}" in
    tmux-destructive-gate.sh)
        word='BLOCKED'; what='the tmux guard'
        kind='tmux kill'
        fix='Install what the guard needs (bash, awk, jq) or repair the file named above, or switch this guard off by setting {"gates":{"tmux-destructive":{"enabled":false}}} in ~/.config/agent-tools/gates.json, or in the file AGENT_TOOLS_GATES_CONFIG names (a file edit, not a command this guard refuses).' ;;
    payload-provenance-gate.sh)
        word='BLOCKED'; what='the payload-provenance guard'
        kind='curl with an @'
        fix='Install what the guard needs (bash, awk, jq) or repair the file named above, or switch this guard off by setting {"gates":{"payload-provenance":{"enabled":false}}} in ~/.config/agent-tools/gates.json, or in the file AGENT_TOOLS_GATES_CONFIG names (a file edit, not a command this guard refuses).' ;;
    kill-guard.py)
        interp=python3
        word='seat-safety:'; what='the kill guard'
        kind='kill, pkill or killall'
        fix='Install python3 or repair the file named above, or disable the seat-safety plugin. Commands that do not mention kill, pkill or killall are not affected.' ;;
    gate.sh)
        word='sddflow'; what='the sddflow evidence gate'
        kind='a git commit or push, or a PR/MR create'
        fix='Install what the gate needs (bash, awk, jq, git) or repair the file named above, or set SDDFLOW_MODE=learn, or disable the sddflow plugin. Commands that are not a commit, push or PR/MR are not affected.' ;;
    *)
        word=''; what="the guard ${guard}"; kind=''; fix='Name one of the known guard files.' ;;
esac

lead="${word%:}:"; [ -n "$word" ] || lead='guard-run:'
if ! command -v grep >/dev/null 2>&1; then
    printf '%s\n' "$lead the launcher cannot search without grep, so it cannot tell which commands ${what} concerns, and every command is refused. Install grep (every guard in this repository needs it)." >&2
    exit 2
fi

input=$(cat; printf x)
input=${input%x}

# mentions <pattern>: does the raw input hold the pattern? Plain text search, no parsing. A word is bounded by
# anything that is not a letter, digit, _ or -, or a JSON escape such as \n written in front of it.
B='(^|[^A-Za-z0-9_-]|\\[ntr])'
A='([^A-Za-z0-9_-]|$)'
mentions() { printf '%s' "$input" | grep -Eq "$1"; }

triggered() {
    case "${guard##*/}" in
        tmux-destructive-gate.sh) mentions 'tmux' && mentions 'kill' ;;
        payload-provenance-gate.sh) mentions 'curl' && mentions '@' ;;
        kill-guard.py) mentions "${B}(kill|pkill|killall)${A}" ;;
        gate.sh)
            { mentions "${B}git${A}" && mentions "${B}(commit|push)${A}"; } ||
                { mentions "${B}gh${A}" && mentions "${B}pr${A}"; } ||
                { mentions "${B}glab${A}" && mentions "${B}mr${A}"; } ;;
        *) return 0 ;;
    esac
}

# The guard runs in a subshell; its standard error goes to the outer capture, its standard output and exit code to
# the inner one, so neither loses a trailing newline.
case "$guard" in /*) file="$guard" ;; *) case "$0" in */*) file="${0%/*}/$guard" ;; *) file="./$guard" ;; esac ;; esac   # a bare name is in this directory
all=$({
    o=$(
        if [ -f "$file" ]; then
            # Isolate the Python guard from user settings, startup files and cache writes.
            if [ "$interp" = python3 ]; then
                set -- -IBS "$file" "$@"
            else
                set -- "$file" "$@"
            fi
            if command -v timeout >/dev/null 2>&1; then
                printf '%s' "$input" | timeout 10 "$interp" "$@" 2>&3 3>&-
            else
                printf '%s' "$input" | "$interp" "$@" 2>&3 3>&-
            fi
        else
            printf '%s\n' "the guard's file is missing: $file" >&3
            (exit 126)
        fi
        rc=$?
        printf '@@guard-run-rc@@%s' "$rc"
    )
    printf '@@guard-run-out@@%s' "$o"
} 3>&1)
err=${all%%@@guard-run-out@@*}
rest=${all#*@@guard-run-out@@}
rc=${rest##*@@guard-run-rc@@}
out=${rest%@@guard-run-rc@@*}
first=${err%%
*}

if [ "$rc" = 0 ]; then
    [ -z "$err" ] || printf '%s' "$err" >&2
    printf '%s' "$out"
    exit 0
fi

if [ "$rc" = 2 ] && [ -n "$word" ]; then
    case "$first" in "$word"*)
        printf '%s' "$err" >&2
        printf '%s' "$out"
        exit 2 ;;
    esac
fi

# A failure. Why, in a few words.
case "$rc" in
    3) cause="it could not decide: ${first:-no reason given}" ;;
    124) cause="it did not finish in 10 seconds" ;;
    126 | 127) cause="${first:-it could not be started} (exit $rc)" ;;
    2) cause="it failed (exit 2 without ${word:-its refusal word}): ${first:-no message}" ;;
    *) cause="it failed (exit $rc): ${first:-no message}" ;;
esac

# The evidence gate in learn or off mode never blocks, whatever is wrong with it.
if [ "${guard##*/}" = gate.sh ]; then
    if [ -n "$(printf '%s' "${SDDFLOW_MODE:-}" | grep -Ei '^(learn|off)$')" ]; then
        printf '%s\n' "sddflow: the evidence gate could not run ($cause); SDDFLOW_MODE says it never blocks, so nothing is refused." >&2
        exit 0
    fi
fi

if triggered; then
    printf '%s\n' "$lead ${what} could not run, so it could not check this command, and the command looks like one it guards (${kind}); it is refused rather than let through unchecked. Cause: ${cause}. This is not a judgement of your command. Repair: ${fix}" >&2
    exit 2
fi
exit 0
