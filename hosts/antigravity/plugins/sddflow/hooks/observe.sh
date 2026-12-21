#!/usr/bin/env bash
# PostToolUse and PostToolUseFailure on Bash (spec 3.4). When the command is a quality-gate run (F7, recognised or
# declared), appends one Run to the ledger and writes nothing else (I3). The event is the status (P1): a
# PostToolUseFailure is "failed", a PostToolUse is "passed"; no exit code is read. The tree is the tree of the tracked and
# staged files, computed through a temporary index that starts as a copy of the repo's and is updated with git add -u, so the
# repo's own index is not touched (P6) and an untracked scratch file is not in it.
# Never blocks the tool call: it always exits 0, and anything it could not do is said on stderr.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
. "$HERE/lib/mode.sh"; . "$HERE/lib/infer.sh"

say() { echo "sddflow observe: $*" >&2; }
command -v jq >/dev/null 2>&1 && command -v git >/dev/null 2>&1 || { say "jq and git are needed; no Run recorded"; exit 0; }

payload="$(cat)"
jq -e . <<<"$payload" >/dev/null 2>&1 || { say "the hook payload is not JSON; no Run recorded"; exit 0; }
event="$(jq -r '.hook_event_name // ""' <<<"$payload")"; tool="$(jq -r '.tool_name // ""' <<<"$payload")"
cwd="$(jq -r '.cwd // ""' <<<"$payload")"; cmd="$(jq -r '.tool_input.command // ""' <<<"$payload")"
case "$event" in
  PostToolUse) status=passed ;;
  PostToolUseFailure) status=failed ;;
  *) exit 0 ;;
esac
[ "$tool" = Bash ] && [ -n "$cmd" ] || exit 0
[ "$(sddflow_resolve_mode | cut -d'|' -f1)" != off ] || exit 0

# The hook's cwd is the Bash tool's persistent cwd; the command's own cd is not followed: a Run is a fact about the
# repo the session is standing in.
[ -n "$cwd" ] || cwd="$PWD"; [ -d "$cwd" ] || exit 0
repo="$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null)" || exit 0
infer_gate_command "$repo" "$cmd" >/dev/null || exit 0
# The event says how the whole command ended, so only a command in which the gate decides it counts: a gate that follows ||, ;, a
# pipe, a background & or a newline can have been skipped or masked, and a help, list or dry-run flag runs nothing.
sk="$(command_skeleton "$cmd")"
# after &&, the gate's own status is the command's when it ran; a failure may mean the gate never ran, so a failed Run needs the gate first
if [ "$status" = failed ] && [[ "$sk" == *'&&'* ]]; then
  _first="${sk%%&&*}"; _infer_gate_segment "$repo" "$_first" >/dev/null || ! infer_gate_command "$repo" "$cmd" | grep -q '^inferred' || exit 0
fi
sk="${sk//&&/ }"
# a lone & is a background job (the shell returns before the gate has finished); >&, &> and 2>&1 are redirects
[[ "$sk" =~ (^|[^\>\&])\&([^\>\&]|$) ]] && exit 0
case "$sk" in *'|'* | *';'* | *$'\n'*) exit 0 ;; esac
grep -qE '(^|[[:space:]])(--help|-h|--version|--list|--listTests|--list-tests|--collect-only|--dry-run|--no-run)([[:space:]=]|$)' <<<"$sk" && exit 0
branch="$(_infer_branch "$repo")"

tmp="$(mktemp -d 2>/dev/null)" || { say "no temporary directory; no Run recorded for: $cmd"; exit 0; }
trap 'rm -rf "$tmp"' EXIT
idx="$(git -C "$repo" rev-parse --path-format=absolute --git-path index 2>/dev/null)"
[ -f "$idx" ] && cp "$idx" "$tmp/index"
# new blobs go to a throwaway object directory, so nothing is written to the repo's object store (I3)
mkdir "$tmp/obj"; objs="$(git -C "$repo" rev-parse --path-format=absolute --git-path objects 2>/dev/null)"
tree="$(export GIT_INDEX_FILE="$tmp/index" GIT_OBJECT_DIRECTORY="$tmp/obj" GIT_ALTERNATE_OBJECT_DIRECTORIES="$objs"; git -C "$repo" add -u >/dev/null 2>&1 && git -C "$repo" write-tree 2>/dev/null)" \
  || { say "could not compute the hash of the tracked and staged files; no Run recorded for: $cmd"; exit 0; }
# leading NAME=value assignments are dropped: they may carry a secret, and they are not what ran
rec="$cmd"; while [[ "$rec" =~ ^[[:space:]]*[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+(.*)$ ]]; do rec="${BASH_REMATCH[1]}"; done
ledger_run "$repo" "$rec" "$status" "$tree" observed "$branch" || true
exit 0
