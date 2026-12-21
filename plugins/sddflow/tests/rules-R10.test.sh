#!/usr/bin/env bash
# R10 (spec 3.2, 3.9, 3.10.2): at a commit with code, REQUIREMENTS-CHECKLIST.md in the evidence dir with a valid block made
# against the spec as it is now (staged blob when staged), a line for every id in items and every line checked. Missing,
# unchecked, an id with no line and a changed spec are misses; no valid block is could-not-look; no spec and docs only
# are not-applicable; a waiver is waived; autonomous defers it at a commit and owes it at the hand-off.
# UNDER_TEST=<script> runs another gate against the same cases (the must-fail stubs). TAP output.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GATE="${UNDER_TEST:-$HERE/../hooks/gate.sh}"
command -v jq >/dev/null 2>&1 && command -v git >/dev/null 2>&1 || { echo "ok 1 - jq or git missing # SKIP COULD-NOT-LOOK"; exit 0; }
T="$(mktemp -d)" && [ -d "$T" ] && T="$(cd "$T" && pwd -P)" && [ -n "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@e.test GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@e.test
mkdir -p "$HOME" "$XDG_CONFIG_HOME"
for v in $(compgen -e | grep '^SDDFLOW_'); do unset "$v"; done
. "$HERE/../hooks/lib/ledger.sh"; . "$HERE/records.sh"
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
# Item ids are built at run time: the plugin's files may not carry a literal key-shaped string (denylist).
CK=CHK; I1="${CK}-1"; I2="${CK}-2"; I3="${CK}-3"
reason() { jq -r --arg r "$2" 'select(.kind == null and .rule == $r) | .reason // ""' "$1/.git/sddflow/ledger.jsonl" | tail -1; }
c() { SDDFLOW_MODE="${MODE:-strict}" gate "$R" "git commit -m x"; }
R="$(mkrepo r10)"; branch "$R"; put "$R" src/a.js 3
SPEC="docs/specs/issue-7-x.md"; . "$HERE/approved.sh"; approved_pair "$R"
F="$EV/REQUIREMENTS-CHECKLIST.md"
# ck <items json array> <line>...: the checklist, its lines, then one block made against the spec as staged now
ck() { local items="$1" h; shift; h="${local_hash:-$(git -C "$R" rev-parse ":$SPEC")}"
  { printf '# Requirements checklist\n\n'; printf '%s\n' "$@"; printf '\n'
    record_block "$(record_obj checklist "$(git -C "$R" rev-parse HEAD)" "$(jq -nc --arg p "$SPEC" --arg h "$h" --argjson i "$items" '{spec: {path: $p, hash: $h}, items: $i}')")"; } > "$F"; }
ITEMS="$(jq -nc --arg a "$I1" --arg b "$I2" '[$a, $b]')"
# missing: a miss (Q14), never pass
c; is "$RC/$(outcome "$R" R10)" "2/refuse" "no checklist: refused in strict"; has "$ERR" "sddflow R10" "the refusal names R10"; has "$ERR" "REQUIREMENTS-CHECKLIST.md" "and the file looked for"
MODE=learn c; is "$RC/$(outcome "$R" R10)" "0/advise" "learn: explained, exit 0"
MODE=autonomous c; is "$RC/$(outcome "$R" R10)" "0/deferred" "autonomous: deferred at a commit"
# every line checked and every id with a line: pass
ck "$ITEMS" "- [x] $I1 (AC one): is it a claim a test could fail on?" "- [x] $I2 (phase one): are there edge-case criteria?"
c; is "$(outcome "$R" R10)" pass "every item checked: pass"
ck "$ITEMS" "- [x] $I1 (AC one): is it a claim?" "- [x] $I2 (precondition): does it have a status? N/A: the spec has no preconditions"
c; is "$(outcome "$R" R10)" pass "an item checked with N/A: and a reason: pass"
# the box is what R10 reads: N/A: with a reason in an empty box is unchecked, and [x] with N/A: and no reason is not checked either
ck "$ITEMS" "- [x] $I1 (AC one): is it a claim?" "- [ ] $I2 (precondition): does it have a status? N/A: the spec has no preconditions"
c; is "$RC/$(outcome "$R" R10)" "2/refuse" "an empty box with N/A: and a reason: unchecked, refused"; has "$ERR" "unchecked lines: $I2" "with its id in the message"
ck "$ITEMS" "- [x] $I1 (AC one): is it a claim?" "- [x] $I2 (precondition): does it have a status? N/A:"
c; is "$RC/$(outcome "$R" R10)" "2/refuse" "[x] with N/A: and no reason: refused"; has "$ERR" "unchecked lines: $I2" "with its id in the message"
ck "$ITEMS" "- [x] $I1 (AC one): is it a claim?" "- [x] $I2 (precondition): does it have a status? N/A:   "
c; is "$(outcome "$R" R10)" refuse "[x] with N/A: and only spaces after it: refused"
# an id is matched whole: a line for the tenth item is not a line for the first
I10="${CK}-10"; ck "$(jq -nc --arg a "$I1" '[$a]')" "- [x] $I10 (AC ten): is it a claim?"
c; is "$RC/$(outcome "$R" R10)" "2/refuse" "items has the first id and only a line for the tenth: refused"; has "$ERR" "has no line for $I1" "naming the first id"
# an unchecked line, or an id in items with no line: a miss naming the ids
ck "$ITEMS" "- [x] $I1 (AC one): is it a claim?" "- [ ] $I2 (phase one): are there edge-case criteria?"
c; is "$RC/$(outcome "$R" R10)" "2/refuse" "an unchecked item: refused"; has "$ERR" "$I2" "with its id in the message"
ck "$(jq -nc --arg a "$I1" --arg b "$I2" --arg c "$I3" '[$a, $b, $c]')" "- [x] $I1 (AC one): is it a claim?" "- [x] $I2 (phase one): edge cases?"
c; is "$RC/$(outcome "$R" R10)" "2/refuse" "an id in items with no line: refused"; has "$ERR" "$I3" "with that id in the message"
ck "$ITEMS" "- [x] $I1 (AC one): is it a claim?" "- [x] $I2 (phase one): edge cases?" "- [ ] $I3 (open question): is it decided?"
c; is "$(outcome "$R" R10)" refuse "an unchecked line whose id is not in items is still a miss: every line is checked"
# the spec as it is now: the staged blob when the spec is staged, so a later unstaged edit does not change it
ck "$ITEMS" "- [x] $I1 (AC one): is it a claim?" "- [x] $I2 (phase one): edge cases?"
printf "\\n## Details\\nEdited, not staged\\n" >>"$R/$SPEC"; c; is "$(outcome "$R" R10)" pass "unstaged edit does not change staged approval"
OLD="$(git -C "$R" rev-parse ":$SPEC")"; git -C "$R" add "$SPEC"; NEW="$(git -C "$R" rev-parse ":$SPEC")"
c; is "$RC/$(outcome "$R" R10)" "2/refuse" "the spec edited and staged after the checklist: stale, refused"; has "$ERR" "${OLD:0:12}" "the message names the checklist's hash"; has "$ERR" "${NEW:0:12}" "and the spec's hash now"; has "$ERR" "sddflow:checklist" "and the skill to run again"
ck "$ITEMS" "- [x] $I1 (AC one): is it a claim?" "- [x] $I2 (phase one): edge cases?"; c; is "$(outcome "$R" R10)" pass "the checklist made again: pass"
# no valid block: could-not-look, never pass
printf '# Requirements checklist\n\n- [x] %s (AC one): is it a claim?\n' "$I1" > "$F"; c
is "$RC/$(outcome "$R" R10)" "2/could-not-look" "a checklist with no block: could-not-look, strict blocks"; has "$(reason "$R" R10)" "no sddflow-record block" "and the reason says so"
ck '[]' "- [x] $I1 (AC one): is it a claim?"; c; is "$(outcome "$R" R10)" could-not-look "a block with no items fails its schema: could-not-look"; has "$(reason "$R" R10)" "items" "naming items"
# a waiver, in WAIVERS.md or declared in the ledger: waived, never pass
rm "$F"; printf 'R10: a one-line fix\n' > "$EV/WAIVERS.md"; c; is "$RC/$(outcome "$R" R10)" "0/waived" "an R10 waiver in WAIVERS.md: waived"; rm "$EV/WAIVERS.md"
ledger_declare_waiver "$R" feat/issue-7-x R10 "declared"; c; is "$(outcome "$R" R10)" waived "an R10 waiver declared in the ledger: waived"
# no spec found: not-applicable, and R1 is the rule that says so
D="$(mkrepo r10n)"; branch "$D"; put "$D" src/a.js 3; SDDFLOW_MODE=strict gate "$D" "git commit -m x"
is "$(outcome "$D" R10)" not-applicable "no spec found: not-applicable"; has "$(reason "$D" R10)" "no spec" "with that reason"; is "$(outcome "$D" R1)" refuse "and R1 refuses"
# documentation only: not-applicable
N="$(mkrepo r10d)"; branch "$N"; put "$N" "docs/specs/issue-7-x.md" "" "**Status:** Approved"; put "$N" notes.md 2 words
SDDFLOW_MODE=strict gate "$N" "git commit -m x"; is "$RC/$(outcome "$N" R10)" "0/not-applicable" "a docs-only commit: not-applicable"
# autonomous: owed at the hand-off, in the one final message
A="$(mkrepo r10a)"; branch "$A"; put "$A" "docs/specs/issue-7-x.md" "" "**Status:** Approved"; put "$A" src/a.js 3; commit "$A" work
printf 'Worst: none\nCould not verify: x\n' > "$T/b.md"; SDDFLOW_MODE=autonomous gate "$A" "gh pr create --title t --body-file $T/b.md"
is "$RC/$(outcome "$A" R10)" "2/refuse" "autonomous PR open: R10 is owed and blocks"; has "$ERR" "sddflow:checklist" "the final message names sddflow:checklist"

# Phase 1: the status and the checklist must describe the same staged bytes.
R="$(mkrepo staged)"; branch "$R"; put "$R" src/app.js 2
F="$EV/REQUIREMENTS-CHECKLIST.md"
for state in Draft Approved; do
  put "$R" "$SPEC" "" "**Status:** $state"; if [[ $state == Approved ]]; then approved_pair "$R"; fi
  ck "$ITEMS" "- [x] $I1 check one" "- [x] $I2 check two"
  if [ "$state" = Draft ]; then disk=Approved; expected=2/refuse/pass
  else disk=Draft; expected=0/pass/pass; fi
  echo "**Status:** $disk" >"$R/$SPEC"
  c; is "$RC/$(outcome "$R" R1)/$(outcome "$R" R10)" "$expected" "index $state, disk $disk: both rules read the selected blob"
done

# Only a hook payload is sent. The fixture has no remote.
R="$(mkrepo sources)"; branch "$R"; put "$R" app.py 3; commit "$R" product
git -C "$R" switch -q main || exit 1
put "$R" guide.md 2; commit "$R" docs
SDDFLOW_MODE=strict gate "$R" "git push origin feat/issue-7-x"
is "$RC" 2 "docs checkout cannot exempt another branch's unreviewed product code"
git -C "$R" switch -q feat/issue-7-x || exit 1
SDDFLOW_MODE=strict gate "$R" "git push origin feat/issue-7-x"
is "$RC" 2 "unreviewed work also refused on its own branch"
SDDFLOW_MODE=autonomous gate "$R" "git push origin feat/issue-7-x HEAD:main"
is "$RC" 2 "base destination in second refspec still requires hand-off evidence"

echo changed >> "$R/app.py"
for selection in 'app.py' '-- app.py' deletion; do
  if [ "$selection" = deletion ]; then
    git -C "$R" restore app.py && git -C "$R" rm -q app.py || exit 1
    selection=''
  fi
  cmd="git commit -m edit $selection"
  SDDFLOW_MODE=strict gate "$R" "$cmd"
  is "$RC/$(outcome "$R" R1)/$(outcome "$R" R10)" "2/refuse/not-applicable" "$cmd without spec"
  echo '**Status:** Approved' > "$EV/SPEC.md"
  SDDFLOW_MODE=strict gate "$R" "$cmd"
  is "$RC/$(outcome "$R" R1)/$(outcome "$R" R10)" "2/refuse/not-applicable" "$cmd ignores unselected local approval"
  F="$EV/REQUIREMENTS-CHECKLIST.md"
  local_hash="$(git hash-object "$EV/SPEC.md")" ck "$ITEMS" "- [x] $I1 check one" "- [x] $I2 check two"
  SDDFLOW_MODE=strict gate "$R" "$cmd"
  is "$RC/$(outcome "$R" R1)/$(outcome "$R" R10)" "2/refuse/not-applicable" "$cmd local checklist cannot approve"
  rm -f "$F" "$EV/SPEC.md"
done
# Snapshot discovery, independent of what happens to be visible on disk.
R="$(mkrepo discovery)"; branch "$R"; F="$EV/REQUIREMENTS-CHECKLIST.md"
put "$R" app.py 2; commit "$R" base
approved_pair "$R"
ck "$ITEMS" "- [x] $I1 check one" "- [x] $I2 check two"
put "$R" app.py 3
rm "$R/$SPEC"; c
is "$RC/$(outcome "$R" R1)/$(outcome "$R" R10)" 0/pass/pass "indexed approval survives removal on disk"
SDDFLOW_MODE=strict gate "$R" "git commit -m edit app.py"
is "$RC/$(outcome "$R" R1)" 2/refuse "path-only excludes an unrelated staged approval"
git -C "$R" restore "$SPEC" && commit "$R" approved || exit 1
echo '**Status:** Draft' >"$R/$SPEC"
echo changed >>"$R/app.py"
SDDFLOW_MODE=strict gate "$R" "git commit -am edit"
is "$(outcome "$R" R1)/$(outcome "$R" R10)" refuse/refuse "all tracked takes the changed status and hash"
git -C "$R" rm -qf "$SPEC" || exit 1
mkdir -p "$R/docs/specs"; echo '**Status:** Approved' >"$R/$SPEC"
git -C "$R" add app.py; c
is "$RC/$(outcome "$R" R1)" 2/refuse "recreated approval cannot replace a staged deletion"
echo docs >>"$R/README.md"
SDDFLOW_MODE=strict gate "$R" "git commit -m edit README.md"
is "$RC/$(outcome "$R" R1)" 0/not-applicable "docs-only selection excludes staged code"
for pair in 'old.py new.md' 'old.md new.py'; do
  read -r old new <<<"$pair"
  R="$(mkrepo "$old")"; branch "$R"; put "$R" "$old" 4; commit "$R" before
  git -C "$R" mv "$old" "$new" || exit 1
  c; is "$(outcome "$R" R1)/$(outcome "$R" R8)" refuse/pass "rename $pair includes both endpoints"
  commit "$R" after
  SDDFLOW_MODE=autonomous gate "$R" "git push origin HEAD:main"
  is "$(outcome "$R" R8)" pass "handoff skips the deleted side of $pair"
done
SDDFLOW_MODE=autonomous gate "$R" "git push origin HEAD:main HEAD:work"
is "$RC/$(outcome "$R" R1)" 2/could-not-look "base first in multiple sources still requires final checks"
SDDFLOW_MODE=strict gate "$R" "git push origin main"
is "$RC/$(outcome "$R" R3)" 2/could-not-look "product checkout cannot supply evidence for another branch"
SDDFLOW_MODE=learn gate "$R" "git push origin main"
is "$RC/$(outcome "$R" R3)" 0/could-not-look "learn explains uncertainty without blocking"
has "$OUT" 'Cannot determine the selected changes' "learn shows the selection recovery"
for command in 'git -C "$PWD" push origin HEAD:main' 'git --git-dir=.git push origin HEAD:main'; do
  SDDFLOW_MODE=autonomous gate "$R" "$command"
  is "$RC" 2 "unresolved repository cannot bypass final checks"
done
R="$(mkrepo deleted)"; branch "$R"; put "$R" "$SPEC" "" '**Status:** Approved'; commit "$R" initial
git -C "$R" rm -q "$SPEC" || exit 1
put "$R" app.py 2; commit "$R" removal
mkdir -p "$R/docs/specs"; echo '**Status:** Approved' >"$R/$SPEC"
put "$R" app.py 4; c
is "$(outcome "$R" R1)" refuse "an untracked resurrection after a committed deletion cannot approve new code"
git -C "$R" remote add upstream "$R" && git -C "$R" update-ref refs/remotes/upstream/team/main main &&
  git -C "$R" branch --set-upstream-to=upstream/team/main >/dev/null || exit 1
SDDFLOW_MODE=autonomous gate "$R" "git push upstream HEAD:team/main"
is "$RC/$(outcome "$R" R1)" 2/refuse "the remote name and nested base branch are distinct at handoff"
git -C "$R" restore --staged app.py || exit 1
echo edit >>"$R/README.md"
SDDFLOW_MODE=strict gate "$R" "git add README.md && git commit -am update"
is "$RC/$(outcome "$R" R1)" 2/could-not-look "a preceding add cannot narrow an all-tracked commit"
mkdir -p "$T/failgit"
export ORIGINAL_GIT="$(command -v git)"
cat >"$T/failgit/git" <<'FAIL'
#!/usr/bin/env bash
for arg in "$@"; do [ "$arg" != diff ] || exit 73; done
exec "$ORIGINAL_GIT" "$@"
FAIL
chmod +x "$T/failgit/git"
PATH="$T/failgit:$PATH" c
is "$RC/$(outcome "$R" R1)" 2/could-not-look "a failed diff never implies docs only"
exit "$bad"
