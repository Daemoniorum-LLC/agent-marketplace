#!/usr/bin/env bash
# Git global options before the verb (spec 21 §3.1 as applied by spec 07 §3.11): `git -c k=v commit`,
# `git -C <dir> -c k=v commit` and mixed forms are evaluated like `git commit`, so R1/R10/R7/R8 give their real
# outcome. A global option that could change what is selected, or that the gate cannot read, stays unknown:
# could-not-look, refused in strict. TAP output.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GATE="${UNDER_TEST:-$HERE/../hooks/gate.sh}"
command -v jq >/dev/null 2>&1 && command -v git >/dev/null 2>&1 || { echo "ok 1 - jq or git missing # SKIP COULD-NOT-LOOK"; exit 0; }
T="$(mktemp -d)" && [ -d "$T" ] && T="$(cd "$T" && pwd -P)" && [ -n "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@e.test GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@e.test
mkdir -p "$HOME" "$XDG_CONFIG_HOME"
for v in $(compgen -e | grep '^SDDFLOW_'); do unset "$v"; done
. "$HERE/../hooks/lib/ledger.sh"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
is()  { [ "$1" = "$2" ] && ok "$3" || nok "$3: want '$2', got '$1'"; }
has() { case "$1" in *"$2"*) ok "$3" ;; *) nok "$3: want '$2' in '$1'" ;; esac; }
lacks() { case "$1" in *"$2"*) nok "$3: found '$2'" ;; *) ok "$3" ;; esac; }
mkrepo() { local r="$T/$1"; git init -q -b main "$r"; echo "# $1" > "$r/README.md"; git -C "$r" add -A; git -C "$r" commit -qm init; echo "$r"; }
branch() { git -C "$1" checkout -q -b feat/issue-7-x; EV="$1/.git/sddflow/feat-issue-7-x"; mkdir -p "$EV"; }
put() { mkdir -p "$(dirname "$1/$2")"; seq 1 "${3:-3}" > "$1/$2"; git -C "$1" add "$2"; }
# gate <cwd> <command>: runs the hook as the tool would; sets RC, ERR
gate() { jq -nc --arg c "$2" --arg d "$1" '{hook_event_name:"PreToolUse",tool_name:"Bash",cwd:$d,tool_input:{command:$c}}' | (cd "$1" && bash "$GATE") >"$T/out" 2>"$T/err"; RC=$?; ERR="$(cat "$T/err")"; }
outcome() { jq -r --arg r "$2" 'select(.kind == null and .rule == $r) | .outcome' "$1/.git/sddflow/ledger.jsonl" 2>/dev/null | tail -1; }
f3() { jq -r --arg r "$2" 'select(.kind == null and .rule == $r) | .facts.F3 // ""' "$1/.git/sddflow/ledger.jsonl" 2>/dev/null | tail -1; }

R="$(mkrepo r)"; branch "$R"; put "$R" src/a.js
ledger_declare_waiver "$R" feat/issue-7-x R10 "these cases test selection; R10 has its own tests"

# --- readable global options: R1's real refusal (no spec), never "unknown selection"
refused() { # <cwd> <command> <label>
  SDDFLOW_MODE=strict gate "$1" "$2"
  is "$RC" 2 "$3: strict, no spec: refused"
  has "$ERR" "S1 evidence is missing or inconsistent" "$3: the refusal is R1's own (S1 evidence is missing or inconsistent)"
  lacks "$ERR" "Cannot determine the selected changes" "$3: not refused as an unknown selection"
  is "$(outcome "$R" R1)" refuse "$3: R1 is refuse in the ledger, not could-not-look"
  lacks "$(f3 "$R" R1)" "unknown selection" "$3: F3 is a real scope"
}
refused "$R" "git commit -m x" "control: git commit"
refused "$R" "git -c user.name=F -c user.email=f@e.test commit -m x" "git -c k=v -c k=v commit"
refused "$R" "git -C . -c user.name=F commit -m x" "git -C . -c k=v commit"
refused "$T" "git -c commit.gpgsign=false -C $R --no-pager commit -m x" "mixed: -c, then -C <repo>, then --no-pager, from outside the repo"
refused "$T" "git -C $T -C r -c user.name=F commit -m x" "two -C options compose like git's (second relative to the first)"
refused "$R" "git --no-pager -c color.ui=never commit -m x" "--no-pager first"

SDDFLOW_MODE=learn gate "$R" "git -c user.name=F commit -m x"
is "$RC" 0 "learn: the -c form exits 0"; is "$(outcome "$R" R1)" advise "learn: R1 is advise, a real evaluation"

# A selected approved pair supports the global forms.
. "$HERE/approved.sh"; approved_pair "$R"
SDDFLOW_MODE=strict gate "$R" "git -c user.name=F -c user.email=f@e.test commit -m x"
is "$RC" 0 "with a reviewed pair, the -c form passes"; is "$(outcome "$R" R1)" pass "and R1 is pass"

# --- forms the gate cannot read, or that can change what is selected: unknown, refused in strict even with a spec
unknown() { # <command> <label>
  SDDFLOW_MODE=strict gate "$R" "$1"
  is "$RC" 2 "$2: strict refuses"
  is "$(outcome "$R" R1)" could-not-look "$2: R1 is could-not-look, never pass"
}
unknown "git -c core.worktree=/elsewhere commit -m x" "-c core.worktree (moves the work tree)"
unknown "git -c include.path=/elsewhere/cfg commit -m x" "-c include.path (loads other settings)"
unknown "git -c 'user.name=a b' commit -m x" "a quoted -c value"
unknown "git -c \"user.name=a b\" commit -m x" "a double-quoted -c value"
unknown "git -C '$R' -c 'user.name=a b' commit -m x" "a quoted -C directory and a quoted -c value"
unknown "git -c user.name=\$NAME commit -m x" "an expanded -c value"
unknown "git --namespace=x commit -m x" "an unknown global option"
unknown "git -c user.name=F commit -m x; git -c user.name=G commit -m y" "two commits in one command"

# --- a -c key that names a program git runs can change what is committed (an editor or a signing program can stage
# files), so it is never folded, whatever its namespace: unknown, refused in strict even with a spec
unknown "git -c core.editor=/tmp/ed commit -m x" "-c core.editor (runs a program)"
unknown "git -c core.pager=/tmp/pg commit -m x" "-c core.pager (runs a program)"
unknown "git -c gpg.program=/tmp/sign commit -S -m x" "-c gpg.program (runs a program)"
unknown "git -c gpg.ssh.program=/tmp/sign commit -S -m x" "-c gpg.ssh.program (runs a program)"
unknown "git -c gpg.x509.program=/tmp/sign commit -S -m x" "-c gpg.x509.program (runs a program)"
unknown "git -c gpg.ssh.defaultKeyCommand=/tmp/k commit -S -m x" "-c gpg.ssh.defaultKeyCommand (runs a program)"
unknown "git -c trailer.t.cmd=/tmp/t commit -m x" "-c trailer.<key>.cmd (runs a program)"
unknown "git -c trailer.t.command=/tmp/t commit -m x" "-c trailer.<key>.command (runs a program)"
unknown "git -c CORE.EDITOR=/tmp/ed commit -m x" "-c key case does not matter"
unknown "git -C . -c user.name=F -c core.editor=/tmp/ed commit -m x" "a program key after an allowed one"

# --- the narrowed namespaces keep their settings that run nothing
passes() { # <command> <label>
  SDDFLOW_MODE=strict gate "$R" "$1"
  is "$RC" 0 "$2: passes with a spec"; is "$(outcome "$R" R1)" pass "$2: R1 is pass"
}
passes "git -c gpg.format=ssh -c tag.gpgsign=false commit -m x" "-c gpg.format"
passes "git -c trailer.where=end -c trailer.t.key=T commit -m x" "-c trailer.where and trailer.<key>.key"
passes "git -c core.quotepath=false -c core.commentChar=+ commit -m x" "-c core.quotepath and core.commentChar"

# --- the library itself, for push too: a program key in the push-only core.<name> form is not folded either
. "$HERE/../hooks/lib/git-globals.sh"
norm() { git_globals_normalize "$1" "$2"; }
for k in core.editor core.pager core.sshCommand core.hooksPath core.fsmonitor; do
  if out="$(norm "git -C . -c $k=x push origin HEAD" push)"; then nok "push: -c $k=x is not folded (got '$out')"; else ok "push: -c $k=x is not folded"; fi
done
is "$(norm "git -C . -c core.quotepath=off push origin HEAD" push)" "git -C . push origin HEAD" "push: -c core.quotepath=off still folds"
is "$(norm "git -c gpg.format=ssh commit -m x" commit)" "git commit -m x" "commit: -c gpg.format folds"

# --- selection.sh's own push form, `git -c core.<name>=<value> push` with no -C: a core key that runs a program or
# redirects hooks is not read as a plain setting either. R3 is the probe: it reads the pushed ref, so an unknown
# selection is could-not-look, and a readable one is pass (a passed run on the pushed tree).
P="$(mkrepo p)"; git -C "$P" checkout -q -b feat/issue-7-x; seq 1 3 > "$P/src.js"; git -C "$P" add -A; git -C "$P" commit -qm work
ledger_run "$P" "npm test" passed "$(git -C "$P" rev-parse 'HEAD^{tree}')" observed feat/issue-7-x
SDDFLOW_MODE=strict gate "$P" "git -c core.quotepath=off push origin feat/issue-7-x"
is "$(outcome "$P" R3)" pass "push control: git -c core.quotepath=off push is read, R3 pass"
for k in core.sshCommand core.hooksPath core.gitProxy core.fsmonitor core.askPass core.editor core.pager core.alternateRefsCommand CORE.SSHCOMMAND; do
  SDDFLOW_MODE=strict gate "$P" "git -c $k=x push origin feat/issue-7-x"
  is "$RC" 2 "push: git -c $k=x push: strict refuses"
  is "$(outcome "$P" R3)" could-not-look "push: git -c $k=x push: R3 is could-not-look, never pass"
done
exit "$bad"
