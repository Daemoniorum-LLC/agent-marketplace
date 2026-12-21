#!/usr/bin/env bash
# Advice on an outstanding decision must never prevent the question itself.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HERE/lib/mode.sh" && . "$HERE/lib/infer.sh" && . "$HERE/lib/evidence.sh" || exit 3
IFS='|' read -r mode _ <<<"$(sddflow_resolve_mode)"
[ "$mode" != off ] || exit 0
payload="$(cat)"
cwd="$(jq -er '.cwd' <<<"$payload")" && cd "$cwd" || exit 3
repo="$(git rev-parse --show-toplevel)" || exit 0
branch="$(_infer_branch "$repo")"
base="$(infer_base "$repo")"; scope="$(infer_scope "$repo" "${base#*|}")"
key="$(infer_key "$branch")"; ev="$(infer_evidence_dir "$repo" "$branch")"
spec="$(infer_spec "$repo" "${scope#*|}" "${key#*|}" "${ev#*|}")" || exit 0
spec="${spec#*|}"
[ -f "$spec" ] || exit 0
result="$(bash "${HERE%/hooks}/skills/spec/clarify-check.sh" "$spec" 2>/dev/null)" && exit 0
[[ -n $result ]] || result='Check unavailable. Stop and restore Python 3, the installed plugin and its guides before retrying.'
jq -nc --arg message "$result" '{systemMessage:$message}'
