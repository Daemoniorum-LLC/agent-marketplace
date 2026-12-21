#!/usr/bin/env bash
# The ledger library (spec 3.6, section 2) and the evidence library (F5 helpers, section 5): append-only JSONL under the
# git common directory, every outcome reachable and counted separately, an unwritable ledger said on stderr every time,
# freshness against the latest commit in scope, spec status, unfilled templates, shas in scope. The gate half (a line before
# every exit, pass only with evidence) drives hooks/gate.sh. TAP output.
set -uo pipefail
LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")/../hooks/lib" && pwd)"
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
has() { case "$1" in $2) ok "$3" ;; *) nok "$3: want match '$2', got '$1'" ;; esac; }
L() { bash -c 'for f in ledger evidence; do . "$1/$f.sh"; done; shift; "$@"' _ "$LIB" "$@"; }
mkrepo() { git init -q -b main "$T/$1"; echo a > "$T/$1/a"; git -C "$T/$1" add -A; git -C "$T/$1" commit -qm init; echo "$T/$1"; }
R="$(mkrepo r)"; LED="$R/.git/sddflow/ledger.jsonl"
chk() { L ledger_check "$R" "${2:-learn}" "${3:-commit}" "$1" "${4:-pass}" abc123 "${5:-feat}" "${6:-}" '{"F1":"inferred(hook cwd)"}' "${7:-}"; }

# Path and shape
is "$(L ledger_path "$R")" "$LED" "the ledger lives at <git-common-dir>/sddflow/ledger.jsonl"
git -C "$R" worktree add -q "$T/wt" -b other; is "$(L ledger_path "$T/wt")" "$LED" "a linked worktree writes to the same ledger"
[ ! -e "$LED" ] && ok "reading the path creates nothing" || nok "ledger path created a file"
chk R1 learn commit pass feat "$R/ev/SPEC.md" ""; L ledger_check "$R" strict push R2 refuse abc feat "" '{"F7":"failed(x)"}' "no run recognised" 2>&1
line="$(sed -n 1p "$LED")"
is "$(jq -r '[.rule,.outcome,.mode,.moment,.head,.branch,.evidence,.facts.F1]|join(",")' <<<"$line")" "R1,pass,learn,commit,abc123,feat,$R/ev/SPEC.md,inferred(hook cwd)" "a check line has the fields of section 2"
has "$(jq -r .at <<<"$line")" '20??-??-??T??:??:??Z' "at is a UTC timestamp"
is "$(jq -r '.reason // "none"' <<<"$line")" none "an absent reason is absent, not empty"
is "$(sed -n 2p "$LED" | jq -r '.reason')" "no run recognised" "a reason is kept"
is "$(jq -r 'has("kind")' <<<"$line")" false "a check line carries no kind"

# Every outcome is reachable and counted separately; nothing is merged
rm -f "$LED"
for o in pass refuse advise deferred waived could-not-look off not-applicable; do chk R3 learn commit "$o" feat; done
is "$(wc -l < "$LED")" 8 "eight outcomes, eight lines"
counts="$(L ledger_counts "$R")"
for o in pass refuse advise deferred waived could-not-look off not-applicable; do is "$(grep -c "^R3	$o	1$" <<<"$counts")" 1 "outcome $o counted on its own"; done
L ledger_check "$R" learn commit R3 bogus h feat >/dev/null 2>&1; [ $? -ne 0 ] && ok "an unknown outcome returns non-zero" || nok "an unknown outcome was accepted"
is "$(wc -l < "$LED")" 8 "and writes nothing"

# Counts equal the lines read
rm -f "$LED"; chk R1 learn commit pass feat; chk R1 learn push refuse feat; chk R1 strict push refuse feat; chk R2 learn push deferred other
L ledger_run "$R" "npm test" failed tree1 observed feat; L ledger_declare_gate "$R" feat "make ci"; echo "garbage not json" >> "$LED"
is "$(L ledger_line_count "$R")" 7 "ledger_line_count reads every line"
is "$(L ledger_counts "$R" | awk '{s+=$3} END{print s}')" 4 "the per-rule counts sum to the check lines (run, declaration and garbage excluded)"
is "$(L ledger_counts "$R" feat | awk '{s+=$3} END{print s}')" 3 "counts can be filtered by branch"
is "$(L ledger_counts "$R" | grep -c '^R1	refuse	2$')" 1 "two refuse lines for one rule are counted as two"
is "$(L ledger_unreadable_count "$R")" 1 "a line that is not JSON is counted, not silently dropped"

# Append-only
first="$(sed -n 1p "$LED" | sha256sum)"; chk R9 learn pr-open pass feat; chk R9 learn pr-open advise feat
is "$(sed -n 1p "$LED" | sha256sum)" "$first" "earlier lines are untouched by later writes"
is "$(wc -l < "$LED")" 9 "each write adds exactly one line"

# Runs and declarations
rm -f "$LED"; L ledger_run "$R" "npm test" failed treeA observed feat; L ledger_run "$R" "npm test" passed treeB declared feat
is "$(jq -rs 'map([.kind,.status,.tree,.source,.command]|join(","))|join(";")' "$LED")" "run,failed,treeA,observed,npm test;run,passed,treeB,declared,npm test" "a Run line is kind run with status, tree, source and command"
L ledger_declare_gate "$R" feat "make ci"; L ledger_declare_gate "$R" other "cargo test"; L ledger_declare_red "$R" feat "npm test" "1 failing"
L ledger_declare_waiver "$R" feat R6 "no running service"; L ledger_declare_waiver "$R" other R5 "docs only"
is "$(L ledger_declared_gates "$R" feat)" "make ci" "declared gate commands are per branch"
is "$(L ledger_waivers "$R" feat)" "R6	no running service" "waivers are per branch, rule then reason"
is "$(L ledger_declared_reds "$R" feat)" "npm test	1 failing" "a declared red is command then failure line"

# Explained once per rule per branch
rm -f "$LED"
L ledger_explained "$R" feat R1 && nok "nothing written yet: not explained" || ok "nothing written yet: not explained"
chk R1 learn commit advise feat; L ledger_explained "$R" feat R1 && ok "an advise line in learn means explained" || nok "advise in learn did not mean explained"
L ledger_explained "$R" other R1 && nok "explained leaked to another branch" || ok "explained is per branch"
L ledger_explained "$R" feat R2 && nok "explained leaked to another rule" || ok "explained is per rule"
chk R2 autonomous commit deferred feat; chk R3 autonomous commit advise feat; chk R4 learn commit pass feat
L ledger_explained "$R" feat R2 && nok "deferred is not an explanation" || ok "a deferred line is not an explanation"
L ledger_explained "$R" feat R3 && nok "a silent autonomous advise is not an explanation" || ok "a silent autonomous advise is not an explanation"
L ledger_explained "$R" feat R4 && nok "pass is not an explanation" || ok "a pass is not an explanation"
chk R5 strict push refuse feat; L ledger_explained "$R" feat R5 && ok "a strict refusal counts as explained" || nok "a refusal did not count"

# An unwritable ledger is said on stderr every time and returns non-zero
rm -rf "${R:?}/.git/sddflow"; : > "$R/.git/sddflow"
e1="$(chk R1 2>&1 >/dev/null)"; rc1=$?; e2="$(chk R1 2>&1 >/dev/null)"
has "$e1" '*cannot write the ledger*' "an unwritable ledger is reported on stderr"
has "$e2" '*cannot write the ledger*' "and again on the next call, not only the first"
L ledger_check "$R" learn commit R1 pass h feat >/dev/null 2>&1; [ $? -ne 0 ] && ok "and the call returns non-zero" || nok "an unwritable ledger returned 0"
rm -f "$R/.git/sddflow"

# Evidence: freshness against the latest commit in scope
EV="$T/ev"; mkdir -p "$EV"; cd "$R" || exit 1
GIT_COMMITTER_DATE="@2000000000 +0000" git commit -q --allow-empty -m c1 --date="@2000000000 +0000"
sc="HEAD^!"; fr() { L evidence_freshness "$R" "$EV/CODE-REVIEW.md" "$sc"; }
is "$(fr)" "missing|" "freshness: no file is missing"
echo r > "$EV/CODE-REVIEW.md"; touch -d @2000000100 "$EV/CODE-REVIEW.md"; is "$(fr)" "fresh|2000000100|2000000000" "freshness: newer than the commit is fresh"
touch -d @2000000000 "$EV/CODE-REVIEW.md"; is "$(fr | cut -d'|' -f1)" fresh "freshness: equal is fresh (at least as new)"
touch -d @1999999999 "$EV/CODE-REVIEW.md"; is "$(fr)" "stale|1999999999|2000000000" "freshness: older than the commit is stale, both times given"
touch -d @2000000100 "$EV/CODE-REVIEW.md"; sc="HEAD..HEAD"; is "$(fr)" "no-commits|2000000100|" "freshness: an empty scope has no commit time"

# freshness reads the mtime on a stat that only knows the BSD form (-f %m), as on macOS
mkdir -p "$T/bsd"; cat > "$T/bsd/stat" <<'SH'
#!/bin/sh
[ "$1" = "-f" ] && [ "$2" = "%m" ] && { date -r "$3" +%s 2>/dev/null || /usr/bin/stat -c %Y "$3"; exit 0; }
exit 1
SH
chmod +x "$T/bsd/stat"; touch -d @2000000100 "$EV/CODE-REVIEW.md"; sc="HEAD^!"
is "$(PATH="$T/bsd:$PATH" fr)" "fresh|2000000100|2000000000" "freshness: falls back to the BSD stat form when -c is not understood"

# Evidence: spec status
st() { printf '%b' "$1" > "$EV/s.md"; L evidence_spec_status "$EV/s.md"; echo "rc=$?"; }
is "$(st '# T\n\n**Status:** Review\n')" "Review
rc=0" "spec status: the value after **Status:**"
is "$(st '# T\n**Status:**   Draft  \n')" "Draft
rc=0" "spec status: surrounding space is trimmed"
is "$(st '# T\n\nno status here\n')" "rc=1" "spec status: no status line returns 1"
is "$(st "$(printf '# T\n'; for i in $(seq 40); do echo line; done; echo '**Status:** Review')")" "rc=1" "spec status: a status line far below the header is not the header's"

# Evidence: unfilled templates
un() { printf '%b' "$1" > "$EV/u.md"; L evidence_unfilled "$EV/u.md" && echo unfilled || echo filled; }
is "$(un '')" unfilled "template: an empty file is unfilled"
is "$(un '# Review\n\n## Findings\n\n## Could not verify\n')" unfilled "template: headings only are unfilled"
is "$(un '# Review\n\n- <finding>\n- [describe]\n<!-- note -->\n| a | b |\n|---|---|\n')" unfilled "template: placeholders, comments and empty tables are unfilled"
is "$(un '# Review\n**Worst:** <one line>\n**Could not verify:**\n')" unfilled "template: a label with only a placeholder or nothing is unfilled"
is "$(un '# Review\n\nWorst: the gate is advisory\n')" filled "template: a labelled line with content is filled"
is "$(un '# Review\n\nAll findings addressed.\n')" filled "template: plain text is filled"

# Evidence: the commit an E2E record names
git -C "$R" commit -q --allow-empty -m c2; head="$(git -C "$R" rev-parse HEAD)"; base="$(git -C "$R" rev-parse HEAD~1)"
shaf() { echo "$1" > "$EV/E.md"; L evidence_sha_in_scope "$R" "$EV/E.md" "$2"; }
is "$(shaf "ran against $head" "$base..HEAD")" "ok|$head" "sha: a sha in scope"
is "$(shaf "ran against ${head:0:10}" "$base..HEAD")" "ok|${head:0:10}" "sha: an abbreviated sha in scope"
is "$(shaf "ran against $base" "$base..HEAD")" "outside|$base" "sha: a real commit outside scope"
is "$(shaf "no sha here, only words" "$base..HEAD")" "none|" "sha: no sha named"
is "$(shaf "deadbeefdeadbeef" "$base..HEAD")" "none|" "sha: a hex string that is not a commit is not a sha"
# a torn last line does not swallow the next record
TR="$(mkrepo torn)"; mkdir -p "$TR/.git/sddflow"; printf '{"kind":"gate","branch":"b","comm' > "$TR/.git/sddflow/ledger.jsonl"
L ledger_declare_gate "$TR" b "make test"
is "$(L ledger_declared_gates "$TR" b)" "make test" "a record appended after a torn line is readable"
is "$(L ledger_unreadable_count "$TR")" 1 "and the torn line is counted, not hidden"
# The gate half (spec 3.6, I5, I6): a line is written before every exit, for every rule the moment evaluates; pass names its
# evidence and is never written for a waived, could-not-look, deferred or not-applicable rule. UNDER_TEST runs another gate.
GATE="${UNDER_TEST:-$LIB/../gate.sh}"
gt() { jq -nc --arg c "$2" --arg d "$1" '{hook_event_name:"PreToolUse",tool_name:"Bash",cwd:$d,tool_input:{command:$c}}' | bash "$GATE" >"$T/gout" 2>"$T/gerr"; GRC=$?; }
GR="$(mkrepo g)"; git -C "$GR" checkout -q -b feat/issue-7-x; mkdir -p "$GR/src"; echo 1 > "$GR/src/a.js"; git -C "$GR" add -A; git -C "$GR" commit -qm work
GL="$GR/.git/sddflow/ledger.jsonl"; GEV="$GR/.git/sddflow/feat-issue-7-x"; mkdir -p "$GEV"
rules() { jq -r --arg m "$1" 'select(.kind == null and .moment == $m) | .rule' "$GL" | paste -sd, -; }
SDDFLOW_MODE=strict gt "$GR" "git push origin feat/issue-7-x"
is "$GRC" 2 "gate: a refusal exits 2"; is "$(rules push)" "R2,R3,R4,R5,R6" "gate: the line for each rule was written before the exit (I5)"
is "$(wc -l < "$GL" | tr -d ' ')" 5 "gate: and only those lines"
n0="$(wc -l < "$GL")"; SDDFLOW_MODE=strict gt "$GR" "git status"; is "$GRC$(wc -l < "$GL" | tr -d ' ')" "0$n0" "gate: a command that is not a gated moment writes nothing and exits 0"
SDDFLOW_MODE=strict gt "$GR" "curl -d '{\"x\":\"git push\"}' http://example.invalid/"; is "$GRC$(wc -l < "$GL" | tr -d ' ')" "0$n0" "gate: a git push inside a quoted payload is not gated"
is "$(jq -r 'select(.rule == "R2") | .outcome' "$GL")" could-not-look "gate: no recognised run is could-not-look, not pass"
printf 'R3: no gate here\nR4: trivial\n' > "$GEV/WAIVERS.md"; SDDFLOW_MODE=autonomous gt "$GR" "git push origin feat/issue-7-x"
is "$GRC" 0 "gate: autonomous push to a work branch exits 0"
is "$(jq -r 'select(.rule == "R3") | .outcome' "$GL" | tail -1)" waived "gate: a waived rule is waived, not pass (M4)"
is "$(jq -r 'select(.rule == "R4") | .outcome' "$GL" | tail -1)" waived "gate: a second waived rule is waived too"
is "$(jq -r 'select(.rule == "R6") | .outcome' "$GL" | tail -1)" deferred "gate: a deferred rule is deferred, never pass (M10)"
is "$(jq -r 'select(.rule == "R2") | .outcome' "$GL" | tail -1)" could-not-look "gate: autonomous could-not-look while working is could-not-look, never pass"
echo "# notes" > "$GR/notes.md"; git -C "$GR" add notes.md; SDDFLOW_MODE=strict gt "$GR" "git commit -m x"
is "$(jq -r 'select(.rule == "R8") | .outcome' "$GL" | tail -1)" pass "gate: a pass is written when the evidence was read"
[ "$(jq -r 'select(.kind == null and .outcome == "pass") | 1' "$GL" | grep -c 1)" -ge 1 ] && ok "gate: the ledger has at least one pass line to check (I6)" || nok "gate: no pass line, so the I6 check below would be vacuous"
is "$(jq -r 'select(.kind == null and .outcome == "pass") | .evidence // ""' "$GL" | grep -c '^$')" 0 "gate: every pass line names its evidence (I6)"
is "$(jq -r 'select(.rule == "R1") | .outcome' "$GL" | tail -1)" not-applicable "gate: a rule whose condition does not hold is not-applicable"
# off writes one line per moment; a payload that is not JSON is could-not-look; an unwritable ledger is said every time
n0="$(wc -l < "$GL" | tr -d ' ')"; SDDFLOW_MODE=off gt "$GR" "git push origin x"; is "$GRC$(cat "$T/gout")" 0 "gate: off exits 0 with no output"
is "$(tail -1 "$GL" | jq -r '[.outcome,.moment]|join("/")')" "off/push" "gate: off writes one off line for the moment"; is "$(wc -l < "$GL" | tr -d ' ')" "$((n0 + 1))" "gate: and only one"
cd "$GR" && printf 'not json' | SDDFLOW_MODE=learn bash "$GATE" >/dev/null 2>"$T/gerr"; is "$?" 0 "gate: a non-JSON payload exits 0 in learn"; [ -s "$T/gerr" ] && ok "gate: and says so on stderr" || nok "gate: silent on a non-JSON payload"
printf 'not json' | SDDFLOW_MODE=strict bash "$GATE" >/dev/null 2>&1; is "$?" 3 "gate: a non-JSON payload in strict says it cannot decide (exit 3); the launcher refuses a commit-like command"
grep -q could-not-look <(tail -2 "$GL") && ok "gate: and writes a could-not-look line" || nok "gate: no could-not-look line for a non-JSON payload"
cd "$T" || exit 1
rm -rf "${GR:?}/.git/sddflow"; : > "$GR/.git/sddflow"; SDDFLOW_MODE=learn gt "$GR" "git push origin x"; is "$GRC" 0 "gate: an unwritable ledger does not block in learn"
has "$(cat "$T/gerr")" "*cannot write the ledger*" "gate: and is said on stderr"
SDDFLOW_MODE=strict gt "$GR" "git push origin x"; is "$GRC" 2 "gate: an unwritable ledger exits 2 in strict, naming the cause"
exit "$bad"
