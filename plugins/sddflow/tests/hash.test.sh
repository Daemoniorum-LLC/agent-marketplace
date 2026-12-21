#!/usr/bin/env bash
# The blob-hash helper (spec 3.10 "Hash"): which bytes a rule hashes at each moment, and that it names where they came
# from. At a commit, the staged blob when the file is in the index, else the file on disk; at a push or a PR/MR, the
# blob in the commit being checked; a file outside the repo is hashed from disk at every moment. Each hash is compared
# with what git itself prints for the same bytes. Repos are built in a throwaway directory, environment pinned (I8). TAP.
set -uo pipefail
LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")/../hooks/lib" && pwd)"
command -v git >/dev/null 2>&1 || { echo "ok 1 - git missing # SKIP COULD-NOT-LOOK"; exit 0; }
T="$(mktemp -d)" && [ -d "$T" ] && T="$(cd "$T" && pwd -P)" && [ -n "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@e.test GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@e.test
mkdir -p "$HOME" "$XDG_CONFIG_HOME"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
is()  { [ "$1" = "$2" ] && ok "$3" || nok "$3: want '$2', got '$1'"; }
has() { case "$1" in $2) ok "$3" ;; *) nok "$3: want match '$2', got '$1'" ;; esac; }
# h <args>: call the helper in a fresh shell from $T (not the repo: the helper must name its repo with -C); sets OUT, RC
h() { OUT="$(cd "$T" && bash -c '. "$1/evidence.sh"; shift; evidence_blob_hash "$@"' _ "$LIB" "$@" 2>&1)"; RC=$?; }
R="$T/r"; git init -q -b main "$R"; mkdir -p "$R/docs/specs"
printf 'v1\n' > "$R/docs/specs/s.md"; git -C "$R" add -A; git -C "$R" commit -qm one; C1="$(git -C "$R" rev-parse HEAD)"; S1="$(git -C "$R" rev-parse --short HEAD)"
V1="$(printf 'v1\n' | git hash-object --stdin)"; V2="$(printf 'v2\n' | git hash-object --stdin)"; V3="$(printf 'v3\n' | git hash-object --stdin)"

# commit: staged, then edited on disk: the STAGED blob, named as staged
printf 'v2\n' > "$R/docs/specs/s.md"; git -C "$R" add docs/specs/s.md; printf 'v3\n' > "$R/docs/specs/s.md"
h "$R" docs/specs/s.md commit; is "$RC|$OUT" "0|staged|$V2" "commit: a staged spec edited after staging gives the staged blob, named staged"
is "${OUT#*|}" "$(git -C "$R" rev-parse :docs/specs/s.md)" "commit: the hash is what git rev-parse :<path> prints"
# commit: a file not in the index is hashed from disk
printf 'new\n' > "$R/docs/specs/untracked.md"
h "$R" docs/specs/untracked.md commit; is "$RC|$OUT" "0|disk|$(git -C "$R" hash-object docs/specs/untracked.md)" "commit: a file not in the index is hashed from disk, named disk"
h "$R" "$R/docs/specs/untracked.md" commit; is "$RC|$OUT" "0|disk|$(git -C "$R" hash-object docs/specs/untracked.md)" "commit: an absolute path inside the repo is the same file"
h "$R" "$R/docs/specs/s.md" commit; is "$RC|$OUT" "0|staged|$V2" "commit: an absolute path inside the repo is looked up in the index"
h "$R" docs/specs/missing.md commit; has "$RC|$OUT" "1|failed(*missing.md*)|" "commit: nothing in the index and nothing on disk fails"
# push and pr: the blob in the commit named, whatever the index and the disk hold
for m in push pr; do
  h "$R" docs/specs/s.md "$m" "$C1"; is "$RC|$OUT" "0|commit($S1)|$V1" "$m: <sha>:<path> gives that commit's blob though the index and the disk differ"
  is "${OUT#*|}" "$(git -C "$R" rev-parse "$C1:docs/specs/s.md")" "$m: the hash is what git rev-parse <sha>:<path> prints"
  h "$R" docs/specs/untracked.md "$m" "$C1"; has "$RC|$OUT" "1|failed(*untracked.md*)|" "$m: a path that is not in the commit fails"
  h "$R" docs/specs "$m" "$C1"; has "$RC|$OUT" "1|failed(*)|" "$m: a directory in the commit is not a file and fails"
  h "$R" docs/specs/s.md "$m"; has "$RC|$OUT" "1|failed(*)|" "$m: no commit named fails"
done
# a file outside the repo, a spec in the evidence dir: from disk at every moment
EV="$T/ev"; mkdir -p "$EV"; printf 'outside\n' > "$EV/SPEC.md"; VO="$(git hash-object "$EV/SPEC.md")"
h "$R" "$EV/SPEC.md" commit; is "$RC|$OUT" "0|disk|$VO" "commit: a file outside the repo is hashed from disk"
h "$R" "$EV/SPEC.md" push "$C1"; is "$RC|$OUT" "0|disk|$VO" "push: a file outside the repo is hashed from disk"
h "$R" "$EV/SPEC.md" pr "$C1"; is "$RC|$OUT" "0|disk|$VO" "pr: a file outside the repo is hashed from disk"
h "$R" "$EV/none.md" push "$C1"; has "$RC|$OUT" "1|failed(*none.md*)|" "a missing file outside the repo fails"
# the default evidence dir is under the git common dir, which for an ordinary repo is under the toplevel: still outside
# the repo, so from disk at every moment. In a linked worktree the common dir is the main repo's .git.
GC="$(git -C "$R" rev-parse --path-format=absolute --git-common-dir)"; mkdir -p "$GC/sddflow/main"; printf 'in git dir\n' > "$GC/sddflow/main/SPEC.md"
VG="$(git hash-object "$GC/sddflow/main/SPEC.md")"
h "$R" "$GC/sddflow/main/SPEC.md" commit; is "$RC|$OUT" "0|disk|$VG" "commit: a spec in the default evidence dir, under .git, is hashed from disk"
h "$R" "$GC/sddflow/main/SPEC.md" push "$C1"; is "$RC|$OUT" "0|disk|$VG" "push: a spec in the default evidence dir, under .git, is hashed from disk"
h "$R" "$GC/sddflow/main/SPEC.md" pr "$C1"; is "$RC|$OUT" "0|disk|$VG" "pr: a spec in the default evidence dir, under .git, is hashed from disk"
git -C "$R" worktree add -q "$T/wt" -b wtb "$C1"; WG="$(git -C "$T/wt" rev-parse --path-format=absolute --git-common-dir)/sddflow/wtb"
mkdir -p "$WG"; printf 'worktree spec\n' > "$WG/SPEC.md"; VW="$(git hash-object "$WG/SPEC.md")"
WD="$(git -C "$T/wt" rev-parse --absolute-git-dir)"; printf 'own git dir\n' > "$WD/SPEC.md"; VD="$(git hash-object "$WD/SPEC.md")"
for m in commit push pr; do
  h "$T/wt" "$WG/SPEC.md" "$m" "$C1"; is "$RC|$OUT" "0|disk|$VW" "$m: in a linked worktree, a spec in the evidence dir under the common dir is hashed from disk"
  h "$T/wt" "$WD/SPEC.md" "$m" "$C1"; is "$RC|$OUT" "0|disk|$VD" "$m: in a linked worktree, a file in its own git dir is hashed from disk"
done
# the helper writes nothing: no object, no index change, no working-tree change
snap() { (git -C "$R" count-objects -v; git -C "$R" ls-files -s; git -C "$R" status --porcelain; cat "$R/docs/specs/"*) | sha256sum; }
a="$(snap)"; h "$R" docs/specs/untracked.md commit; h "$R" "$EV/SPEC.md" push "$C1"; h "$R" docs/specs/s.md commit; b="$(snap)"
is "$a" "$b" "nothing is written to the object store, the index or the working tree"
# push and pr at a commit that is not HEAD: the file differs between it and HEAD, and the earlier commit's blob is the one
printf 'v2\n' > "$R/docs/specs/s.md"; git -C "$R" add docs/specs/s.md; git -C "$R" commit -qm two
is "$(git -C "$R" rev-parse HEAD:docs/specs/s.md)" "$V2" "fixture: HEAD now holds v2, the first commit v1"
for m in push pr; do
  h "$R" docs/specs/s.md "$m" "$C1"; is "$RC|$OUT" "0|commit($S1)|$V1" "$m: an earlier commit's blob, not HEAD's, when the file differs between them"
  h "$R" docs/specs/s.md "$m" "$S1"; is "$RC|$OUT" "0|commit($S1)|$V1" "$m: an earlier commit named by a 7-digit prefix gives its blob"
done
# an unknown moment, and a directory that is not a repo
h "$R" docs/specs/s.md merge; has "$RC|$OUT" "1|failed(*)|" "an unknown moment fails"
mkdir -p "$T/plain"; h "$T/plain" x.md commit; has "$RC|$OUT" "1|failed(*)|" "not a git repository fails"
exit "$bad"
