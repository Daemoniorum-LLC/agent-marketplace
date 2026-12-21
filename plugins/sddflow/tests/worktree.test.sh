#!/usr/bin/env bash
# I3 (spec 4, 9): no hook writes to the working tree or the index. Across every gate payload of bare-repo.test.sh, in each
# mode, and the SessionStart and observer payloads, in a repo that has a tracked project rule file, `git status
# --porcelain`, the index entries (`git ls-files -s`), the index file's raw bytes and the rule file's bytes are the same
# before and after. The raw bytes catch a write that changes no entry, such as a `git write-tree` on the repo's own
# index, which rewrites its cache-tree extension.
# UNDER_TEST=<script> runs another gate against the same cases (the must-fail stubs). TAP output.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; H="$HERE/../hooks"
GATE="${UNDER_TEST:-$H/gate.sh}"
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
# The bare-repo fixture, plus a tracked rule file: one source file, one commit, no remote, on a branch named work.
R="$T/wt"; git init -q -b main "$R"; mkdir -p "$R/src" "$R/docs"; echo 'int main(){return 0;}' > "$R/src/main.c"
printf '# Project Rules\n\n**Version:** 1\n**Date:** 2026-11-26\n\n### %s-1: keep it small\nOne thing per change.\n' "RULE" > "$R/docs/PROJECT-RULES.md"
git -C "$R" add -A; git -C "$R" commit -qm init; git -C "$R" checkout -q -b work
echo '/* staged */' >> "$R/src/main.c"; git -C "$R" add src/main.c; echo '/* not staged */' >> "$R/src/main.c"   # a staged and an unstaged change
B="$T/body.md"; printf 'Worst: none\nCould not verify: x\n' > "$B"
# snap: the working tree's status, the index entries, the index file's raw bytes and the rule file's bytes. The raw bytes
# are hashed first, before git status, which may refresh the index's stat data itself.
idx() { sha256sum < "$R/.git/index"; }
snap() { { idx; git -C "$R" status --porcelain; git -C "$R" ls-files -s; sha256sum < "$R/docs/PROJECT-RULES.md"; } | sha256sum; }
pay() { jq -nc --arg e "$1" --arg c "$2" --arg d "$R" '{hook_event_name:$e,tool_name:"Bash",cwd:$d,tool_input:{command:$c},
  tool_response:{stdout:"ok",stderr:"",interrupted:false},error:"Exit code 1",source:"startup"}'; }
# hook <label> <script> <event> <command> [mode]: runs one payload and asserts the snapshot did not move, and, on its own,
# that the index file's raw bytes did not either
hook() { local a b i j; i="$(idx)"; a="$(snap)"; pay "$3" "$4" | (cd "$R" && SDDFLOW_MODE="${5:-learn}" bash "$2") >/dev/null 2>&1; j="$(idx)"; b="$(snap)"
  is "$j" "$i" "$1: the index file's raw bytes are unchanged"
  is "$b" "$a" "$1: the working tree, the index and the rule file are unchanged"; }
S0="$(snap)"; R0="$(sha256sum < "$R/docs/PROJECT-RULES.md")"
for m in learn strict autonomous; do
  for c in "git commit -m x" "git commit -m y" "git push origin work" "git push origin main" "git push origin main:work" \
           "gh pr create --title t --body x" "gh pr create --title t --body-file $B"; do
    hook "$m: $c" "$GATE" PreToolUse "$c" "$m"
  done
done
hook "SessionStart" "$H/session-start.sh" SessionStart ""
hook "PostToolUse, a recognised gate run" "$H/observe.sh" PostToolUse "bash tests/run.sh"
hook "PostToolUseFailure, a recognised gate run" "$H/observe.sh" PostToolUseFailure "bash tests/run.sh"
is "$(snap)" "$S0" "after every payload, the snapshot is the one taken first"
is "$(sha256sum < "$R/docs/PROJECT-RULES.md")" "$R0" "and the rule file's bytes are the same"
[ -s "$R/.git/sddflow/ledger.jsonl" ] && ok "the hooks did run: the ledger has lines" || nok "the ledger is empty: nothing was checked"
exit "$bad"
