#!/usr/bin/env bash
set -uo pipefail
unavailable='Check unavailable. Stop and restore Python 3, the installed plugin and its guides before retrying.'
file="$(dirname "$0")/approval.py"
if [[ -f $file && ! -L $file ]] && command -v python3 >/dev/null; then
    result="$(python3 -IBS "$file" "$@" 2>/dev/null)" && rc=0 || rc=$?
    if [[ $rc == 0 || ( $rc == 1 && -n $result ) ]]; then
        [[ -z $result ]] || printf '%s\n' "$result"
        exit "$rc"
    fi
fi
echo "$unavailable"
exit 2
