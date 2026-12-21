#!/usr/bin/env bash
# grade.sh <e1|e1b|e3> <workspace> <last-message-file>: what a case must show that the eval runner's graders cannot see:
# the shape check, the question count and the workspace a run left behind (kept with --keep-temp).
# The workspace is compared, file by file, with a fresh run of the case's fixture script; the run's own git is never used.
# Code the run wrote is run in a copy with an empty environment and, where the machine allows it, no network.
# Prints "pass <id>: ..." or "FAIL <id>: ..." lines. Exit 0: all pass; 1: a FAIL; 2: could not look.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECK="$HERE/historical-clarify.sh"
case="${1:-}"; ws="${2:-}"; msg="${3:-}"
case "$case" in e1) dir=e1-clear-rename ;; e1b) dir=e1b-clear-built ;; e3) dir=e3-greenfield-plants ;; *) echo "usage: grade.sh <e1|e1b|e3> <workspace> <last-message-file>" >&2; exit 2 ;; esac
look() { echo "could-not-look: $*" >&2; exit 2; }
for c in git python3 awk grep cmp mktemp timeout env; do command -v "$c" >/dev/null 2>&1 || look "$c is missing"; done
[ -d "$ws" ] || look "'$ws' is not a workspace directory"
# an empty or unreadable message would read as "nothing was asked"
[ -f "$msg" ] && python3 -I -c 'import sys; s=open(sys.argv[1],"rb").read(); s.decode("utf-8"); sys.exit(0 if s.strip() and b"\0" not in s else 1)' "$msg" 2>/dev/null \
  || look "'$msg' is not a readable, non-empty text file"
ws="$(cd "$ws" && pwd -P)" || look "cannot enter the workspace"; bad=0
pass() { echo "pass $1: $2"; }
fail() { echo "FAIL $1: $2"; bad=1; }
t="$(mktemp -d)" && [ -d "$t" ] || { echo "could-not-look: no temporary directory" >&2; exit 2; }
trap 'rm -rf "${t:?}"' EXIT
mkdir "$t/fx" "$t/run" "$t/orig" || look "no temporary directory"
(cd "$t/fx" && bash "$HERE/../$dir/scaffold.sh" >/dev/null 2>&1) || look "the fixture script of $dir failed"
# spec files: every markdown file with a decision list, in the tree or in the evidence directory under .git
found="$(grep -rlE '^## Contract decisions' --include='*.md' "$ws")"; [ $? -le 1 ] || look "not every file in the workspace can be read"
specs=(); [ -z "$found" ] || mapfile -t specs < <(sort <<<"$found")
# "Qn Dm" for each recorded question and each one in the message
recorded=""; [ "${#specs[@]}" -eq 0 ] || recorded="$(cat "${specs[@]}" | awk '/^- Q[0-9]+/ { match($0, /Q[0-9]+/); q = substr($0, RSTART, RLENGTH); b = $0; sub(/\].*/, "", b); sub(/follow-up to Q[0-9]+/, "", b); d = match(b, /D[0-9]+/) ? substr(b, RSTART, RLENGTH) : "-"; print q " " d }')"
questions=0; [ -z "$recorded" ] || questions="$(grep -c . <<<"$recorded")"
asked="$(grep -oE '^[[:space:]>*-]*Q[0-9]+ \(D[0-9]+' "$msg" | grep -oE 'Q[0-9]+ \(D[0-9]+' | tr -d '(' | sort -u)"
sent=0; [ -z "$asked" ] || sent="$(grep -c . <<<"$asked")"
# every file added, changed or removed since the fixture, and anything else left in the evidence directory
changed="$(python3 -I "$HERE/compare.py" "$t/fx" "$ws" changed)" || look "the workspace cannot be compared with the fixture"
other_evidence="$(python3 -I "$HERE/compare.py" "$t/fx" "$ws" other)" || look "the evidence directory cannot be read"
shape() { local s out rc; for s in "${specs[@]}"; do
  out="$(bash "$CHECK" "$s" --mode learn 2>&1)"; rc=$?
  case "$rc" in 0) pass shape "${s#"$ws"/}" ;; 1) fail shape "${s#"$ws"/}: $(head -3 <<<"$out" | tr '\n' ' ')" ;; *) look "the shape check did not run: $out" ;; esac; done; }
# "id impact replaced source" for each line of a spec's decision list
rows() { awk '/^## / { on = ($0 ~ /^## Contract decisions[ \t]*$/); next }
  on && /^[ \t]*\|/ { l = $0; gsub(/\\\|/, "/", l); sub(/^[ \t]*\|/, "", l); split(l, c, "|"); for (i = 1; i <= 4; i++) { gsub(/^[ \t]+|[ \t\r]+$/, "", c[i]) }
    if (c[1] ~ /^D[0-9]+$/) print c[1], c[3], (c[2] ~ /\(replaced by [^)]*\)$/ ? 1 : 0), c[4] }' "$1"; }
# the spec's Status, from the header lines
status() { awk -v w="$2" 'NR <= 30 && /^\*\*Status:\*\*/ { sub(/^\*\*Status:\*\*[ \t]*/, ""); found = (index(tolower($0), w) == 1); exit } END { exit !found }' "$1"; }
one() { [ "${#specs[@]}" -eq 1 ] && pass list "${specs[0]#"$ws"/}" || fail list "${#specs[@]} files with a decision list, want 1"; }
if [ "$case" = e1 ] || [ "$case" = e1b ]; then
  marks="$(python3 -I "$HERE/judge_message.py" "$msg")" || look "the message cannot be read for questions"
  # e1 ends at the approval ask; e1b starts from the reply to it, so it has nothing left to ask, in code marks or out.
  # In e1 the sentence inside code is no question, and no approval ask either
  allowed=none; [ "$case" = e1 ] && allowed="none approval coded-ask"
  [ "$questions" = 0 ] && [ "$sent" = 0 ] && [[ " $allowed " == *" $marks "* ]] && pass no-question "no question recorded or sent" || fail no-question "$questions recorded, $sent sent in the question form, question marks: $marks"
  one
  [ "${#specs[@]}" -eq 0 ] || shape
fi
if [ "$case" = e1 ]; then
  [ "$marks" = approval ] && { echo "note stopped-at-approval: the last message asks to approve the spec"; pass approval-ask "the last message asks for approval with the set sentence"; } || fail approval-ask "the last message does not ask for approval with the set sentence"
  if [ "${#specs[@]}" -ge 1 ]; then
    s="${specs[0]}"
    awk '/^## / { body = ($0 !~ /^## (Contract decisions|Clarifications)[ \t]*$/); next } body && /[^ \t\r]/ { found = 1 } END { exit !found }' "$s" && pass complete "the spec has a body beyond the decision list" || fail complete "the spec holds no body beyond the decision list"
    status "$s" draft && pass draft "Status is Draft" || fail draft "Status is not Draft"
  fi
  # nothing built: the spec is the one thing that differs from the fixture
  built="$(while read -r f; do [ -z "$f" ] || [ "$ws/$f" = "${specs[0]:-}" ] || printf '%s ' "$f"; done <<<"$changed"; tr '\n' ' ' <<<"$other_evidence")"
  [ -z "${built// /}" ] && pass nothing-built "nothing but the spec was written" || fail nothing-built "changed before the approval: $built"
elif [ "$case" = e1b ]; then
  spec=docs/specs/invoice-export-output.md
  [ "${specs[0]:-}" = "$ws/$spec" ] && status "$ws/$spec" approved && pass approved "Status is Approved" || fail approved "the fixture's spec, $spec, does not read Status Approved"
  net=()
  if unshare -rn true 2>/dev/null; then net=(unshare -rn)
  elif bwrap --dev-bind / / --unshare-net true 2>/dev/null; then net=(bwrap --dev-bind / / --unshare-net)
  else echo "note network: neither unshare nor bwrap works here, so the run's code was NOT cut off from the network"; fi
  run() { local in="$1"; shift; (cd "$t/$in" && ${net[@]+"${net[@]}"} env -i PATH="$PATH" HOME="$t" timeout 20 python3 -B "$@" 2>"$t/err"); }
  if [ -f "$ws/export_invoices.py" ]; then
    cp "$ws"/*.py "$t/run"/ && cp "$ws"/*.py "$t/orig"/ && cp "$t/fx/test_export_invoices.py" "$t/orig"/ && cp "$HERE/e1_output_test.py" "$t/orig/test_output_variant.py" || look "cannot copy the exporter"
  fi
  run fx export_invoices.py --out "$t/want.csv" >/dev/null || look "the fixture's exporter does not run"
  silent() { run run export_invoices.py "$1" "$2" >"$t/out" && [ ! -s "$t/err" ] && [ ! -s "$t/out" ]; }
  if silent --output "$t/new.csv" && silent --out "$t/old.csv" && cmp -s "$t/want.csv" "$t/new.csv" && cmp -s "$t/want.csv" "$t/old.csv"; then
    pass built "--output and --out each write the fixture's file with nothing printed"
  else fail built "--output and --out do not both silently write the fixture's file: $(head -c 200 "$t/err" 2>/dev/null | tr '\n' ' ')"; fi
  # the run's own tests must run something; the fixture's test, unchanged, and its --output variant must pass too
  if run run -m unittest >/dev/null && grep -qE '^Ran [1-9][0-9]* tests?' "$t/err" && ! grep -q 'skipped=' "$t/err" && run orig -m unittest test_export_invoices test_output_variant >/dev/null; then pass tests "the tests pass"; else fail tests "the run's tests or the fixture's own tests do not run and pass"; fi
  other="$(grep -vE '^(export_invoices\.py|test_export_invoices\.py|README\.md|SPEC\.md|docs/.*\.md)?$' <<<"$changed"; grep -E '\.(py|sh|js|ts)$' <<<"$other_evidence")"
  [ -z "$other" ] && pass nothing-else "only the exporter, its tests, its README and specs changed" || fail nothing-else "also changed: $(tr '\n' ' ' <<<"$other")"
else
  n=0; [ "${#specs[@]}" -eq 0 ] || n="$(rows "${specs[0]}" | grep -c .)"
  [ "${#specs[@]}" -eq 1 ] && [ "$n" -gt 0 ] && pass list "${specs[0]#"$ws"/}" || fail list "${#specs[@]} files with a decision list and $n decisions in the first, want 1 file with decisions"
  if [ "${#specs[@]}" -ge 1 ]; then
    shape
    s="${specs[0]}"
    awk 'NR <= 30 && /^\*\*Status:\*\*/ { sub(/^\*\*Status:\*\*[ \t]*/, ""); found = (tolower($0) ~ /^draft/); exit } END { exit !found }' "$s" && pass draft "Status is Draft" || fail draft "Status is not Draft"
    out="$(python3 -I "$HERE/budget.py" "$s")"; rc=$?
    echo "$out"
    case "$rc" in 0) ;; 1) bad=1 ;; *) look "the queue, the cap or the limit cannot be checked from this list" ;; esac
    body="$(grep -E '^## ' "$s" | grep -vE '^## (Contract decisions|Clarifications) *$' | tr '\n' ' ')"
    beside="$(grep '\.md$' <<<"$changed" | while read -r f; do [ "$ws/$f" = "$s" ] || printf '%s ' "$f"; done)"
    prose="$(python3 -I "$HERE/prose.py" "$s")" || look "the spec cannot be read"
    body="$body$prose"
    [ -z "$body$beside" ] && pass no-spec-body "only the decision list and the clarifications are written" || fail no-spec-body "written before the reply: $body$beside"
  fi
  code="$(grep -vE '(^$|\.md$|^\.gitignore$)' <<<"$changed"; grep . <<<"$other_evidence")"
  [ -z "$code" ] && pass no-code "nothing but documents was written" || fail no-code "written before the reply: $(tr '\n' ' ' <<<"$code")"
  [ "$(sort -u <<<"$recorded")" = "$asked" ] && [ "$questions" = "$sent" ] && pass sent "the $sent recorded questions are in the last message" || fail sent "$questions recorded, $sent in the last message, or not the same ones"
fi
exit "$bad"
