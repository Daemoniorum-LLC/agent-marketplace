#!/usr/bin/env bash
# Inference F1 to F8 (spec 3.3): each fact's primary, fallback and failed case, asserting the recorded FactState
# ("state|value", state = inferred(how) | fallback(which) | failed(why)). Every repo is built with git init in a
# throwaway directory and the environment is pinned (I8). TAP output.
set -uo pipefail
LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")/../hooks/lib" && pwd)"
command -v jq >/dev/null 2>&1 && command -v git >/dev/null 2>&1 || { echo "ok 1 - jq or git missing # SKIP COULD-NOT-LOOK"; exit 0; }
T="$(mktemp -d)" && [ -d "$T" ] && T="$(cd "$T" && pwd -P)" && [ -n "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@e.test GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@e.test
mkdir -p "$HOME" "$XDG_CONFIG_HOME"
for v in $(compgen -e | grep '^SDDFLOW_'); do unset "$v"; done
# Ticket-shaped strings are built at run time: the plugin's files may not carry a literal key (denylist).
PFX=QQQ; K5="${PFX}-5"; K9="${PFX}-9"; KA="${PFX}A-12"; KP="${PFX}P-9"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
# run <cwd> <fn> args...: call a library function from <cwd> in a fresh shell (the hook's cwd).
run() { local cwd="$1"; shift; (cd "$cwd" && bash -c 'for f in gated-repo evidence ledger infer; do . "$1/$f.sh"; done; shift; "$@"' _ "$LIB" "$@") 2>&1; }
is()  { [ "$1" = "$2" ] && ok "$3" || nok "$3: want '$2', got '$1'"; }
has() { case "$1" in $2) ok "$3" ;; *) nok "$3: want match '$2', got '$1'" ;; esac; }
commit() { echo "$2" > "$1/${3:-f.txt}"; git -C "$1" add -A; git -C "$1" commit -qm "${2}"; }
mk() { git init -q -b "${2:-main}" "$T/$1"; commit "$T/$1" init a.txt; echo "$T/$1"; }
# A remote with main and develop, and a clone: the shape of a normal work repo.
git init -q --bare -b main "$T/origin.git"
W="$T/work"; git clone -q "$T/origin.git" "$W" 2>/dev/null; commit "$W" one; git -C "$W" push -q origin main
git -C "$W" checkout -q -b develop; commit "$W" two; git -C "$W" push -q origin develop
git -C "$W" remote set-head origin main >/dev/null

# F1: the repo the command acts on
PUSH='git[[:space:]]+push'
R="$(mk r1)"; O="$(mk other)"
is "$(run "$R" infer_repo 'git push' "$PUSH")" "inferred(hook cwd)|$R" "F1: no relocation: the hook's cwd, resolved to the toplevel"
is "$(run "$R/.." infer_repo "git -C $O push" "$PUSH")" "inferred(git -C)|$O" "F1/I7: git -C other-repo push is judged against other-repo"
is "$(run "$R" infer_repo "cd $O && git push" "$PUSH")" "inferred(leading cd)|$O" "F1: a leading cd is followed"
has "$(run "$T" infer_repo 'git push' "$PUSH")" 'failed(*)|' "F1: not a git repo is failed"
has "$(run "$R" infer_repo 'cd "$SOMEWHERE" && git push' "$PUSH")" 'failed(*)|' "F1: an unresolvable cd is failed"

# F2: base branch
git -C "$W" checkout -q -b feat/a develop; commit "$W" three; git -C "$W" branch -q --set-upstream-to=origin/develop
is "$(run "$W" infer_base "$W")" "inferred(upstream)|origin/develop" "F2: the branch's upstream target"
git -C "$W" push -q origin feat/a:feat/a; git -C "$W" branch -q --set-upstream-to=origin/feat/a
is "$(run "$W" infer_base "$W")" "inferred(origin/HEAD)|origin/main" "F2: an upstream that is the branch itself is skipped; origin/HEAD is used"
git -C "$W" branch -q --unset-upstream; git -C "$W" remote set-head origin -d >/dev/null
is "$(run "$W" infer_base "$W")" "fallback(origin/develop)|origin/develop" "F2: no upstream, no origin/HEAD: first of develop, main, master on the remote"
R2="$(mk r2 trunk)"; git -C "$R2" branch -q develop; git -C "$R2" checkout -q -b feat
is "$(run "$R2" infer_base "$R2")" "fallback(develop)|develop" "F2: no remote: a local develop"
R3="$(mk r3 work)"
is "$(run "$R3" infer_base "$R3")" "failed(no base branch found)|" "F2: nothing to be a base is failed"

# F3: scope
git -C "$W" checkout -q feat/a
S="$(run "$W" infer_scope "$W" origin/develop)"; has "$S" 'inferred(merge-base with origin/develop)|*..HEAD' "F3: merge-base..HEAD"
is "$(git -C "$W" rev-list --count "${S#*|}")" 1 "F3: the range holds the branch's own commit"
git -C "$W" checkout -q develop; git -C "$W" branch -q --set-upstream-to=origin/develop
S="$(run "$W" infer_scope "$W" origin/develop)"; is "$S" "fallback(@{upstream}..HEAD)|origin/develop..HEAD" "F3: on the base branch itself: @{upstream}..HEAD"
git -C "$W" checkout -q main; git -C "$W" branch -q --unset-upstream
S="$(run "$W" infer_scope "$W" main)"; is "$S" "fallback(HEAD alone)|HEAD^!" "F3: on the base, no upstream: HEAD alone"
is "$(git -C "$W" rev-list --count HEAD^!)" 1 "F3: HEAD^! is one commit"
git -C "$W" checkout -q feat/a
is "$(run "$W" infer_scope "$W" "")" "fallback(HEAD alone)|HEAD^!" "F3: no base: HEAD alone"
U="$T/unborn"; git init -q -b main "$U"
is "$(run "$U" infer_scope "$U" "")" "fallback(no commits yet; the staged diff only)|" "F3: no commits yet"

# F4: ticket key
k() { is "$(run "$T" infer_key "$1")" "$2" "F4: $1"; }
k "feature/$KA-sddflow" "inferred(ticket key in the branch name)|$KA"
k feature/issue-20-sddflow "inferred(issue-<n> in the branch name)|issue-20"
k gh-7-fix "inferred(gh-<n> in the branch name)|gh-7"
k feature/42-thing "inferred(leading number)|#42"
k "feature/$KP-issue-20" "inferred(ticket key in the branch name)|$KP"
k main "failed(no ticket key in the branch name)|"
k proj-9 "failed(no ticket key in the branch name)|"

# F5: evidence dir
G="$(git -C "$W" rev-parse --git-common-dir)"; G="$(cd "$W" && cd "$G" && pwd -P)"
is "$(run "$W" infer_evidence_dir "$W" feat/a)" "inferred(git directory)|$G/sddflow/feat-a" "F5: under the git directory, slashes to dashes"
git -C "$W" worktree add -q "$T/wt" -b feat/wt develop
is "$(run "$T/wt" infer_evidence_dir "$T/wt" feat/wt)" "inferred(git directory)|$G/sddflow/feat-wt" "F5: a linked worktree shares the common git directory"
mkdir "$T/ev"; is "$(SDDFLOW_EVIDENCE_DIR="$T/ev" run "$W" infer_evidence_dir "$W" feat/a)" "inferred(SDDFLOW_EVIDENCE_DIR)|$T/ev" "F5: SDDFLOW_EVIDENCE_DIR names the dir"
has "$(SDDFLOW_EVIDENCE_DIR="$T/none" run "$W" infer_evidence_dir "$W" feat/a)" "failed(*$T/none*)|*" "F5: a missing SDDFLOW_EVIDENCE_DIR is failed and names the path"
: > "$T/afile"; has "$(SDDFLOW_EVIDENCE_DIR="$T/afile" run "$W" infer_evidence_dir "$W" feat/a)" 'failed(*)|*' "F5: SDDFLOW_EVIDENCE_DIR that is a file is failed"

# F6: spec for the work
SR="$(mk sp)"; git -C "$SR" checkout -q -b feat/$K5-x; mkdir -p "$SR/docs/specs"; EV="$T/spev"; mkdir -p "$EV"
sp() { run "$SR" infer_spec "$SR" "$1" "$2" "$EV"; }
has "$(sp HEAD^! "$K5")" "failed(searched:*docs/specs*$K5*)|" "F6: nothing found: failed, and the message lists the places searched"
echo "# s" > "$EV/SPEC.md"; is "$(sp HEAD^! "$K5")" "inferred(SPEC.md in the evidence dir)|$EV/SPEC.md" "F6: SPEC.md in the evidence dir"; rm "$EV/SPEC.md"
echo "x" > "$SR/docs/specs/01-new.md"; git -C "$SR" add -A; git -C "$SR" commit -qm spec
is "$(sp HEAD^! "")" "inferred(added or changed under docs/specs in scope)|$SR/docs/specs/01-new.md" "F6: a file under the specs dir added in scope"
echo "y" > "$SR/docs/specs/02-staged.md"; git -C "$SR" add -A
has "$(sp HEAD..HEAD "")" 'inferred(*staged*)|*02-staged.md' "F6: a staged file under the specs dir"
git -C "$SR" commit -qm more; git -C "$SR" mv docs/specs/01-new.md docs/specs/$K5-named.md; git -C "$SR" commit -qm rename
has "$(sp HEAD..HEAD "$K5")" "inferred(*name*)|*$K5-named.md" "F6: a spec found by the ticket key in its name when none is in scope"
echo "see $K9 here" > "$SR/docs/specs/09.md"; git -C "$SR" add -A; git -C "$SR" commit -qm nine
has "$(sp HEAD..HEAD "$K9")" 'inferred(*text*)|*09.md' "F6: a spec whose text has the ticket key"

# F7: quality-gate commands, recognised from the skeleton plus the manifest
GR="$(mk gate)"; : > "$GR/package.json"; : > "$GR/Cargo.toml"; : > "$GR/pyproject.toml"; printf 'test:\n\techo hi\n' > "$GR/Makefile"
mkdir "$GR/tests"; echo 'exit 0' > "$GR/tests/run.sh"
g() { local out; out="$(run "$GR" infer_gate_command "$GR" "$2")"; case "$1" in yes) has "$out" 'inferred(*)|*' "F7: $2 is a gate run";; no) has "$out" 'failed(*)|' "F7: $2 is not";; esac; }
g yes 'npm test'; g yes 'pnpm run lint'; g yes 'yarn test --watch=false'; g yes 'cargo clippy -- -D warnings'; g yes 'pytest -q tests/'
g yes 'python -m pytest'; g yes 'make test'; g yes 'cd sub && npm test'; g yes 'FOO=1 cargo test'; g yes 'bash tests/run.sh sddflow'
g no 'npm install'; g no 'echo "npm test"'; g no 'make deploy'; g no 'go test ./...'; g no 'git commit -m "npm test"'
rm "$GR/package.json"; g no 'npm test'
printf 'unrelated:\n\techo\n' > "$GR/Makefile"; g no 'make test'
g no './deploy.sh'
run "$GR" ledger_declare_gate "$GR" main './deploy.sh --check' >/dev/null
is "$(run "$GR" infer_gate_command "$GR" './deploy.sh --check')" "fallback(declared)|./deploy.sh --check" "F7: a command declared for the branch is recognised"
is "$(run "$GR" infer_gate_command "$GR" './deploy.sh --other' | cut -d'|' -f1 | cut -c1-7)" "failed(" "F7: only the declared command is"
# F6: the key is matched whole, in a file name and in the text: the key may not be followed by a digit
kb="AB""C"; WK="$(mk wk)"; mkdir -p "$WK/docs/specs"; WE="$T/wkev"; mkdir -p "$WE"
wk() { run "$WK" infer_spec "$WK" "" "$1" "$WE"; }
echo "x" > "$WK/docs/specs/$kb-12-other.md"; echo "work for #123 only" > "$WK/docs/specs/other.md"
has "$(wk "#12")" "failed(*" "F6: #12 does not find a spec that names only #123"
has "$(wk "$kb-1")" "failed(*" "F6: a key ending in 1 does not find $kb-12-other.md"
echo "x" > "$WK/docs/specs/$kb-1-foo.md"
has "$(wk "$kb-1")" "inferred(*name*)|*$kb-1-foo.md" "F6: a key ending in 1 finds $kb-1-foo.md by name"
rm "$WK/docs/specs/$kb-1-foo.md"; echo "This is the spec for $kb-1." > "$WK/docs/specs/text.md"
has "$(wk "$kb-1")" "inferred(*text*)|*text.md" "F6: a key ending in 1 finds a spec whose text has the key."
echo "ticket #12, see" > "$WK/docs/specs/hash.md"
has "$(wk "#12")" "inferred(*text*)|*hash.md" "F6: #12 finds text naming #12 followed by a comma"
# F8: the project rule file, the first TRACKED one (in the index) of docs/PROJECT-RULES.md, PROJECT-RULES.md, .github/PROJECT-RULES.md
RF="$(mk rules)"; rf() { run "$RF" infer_rules_file "$RF"; }
# put <path>: write and stage one rule file; clear: remove every candidate from the index and the disk
put() { mkdir -p "$(dirname "$RF/$1")"; echo "# Project Rules" > "$RF/$1"; git -C "$RF" add -- "$1"; }
clear() { git -C "$RF" rm -q --cached --ignore-unmatch -- docs/PROJECT-RULES.md PROJECT-RULES.md .github/PROJECT-RULES.md CLAUDE.md AGENTS.md >/dev/null; rm -f "$RF/docs/PROJECT-RULES.md" "$RF/PROJECT-RULES.md" "$RF/.github/PROJECT-RULES.md" "$RF/CLAUDE.md" "$RF/AGENTS.md"; }
is "$(rf)" "fallback(none)|" "F8: none found is fallback(none)"
for p in docs/PROJECT-RULES.md PROJECT-RULES.md .github/PROJECT-RULES.md; do
  clear; put "$p"; git -C "$RF" commit -qm "rules $p"; is "$(rf)" "inferred(tracked)|$p" "F8: $p alone, committed, is found"
done
clear; put .github/PROJECT-RULES.md; put PROJECT-RULES.md; is "$(rf)" "inferred(tracked)|PROJECT-RULES.md" "F8: PROJECT-RULES.md before .github/PROJECT-RULES.md"
put docs/PROJECT-RULES.md; is "$(rf)" "inferred(tracked)|docs/PROJECT-RULES.md" "F8: docs/PROJECT-RULES.md first of all three"
git -C "$RF" rm -q --cached PROJECT-RULES.md; is "$(rf)" "inferred(tracked)|docs/PROJECT-RULES.md" "F8: docs/PROJECT-RULES.md before .github/PROJECT-RULES.md"
clear; echo "# Project Rules" > "$RF/PROJECT-RULES.md"; is "$(rf)" "fallback(none)|" "F8: an untracked PROJECT-RULES.md is not found"
put .github/PROJECT-RULES.md; is "$(rf)" "inferred(tracked)|.github/PROJECT-RULES.md" "F8: an untracked PROJECT-RULES.md beside a tracked .github/PROJECT-RULES.md: the tracked one"
clear; put PROJECT-RULES.md; is "$(rf)" "inferred(tracked)|PROJECT-RULES.md" "F8: a staged, not yet committed file is found (tracked means in the index)"
clear; echo "# c" > "$RF/CLAUDE.md"; echo "# a" > "$RF/AGENTS.md"; git -C "$RF" add CLAUDE.md AGENTS.md; git -C "$RF" commit -qm prose
is "$(rf)" "fallback(none)|" "F8: CLAUDE.md and AGENTS.md are never the rule file"
has "$(run "$T" infer_rules_file "$T")" 'failed(*)|' "F8: not a git repository is failed"
exit "$bad"
