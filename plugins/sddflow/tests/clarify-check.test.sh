#!/usr/bin/env bash
# clarify-check.sh (spec 19, 3.6, 3.7, 3.11 and 3.12): good specs pass; each bad one fails on its own row and no other.
# Each bad spec is a good fixture with one change. UNDER_TEST=<script> runs another check against the same cases.
# Citations are looked up in the fixture repo, fixtures/clarify/repo, which every run names with --root.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECK="${UNDER_TEST:-$HERE/../evals/lib/historical-clarify.sh}"
FX="${FIXTURES:-$HERE/fixtures/clarify}"
T="$(mktemp -d)" && [ -d "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
n=0 bad=0 WANT=""
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
run() { OUT="$(bash "$CHECK" "$@" --root "$FX/repo" 2>&1)"; RC=$?; ROWS="$(grep -oE '^C[0-9]+' <<<"$OUT" | sort -u | paste -sd, -)"; }
# good <label> <file> [args]
good() { local l="$1"; shift; run "$@"; [ "$RC$OUT" = 0 ] && ok "good: $l" || nok "good: $l: exit $RC: $(head -c 300 <<<"$OUT" | tr '\n' ' ')"; }
# bad <row> <label> <fixture> <python expression over s> [args]: the changed copy fails on <row> only, naming a line
# (and, with WANT set, on a finding that says WANT)
bad() {
  local row="$1" l="$2" f="$T/b$n.md" rr good=1
  if ! python3 -I -c 'import sys; s=open(sys.argv[1]).read(); r=eval(sys.argv[3]); assert r != s; open(sys.argv[2],"w").write(r)' "$FX/$3" "$f" "$4"; then nok "$row $l: the change did not apply"; return; fi
  shift 4; run "$f" "$@"
  [ "$RC" = 1 ] && [ "$ROWS" = "$row" ] || good=0
  for rr in ${row//,/ }; do grep -qE "^$rr line [0-9]+: " <<<"$OUT" || good=0; done
  [ -z "$WANT" ] || grep -F "$WANT" <<<"$OUT" | grep -qE "^C[0-9]+ line [0-9]+: " || good=0
  if [ "$good" = 1 ]; then ok "$row: $l"; else nok "$row: $l: exit $RC, rows '$ROWS': $(head -c 300 <<<"$OUT" | tr '\n' ' ')"; fi
}
# badm <fragment> <row> <label> <fixture> <expression> [args]: as bad, and the finding says <fragment>
badm() { WANT="$1"; shift; bad "$@"; WANT=""; }
# badr <rows> <fragment> <label> <fixture> <expression> [args]: as badm, the copy is reported on each of the rows (comma-separated) and on no other
badr() { local rows="$1"; shift; badm "$1" "$rows" "${@:2}"; }
# okay <label> <fixture> <python expression> [args]: the changed copy still passes
okay() {
  local l="$1" f="$T/o$n.md"
  if ! python3 -I -c 'import sys; s=open(sys.argv[1]).read(); r=eval(sys.argv[3]); assert r != s; open(sys.argv[2],"w").write(r)' "$FX/$2" "$f" "$3"; then nok "$l: the change did not apply"; return; fi
  shift 3; good "$l" "$f" "$@"
}
# cnl <label> <fixture> <python expression>: a citation that cannot be looked up: exit 2, a could-not-look line, no finding
cnl() {
  local l="$1" f="$T/c$n.md"
  if ! python3 -I -c 'import sys; s=open(sys.argv[1]).read(); r=eval(sys.argv[3]); assert r != s; open(sys.argv[2],"w").write(r)' "$FX/$2" "$f" "$3"; then nok "$l: the change did not apply"; return; fi
  run "$f"
  if [ "$RC" = 2 ] && [ -z "$ROWS" ] && grep -qE '^could-not-look line [0-9]+: ' <<<"$OUT"; then ok "$l"; else nok "$l: exit $RC, rows '$ROWS': $(head -c 300 <<<"$OUT" | tr '\n' ' ')"; fi
}
# waits <label> <waiting|not-waiting> <fixture> <python expression or empty>: the one function the hooks call
waits() {
  local l="$1" want="$2" f="$T/w$n.md"
  if [ -n "$4" ]; then python3 -I -c 'import sys; s=open(sys.argv[1]).read(); r=eval(sys.argv[3]); assert r != s; open(sys.argv[2],"w").write(r)' "$FX/$3" "$f" "$4" || { nok "$l: the change did not apply"; return; }; else cp "$FX/$3" "$f"; fi
  OUT="$(bash "$CHECK" "$f" --waiting 2>&1)"; RC=$?
  [ "$RC" = 0 ] && [ "$OUT" = "$want" ] && ok "$l" || nok "$l: exit $RC: $OUT"
}
[ -f "$CHECK" ] && ok "the check exists" || nok "the check does not exist: $CHECK"
good "the clear example: no question, one assumed line with its citation" "$FX/clear.md"
good "the middling example: five questions, three assumed lines" "$FX/middling.md"
good "the greenfield example: five questions in round 1, two in round 2, twelve assumed lines" "$FX/greenfield.md"
good "the limits: open, queued, replaced, relayed, correction, building, found, an earlier pass" "$FX/limits.md"
good "an empty list with its reason" "$FX/none.md"
good "a pass-only Clarifications section, no round, answers in the earlier shape" "$FX/passonly.md"
good "a draft while its first round waits: five questions, seven impact-3 lines, two of them queued" "$FX/waiting.md"
good "a draft under a limit of two, the impact-3 lines past it assumed" "$FX/capped.md"
r='s.replace'

Q4='[download / output content, D4]'
# C1: the list's forms
bad C1 "no decision list" clear.md "$r('## Contract decisions','## Decisions')"
bad C1 "a line with no id" clear.md "$r('| D3 |','|  |')"
bad C1 "a line with no impact" clear.md "$r('| 1 | assumed','|  | assumed')"
bad C1 "a sixth source" clear.md "$r('assumed (pointer): cli.py:12','usual: cli.py:12')"
bad C1 "an empty list with no reason" none.md "$r('No contract decision: an internal refactor, nothing a user or program can observe.','')"
bad C1 "an open line of impact 1, in a draft" greenfield.md "$r('| 1 | assumed (none): my choice |','| 1 | open (queued, none) |',1)"
bad C1 "an open line of impact 2 in a spec that is not a draft" limits.md "$r('**Status:** Draft','**Status:** Review').replace('| 3 | open: Q2 (none) |','| 3 | asked Q2: \"either\" |').replace('| 3 | open (queued, none) |','| 3 | assumed (none): my choice |')"
# C2
bad C2 "asked with no quotation" middling.md "$r('asked Q1: \"option a\" (option a: the first)','asked Q1: option a')"
bad C2 "delegated with no quotation" limits.md "$r('delegated Q3: \"you decide\"','delegated Q3:')"
bad C2 "asked with no such Q entry" middling.md "$r('asked Q2:','asked Q9:')"
bad C2 "asked naming a Q entry of another decision" middling.md "$r('asked Q2:','asked Q3:')"
bad C2 "asked with neither a Q nor a correction date" limits.md "$r('asked, correction 2026-01-11: \"use days\"','asked: \"use days\"')"
# C3
bad C3 "a question naming no decision" middling.md "$r('$Q4','[download / output content]').replace('asked Q4: \"option a\" (option a: the first)','assumed (none): my choice')"
bad C3 "a question naming a decision that is not listed" middling.md "$r('$Q4','[download / output content, D40]').replace('asked Q4: \"option a\" (option a: the first)','assumed (none): my choice')"
bad C3 "one question naming two decisions" middling.md "$r('$Q4','[download / output content, D4, D7]')"
bad C3 "a decision asked twice with no follow-up" limits.md "$r('[hold 2 / limit, D2, follow-up to Q2]','[hold 2 / limit, D2]')"
# C4
bad C4 "two question marks" middling.md "$r('Which role may download?','Which role may download? And when?')"
bad C4 "no question mark" middling.md "$r('Which role may download?','Which role may download.')"
bad C4 "accept all of the above" middling.md "$r('Which role may download?','Accept all of the above?')"
bad C4 "use these defaults" middling.md "$r('Which role may download?','Shall I use these defaults?')"
bad C4 "go with the above" middling.md "$r('Which role may download?','Go with the above?')"
okay "a question about accepting all of a thing is not an offer" middling.md "$r('Which role may download?','Should the filter accept all dates?')"
# C5
badm 'outside round 2' C5 "a follow-up in round 1" limits.md "$r('Shown: D15','- Q17 [hold 1 / limit, D1, follow-up to Q1]: Which holds?\n  A: \"x\"\nShown: D15')"
bad C5 "a follow-up to a later question" limits.md "$r('follow-up to Q1]','follow-up to Q14]')"
bad C5 "a follow-up on another decision" limits.md "$r('follow-up to Q1]','follow-up to Q3]')"
bad C5 "a question outside any round" middling.md "$r('### Round 1 (2026-01-10)\n','').replace('Shown: D6, D7, D8\n','')"
# C7
bad C7 "a reused decision id" clear.md "$r('| D3 |','| D2 |')"
bad C7 "a reused question id" limits.md "$r('- Q16 [hold 1 /','- Q15 [hold 1 /')"
bad C7 "replaced by a line that is not there" limits.md "$r('(replaced by D13)','(replaced by D99)')"
# C8
bad C8 "an open impact-3 line in a spec that is not a draft" limits.md "$r('**Status:** Draft','**Status:** Approved').replace('| 2 | open: Q6 (none) |','| 2 | assumed (none): my choice |')"
bad C8 "Assumed with no mode" clear.md "$r('**Status:** Approved','**Status:** Assumed')"
bad C8 "Assumed in strict" clear.md "$r('**Status:** Approved','**Status:** ASSUMED')" --mode strict
okay "Assumed with the mode autonomous" clear.md "$r('**Status:** Approved','**Status:** Assumed')" --mode autonomous
okay "an open impact-3 line that was replaced does not hold the status" limits.md "$r('**Status:** Draft','**Status:** Approved').replace('| 3 | asked Q1: \"either\" |','| 3 | open: Q1 (none) |').replace('| 2 | open: Q6 (none) |','| 2 | assumed (none): my choice |').replace('| 3 | open: Q2 (none) |','| 3 | asked Q2: \"either\" |').replace('| 3 | open (queued, none) |','| 3 | assumed (none): my choice |')"
# forms that must not slip past the check
bad C1 "a row whose id is a dash" clear.md "$r('\n\n## Behaviour','\n| - | x / name | Delete all records | 3 | guessed |\n\n## Behaviour')"
bad C1 "a row with no leading pipe" clear.md "$r('\n\n## Behaviour','\nD9 | x / name | Delete all | 3 | assumed (none): x |\n\n## Behaviour')"
bad C1 "six cells" clear.md "$r('| 1 | assumed','| 1 | x | assumed')"
bad C1 "impact 4" clear.md "$r('| 1 | assumed','| 4 | assumed')"
bad C1 "an assumed source with no basis" clear.md "$r('assumed (pointer): cli.py:12 \"help lists the main name first\"','assumed (pointer):')"
bad C1 "an empty reason" none.md "$r('an internal refactor, nothing a user or program can observe.','')"
bad C2 "a request source with no quotation" clear.md "$r('request: \"keep','request: keep')"
bad C2 "a correction with no date" limits.md "$r('asked, correction 2026-01-11: \"use days\"','asked, correction soon: \"use days\"')"
bad C2 "a correction with no quotation" limits.md "$r('asked, correction 2026-01-11: \"use days\"','asked, correction 2026-01-11: use days')"
bad C2 "a quotation never closed" limits.md "$r('delegated Q3: \"you decide\"','delegated Q3: \"you decide')"
bad C2 "a blank quotation" limits.md "$r('delegated Q3: \"you decide\"','delegated Q3: \" \"')"
bad C2 "open naming a question that is not there" limits.md "$r('| 3 | open: Q2 (none) |','| 3 | open: Q99 (none) |')"
for form in '- **Q4** [' '* Q4 [' '1. Q4 [' '  - Q4 [' '### Q4 ['; do
  bad C3 "a question written as '$form'" middling.md "$r('- Q4 [','$form').replace('asked Q4: \"option a\" (option a: the first)','assumed (none): my choice')"
done
bad C3 "a clarifications heading in another form" middling.md "$r('## Clarifications','## Clarifications (round 1)').replace('| asked Q','| request: \"was Q').replace('| assumed (none): my choice |','| request: \"my choice\" |')"
bad C4 "a second sentence on an unindented line" middling.md "$r('Which role may download?','Which role may download?\nAnd where is it stored?')"
bad C4 "a second question after a blank line" middling.md "$r('Which role may download?','Which role may download?\n\n  And when?')"
bad C4 "a second question on a wrapped line" middling.md "$r('Which role may download?','Which role may download?\n  And when?')"
for offer in 'Accept all?' 'Go with these?' 'Go with all of them?' 'Accept all the recommendations?' 'Take these assumptions?' 'Accept all of them?'; do
  bad C4 "offer: $offer" middling.md "$r('Which role may download?','$offer')"
done
okay "a quoted question as the reply" middling.md "s.replace('  A: \"option a\"','  A: \"weekly?\"\n  or daily?',1)"
bad C5 "a third round of its own" greenfield.md "$r('\n## Behaviour','\n### Round 3 (2026-01-12)\nShown: none\n\n## Behaviour')"
bad C5 "an untagged question under Later" middling.md "$r('\n\n## Clarifications','\n| D90 | later / name | x | 3 | assumed (none): y |\n\n## Clarifications').replace('\n## Behaviour','\n### Later (2026-01-11)\n- Q20 [later / name, D90]: Which holds?\n  A: \"a\"\n\n## Behaviour')"
bad C5 "a fourth question found while building" middling.md "$r('\n\n## Clarifications','\n'+''.join('| D%d | later %d / name | x%d | 3 | assumed (none): y |\n' % (i,i,i) for i in range(90,94))+'\n## Clarifications').replace('\n## Behaviour','\n### Later (2026-01-11)\n'+''.join('- Q%d [later %d / name, D%d, building]: Which holds?\n  A: \"a\"\n' % (i,i,i) for i in range(90,94))+'\n## Behaviour')"
bad C5 "an earlier-pass heading after a round" middling.md "$r('\n## Behaviour','\n### Pass 2\n- Q20 [x]: One? Two?\n\n## Behaviour')"
okay "an earlier pass holds old question lines" limits.md "$r('- an answer kept in the earlier shape?','- Q1 [scope]: Old one? Or two?')"
bad C7 "replaced by itself" limits.md "$r('(replaced by D13)','(replaced by D%s)' % s.split('(replaced by D13)')[0].rsplit('| D',1)[1].split(' ')[0])"
bad C7 "two lines replacing each other" clear.md "$r('\n\n## Behaviour','\n| D8 | a / name | a (replaced by D9) | 3 | assumed (none): x |\n| D9 | b / name | b (replaced by D8) | 3 | assumed (none): x |\n\n## Behaviour')"
okay "a good list quoted in a code fence" clear.md "$r('## Behaviour','## Behaviour\n\n'+chr(96)*4+'\n'+chr(96)*3+'\n## Contract decisions\n| x | bad |\n'+chr(96)*3+'\n'+chr(96)*4)"
bad C8 "Assumed in learn" clear.md "$r('**Status:** Approved','**Status:** Assumed')" --mode learn
run "$FX/clear.md" "$FX/none.md"; [ "$RC" = 2 ] && ok "two specs named: exit 2" || nok "two specs named: exit $RC"
run "$FX/clear.md" --bogus; [ "$RC" = 2 ] && ok "an unknown option: exit 2" || nok "an unknown option: exit $RC"
{ cat "$FX/clear.md"; printf '```\n| D1 | x | 9 | no |\n'; } > "$T/open.md"; run "$T/open.md"; [ "$RC" = 2 ] && ok "an unclosed fence: could-not-look" || nok "an unclosed fence: exit $RC"
cp "$FX/clear.md" "$T/v=2.md"; OUT="$(cd "$T" && timeout 10 bash "$CHECK" v=2.md --root "$FX/repo" </dev/null 2>&1)"; RC=$?; [ "$RC$OUT" = 0 ] && ok "a file name with an equals sign is read" || nok "a file name with an equals sign: exit $RC: $OUT"
sed 's/| 1 | assumed/| 9 | assumed/' "$FX/clear.md" > "$T/line.md"; want="$(grep -n '| 9 | assumed' "$T/line.md" | cut -d: -f1)"; run "$T/line.md"; grep -q "^C1 line $want: " <<<"$OUT" && ok "the finding names the line" || nok "the finding does not name line $want: $OUT"
# new sources
okay "delegated by the request" clear.md "$r('assumed (pointer): cli.py:12 \"help lists the main name first\"','delegated, request: \"you pick\"')"
okay "delegated on a date" clear.md "$r('assumed (pointer): cli.py:12 \"help lists the main name first\"','delegated, 2026-01-11: \"D3: up to you\"')"
bad C2 "delegated with neither a question, the request nor a date" clear.md "$r('assumed (pointer): cli.py:12 \"help lists the main name first\"','delegated, later: \"up to you\"')"
okay "an answer from an earlier pass" limits.md "$r('assumed (none): my choice','asked, earlier pass: \"weekly\"')"
bad C2 "an earlier pass where there is none" middling.md "$r('asked Q4: \"option a\" (option a: the first)','asked, earlier pass: \"a\"')"
# re-asks
okay "a lost reply asked again as a follow-up" limits.md "$r('follow-up to Q2]: Which of the two holds?','follow-up to Q2]: Which way does the hold go?')"
okay "a Later question on a decision already asked" middling.md "$r('\n## Behaviour','\n### Later (2026-01-11)\n- Q20 [download / output content, D4, correction]: Which columns now?\n  A: \"a\"\n\n## Behaviour')"
# what was sent, and what was shown
bad C3 "a round with no Shown line" middling.md "$r('Shown: D6, D7, D8\n','')"
bad C3 "a Shown line naming no listed decision" middling.md "$r('Shown: D6, D7, D8','Shown: D70')"
okay "a notice with no question" clear.md "$r('\n## Behaviour','\n## Clarifications\n### Notice (2026-01-10)\nShown: D3\n\n## Behaviour')"
bad C3 "a notice with no Shown line" clear.md "$r('\n## Behaviour','\n## Clarifications\n### Notice (2026-01-10)\n\n## Behaviour')"
bad C3 "a question in a notice" middling.md "$r('\n## Behaviour','\n### Notice (2026-01-11)\n- Q20 [download / output content, D4, correction]: Which?\nShown: none\n\n## Behaviour')"
okay "stored why and option lines, which may name a question" middling.md "$r('Which role may download?\n','Which role may download?\n   Why: it follows Q2? yes\n')"
okay "options on lines of their own" middling.md "$r('Which role may download?\n','Which role may download?\n   a) as in Q1? (recommended: x)\n      or as before?\n   b) the second\n')"
# lines that must not be skipped
bad C1 "a header-shaped row below the header" clear.md "$r('\n\n## Behaviour','\n| # | x / name | Delete all | 3 | assumed (none): x |\n\n## Behaviour')"
bad C1 "a bullet in the decision list" clear.md "$r('\n\n## Behaviour','\n- D9 delete all, open\n\n## Behaviour')"
bad C3 "a bullet that is not a question" middling.md "$r('### Round 1 (2026-01-10)\n','### Round 1 (2026-01-10)\n* which colour\n')"
bad C3 "a line that names a question outside any form" middling.md "$r('### Round 1 (2026-01-10)\n','### Round 1 (2026-01-10)\nQ7 [download / name, D8] which name\n')"
bad C7 "replaced by, without parentheses" clear.md "$r(' | 1 | assumed',' replaced by D9 | 1 | assumed')"
bad C8 "a Status line past the thirtieth line is not the header" limits.md "$r('**Status:** Draft\n','').replace('| 2 | open: Q6 (none) |','| 2 | assumed (none): x |').replace('## Behaviour','**Status:** Draft\n\n## Behaviour')"
# stored lines do not shelter questions, and nothing in the two sections is skipped
for hidden in '   - Q20 [output, 2x2, D4]: hidden?' '   1. Q20 [output, 2x2, D4]: hidden?' '   Q20 [output, 2x2, D4]: hidden?' '   * a hidden bullet'; do
  bad C3 "after an option line: '$hidden'" middling.md "$r('Which role may download?\n','Which role may download?\n   Why: x\n$hidden\n')"
done
bad C3 "a stray line naming a question, with no question mark" middling.md "$r('### Round 1 (2026-01-10)\n','### Round 1 (2026-01-10)\nsee Q7 about colour\n')"
bad C3 "a question inside a code fence under Clarifications" middling.md "$r('### Round 1 (2026-01-10)\n','### Round 1 (2026-01-10)\n'+chr(96)*3+'\n- Q20 [download / name, D4]: hidden?\n'+chr(96)*3+'\n')"
bad C1 "prose in the decision list" clear.md "$r('\n\n## Behaviour','\nD6: delete rows, impact 3, open\n\n## Behaviour')"
bad C5 "round 2 twice" greenfield.md "$r('\n## Behaviour','\n### Round 2 (2026-01-12)\nShown: none\n\n## Behaviour')"
bad C5 "round 1 twice" middling.md "$r('\n## Behaviour','\n### Round 1 (2026-01-11)\nShown: none\n\n## Behaviour')"
# a fence hides nothing in the decision list, and a rule between sections is not a line of it
for hidden in 'D6: delete rows, impact 3, open' '| D6 | delete rows | 3 | open |'; do
  bad C1 "fenced in the decision list: '$hidden'" clear.md "$r('\n\n## Behaviour','\n'+chr(96)*3+'\n$hidden\n'+chr(96)*3+'\n\n## Behaviour')"
done
okay "rules between the sections" middling.md "$r('\n## Clarifications','---\n\n## Clarifications').replace('\n## Behaviour','\n---\n\n## Behaviour')"
# any fence in either section, wherever it starts on the line
bad C1 "an indented fence in the decision list" clear.md "$r('\n\n## Behaviour','\n  '+chr(96)*3+'\n\n## Behaviour')"
bad C1 "an empty fence in the decision list" clear.md "$r('\n\n## Behaviour','\n'+chr(96)*3+'\n'+chr(96)*3+'\n\n## Behaviour')"
bad C3 "any fence under Clarifications" middling.md "$r('\n## Behaviour','\n'+chr(96)*3+'\nQ20 (D4): which colour?\n'+chr(96)*3+'\n\n## Behaviour')"
bad C3 "an indented fence under a question's options" middling.md "$r('Which role may download?\n','Which role may download?\n   Why: x\n   '+chr(96)*3+'\n')"
# a question written on a stored line
for hidden in 'a) Q20 [output, 2x2, D4]: hidden?' 'Why: Q20 [output, 2x2, D4]: hidden?' '> Q20 [output, 2x2, D4]: hidden?' '### Q20 [output, 2x2, D4]: hidden?' '(Q20 [output, 2x2, D4]: hidden?)' '*Q20 [output, 2x2, D4]: hidden?*' 'a) Q20 (D4): hidden?' 'Q20: hidden?' 'b) Q20: hidden?'; do
  bad C3 "on a stored line: '$hidden'" middling.md "$r('Which role may download?\n','Which role may download?\n   Why: x\n   $hidden\n')"
done
bad C3 "on the first stored line" middling.md "$r('Which role may download?\n','Which role may download?\n   a) Q20 [output, 2x2, D4]: hidden?\n')"
okay "a reason that mentions a question mid-sentence" middling.md "$r('Which role may download?\n','Which role may download?\n   Why: it follows Q2 (above) and Q3: the order\n      as Q2 [there] did\n')"
bad C4 "an option letter past d is read as question text" middling.md "$r('Which role may download?\n','Which role may download?\n   e) and when?\n')"
okay "a bulleted line inside a reply that follows options" middling.md "s.replace('   a) the first (recommended: as the order export)  b) the second\n  A: \"option a\"\n','   a) the first (recommended: as the order export)  b) the second\n  A: \"option a\"\n     - and a note\n',1)"
# a plain rule is allowed and hides nothing after it
bad C1 "a bad row after a rule in the decision list" clear.md "$r('\n\n## Behaviour','\n\n---\nD9 | delete rows | 3 | open |\n\n## Behaviour')"
bad C1 "a line that is more than a rule" middling.md "$r('\n## Clarifications','--- and the rest\n\n## Clarifications')"
# an earlier pass is kept as it is, its fences too, but a fence there may not swallow a round or the next section
P='- an answer kept in the earlier shape?'
for f in 'chr(96)*3' '"~~~"'; do
  okay "a fence in an earlier pass ($f)" limits.md "s.replace('$P','$P\n'+$f+'\nx\n'+$f)"
  okay "an indented fence in an earlier pass ($f)" limits.md "s.replace('$P','$P\n  '+$f+'\n  x\n  '+$f)"
  bad C3 "a fence in an earlier pass that swallows a round ($f)" limits.md "s.replace('$P','$P\n'+$f+'\n### Round 9 (2025-12-01)\n'+$f)"
  bad C3 "a fence in an earlier pass that swallows a section heading ($f)" limits.md "s.replace('$P','$P\n'+$f+'\n## Behaviour\n'+$f)"
  for h in '### Round' '###  Round 9' '### Later (2025-12-01)' '###\tLater' '### Notice (2025-12-01)' '### Notice\t(2025-12-01)' '##\tBehaviour'; do
    bad C3 "a fence in an earlier pass that swallows '$h' ($f)" limits.md "s.replace('$P','$P\n'+$f+'\n$h\n'+$f)"
  done
  okay "a later section's fence holding a heading, after a pass as the last group ($f)" clear.md "$r('\n## Behaviour','\n## Clarifications\n### Pass 1\n$P\n\n## Notes\n'+$f+'\n## x\n'+$f+'\n\n## Behaviour')"
done
bad C1 "a tilde fence in the decision list" clear.md "$r('\n\n## Behaviour','\n~~~\n| D6 | delete rows | 3 | open |\n~~~\n\n## Behaviour')"
bad C3 "a tilde fence under Clarifications" middling.md "$r('\n## Behaviour','\n~~~\nx\n~~~\n\n## Behaviour')"
# could not look
run "$T/absent.md"; [ "$RC" = 2 ] && ok "an unreadable spec: exit 2, could-not-look" || nok "an unreadable spec: exit $RC"
run; [ "$RC" = 2 ] && ok "no spec named: exit 2" || nok "no spec named: exit $RC"
# the limit line, as the check already reads it (its queue and cap rules are not here)
bad C9 "a Limit line with no number" waiting.md 's.replace("## Clarifications\n", "## Clarifications\nLimit: fourteen, \"up to fourteen\"\n")'
bad C9 "a Limit line without the quoted words" waiting.md 's.replace("## Clarifications\n", "## Clarifications\nLimit: 14\n")'
okay "a Limit line in its form" waiting.md 's.replace("## Clarifications\n", "## Clarifications\nLimit: 14, \"up to fourteen\"\n")'
# ---- slice 2: the decision list's new forms ----
CL3='assumed (pointer): cli.py:12 "help lists the main name first"'
good "a citation whose quoted text holds an escaped pipe and escaped quotes" "$FX/cite-escapes.md"
# C1: the Where cell, the class, the open forms
badm 'five cells' C1 "a line with four cells, no Where" clear.md "$r('| D3 | exporter / output content |','| D3 |')"
badm 'Where cell' C1 "a Where cell with no facet" clear.md "$r('| D2 | exporter / compatibility |','| D2 | exporter |')"
badm 'Where cell' C1 "an empty Where cell" clear.md "$r('| D2 | exporter / compatibility |','| D2 |  |')"
badm 'Where cell' C1 "a surface holding a comma" clear.md "$r('exporter / compatibility','a, b / compatibility')"
badm 'Where cell' C1 "a surface holding a bracket" clear.md "$r('exporter / compatibility','a] / compatibility')"
badm 'Where cell' C1 "a Where cell with an empty surface" clear.md "$r('exporter / compatibility',' / compatibility')"
okay "a surface that is a route" clear.md "$r('exporter / name','/export / name')"
okay "a surface holding a slash" clear.md "$r('exporter / name','a/b / name')"
badm 'needs a class and a basis' C1 "an assumed line with no class" clear.md "$r('$CL3','assumed: help')"
badm 'needs a class and a basis' C1 "an assumed line with a class that is neither pointer nor none" clear.md "$r('$CL3','assumed (stated): help')"
badm 'needs a class and a basis' C1 "an assumed line in the old score form" clear.md "$r('$CL3','assumed (1x1): help')"
badm 'needs its class' C1 "an open line with no class" limits.md "$r('| 3 | open: Q2 (none) |','| 3 | open: Q2 |')"
badm 'needs its class' C1 "an open line with another class" limits.md "$r('| 3 | open: Q2 (none) |','| 3 | open: Q2 (maybe) |')"
badm 'needs its class' C1 "a queued open line with no class" waiting.md "$r('| 3 | open (queued, none) |','| 3 | open (queued) |')"
badm 'needs its class' C1 "a queued open line with another class" waiting.md "$r('| 3 | open (queued, none) |','| 3 | open (queued, maybe) |')"
badm 'needs its class' C1 "an open line in the old score form" waiting.md "$r('| 3 | open (queued, none) |','| 3 | open (3x2) |')"
badm 'needs its class' C1 "an open none line with words after it" limits.md "$r('| 3 | open: Q2 (none) |','| 3 | open: Q2 (none): a place |')"
badm 'impact 1' C1 "an open line of impact 1 that is queued" waiting.md "$r('| 3 | open (queued, none) |','| 1 | open (queued, none) |',1).replace('D6 (3, all, none), ','')"
# C2: the open forms and their Q entries
badm 'no such question' C2 "an open line on a question that is not there" limits.md "$r('| 3 | open: Q2 (none) |','| 3 | open: Q99 (none) |')"
badm 'does not ask about it' C2 "an open line on a question about another line" limits.md "$r('| 3 | open: Q2 (none) |','| 3 | open: Q3 (none) |')"
badm 'no such question' C2 "an open pointer line on a question that is not there" limits.md "$r('| 3 | open: Q2 (none) |','| 3 | open: Q99 (pointer): holds/list.py:12 \"the branch is shown in the list\" |').replace('D2 (3, one, none)','D2 (3, one, pointer)')"
okay "a queued open line needs no Q entry" waiting.md "$r('| 3 | open (queued, none) |','| 3 | open (queued, pointer): exports/orders.py:40 \"MAX_ROWS = 10000\" |',1).replace('D6 (3, all, none), D7 (3, all, none)','D7 (3, all, none), D6 (3, all, pointer)')"
# C3: the headings, the Q bracket, the A: forms
badm 'heading not in the form' C3 "a round heading with no date" middling.md "$r('### Round 1 (2026-01-10)','### Round 1')"
badm 'heading not in the form' C3 "a Later heading with no date" limits.md "$r('### Later (2026-01-11)','### Later')"
badm 'heading not in the form' C3 "a Notice heading with no date" clear.md "$r('\n## Behaviour','\n## Clarifications\n### Notice\nShown: D3\n\n## Behaviour')"
badm 'heading not in the form' C3 "a Clarifications heading of no known kind" middling.md "$r('\n## Behaviour','\n### Summary\nnothing more\n\n## Behaviour')"
badm 'bracket' C3 "a question with no surface and facet" middling.md "$r('$Q4','[D4]')"
badm 'bracket' C3 "a pair with no slash" middling.md "$r('$Q4','[download output content, D4]')"
badm 'bracket' C3 "the old score in the bracket" middling.md "$r('$Q4','[download / output content, 2x2, D4]')"
badm 'bracket' C3 "the pair after the decision" middling.md "$r('$Q4','[D4, download / output content]')"
for a in 'skipped' '(maybe)' '(none) later' '"never closed' '""' '(correction soon): "x"' '(delegated)' '(delegated): you decide' '(reply did not settle it)' '(none): "x"'; do
  badm 'A:' C3 "an A: line in no fixed form: '$a'" middling.md "s.replace('  A: \"option a\"','  A: $a',1)"
done
for a in '(none)' '(reply did not settle it): "yes"' '(correction 2026-01-11): "use days"' '(delegated): "you decide"' '"a reply, and a quote \" in it"'; do
  okay "an A: line in a fixed form: $a" middling.md "s.replace('  A: \"option a\"','  A: $a',1)"
done
# waiting: the one function the hooks call
waits "a draft whose first round has Q entries with no A: line waits" waiting waiting.md ""
waits "a draft under a limit with its round unanswered waits" waiting capped.md ""
waits "every round answered: not waiting" not-waiting greenfield.md ""
waits "round 1 answered and round 2 written, unanswered: waiting" waiting greenfield.md "$r('- Q7 [plant / lifetime, D7]: What does removing a plant do?\n  A: \"a\"\n','- Q7 [plant / lifetime, D7]: What does removing a plant do?\n')"
waits "a round whose Q has A: (none): not waiting" not-waiting greenfield.md "s.replace('- Q7 [plant / lifetime, D7]: What does removing a plant do?\n  A: \"a\"\n','- Q7 [plant / lifetime, D7]: What does removing a plant do?\n  A: (none)\n')"
waits "a Status that is not Draft: not waiting" not-waiting greenfield.md "$r('**Status:** Draft','**Status:** Review').replace('- Q7 [plant / lifetime, D7]: What does removing a plant do?\n  A: \"a\"\n','- Q7 [plant / lifetime, D7]: What does removing a plant do?\n')"
waits "no Clarifications: not waiting" not-waiting clear.md ""
waits "a pass-only section: not waiting" not-waiting passonly.md ""
waits "an earlier round unanswered, the last round answered: not waiting" not-waiting greenfield.md "$r('- Q1 [command / name, D1]: What is the command called?\n  A: \"a\"\n','- Q1 [command / name, D1]: What is the command called?\n')"
waits "a Later question with no A: line: not waiting" not-waiting greenfield.md "$r('\n## Behaviour','\n### Later (2026-01-11)\n- Q20 [command / name, D1, correction]: Which now?\n\n## Behaviour')"
# C6: a pointer is never known
badm 'while a round waits' C6 "an impact-3 line assumed (pointer) while a round waits" waiting.md "$r('| 3 | open (queued, none) |','| 3 | assumed (pointer): exports/orders.py:40 \"MAX_ROWS = 10000\" |',1).replace('D6 (3, all, none), D7 (3, all, none)','D7 (3, all, none), D6 (3, all, pointer)')"
badm 'while a round waits' C6 "an impact-3 line assumed (none) while a round waits" waiting.md "$r('| 3 | open (queued, none) |','| 3 | assumed (none): my choice |',1)"
okay "an impact-3 line out of scope while a round waits" whichpart.md "$r('assumed (pointer): out of scope','assumed (none): out of scope')"
okay "an impact-2 line assumed (pointer) while a round waits" waiting.md "$r('| 2 | assumed (none): my choice |','| 2 | assumed (pointer): exports/orders.py:40 \"MAX_ROWS = 10000\" |',1).replace('D8 (2, some, none), ','')"
badr C6,C9 'while a round waits' "the limited draft with its Limit line gone" capped.md 's.replace("Limit: 2, \"no more than a couple, why more?\"\n", "")'
okay "an impact-3 line assumed once every Q has its A: line" waiting.md "__import__('re').sub(r'(?m)^(- Q\\d+ .*\\n)', r'\\1  A: \"a\"\\n', s).replace('| 3 | open (queued, none) |','| 3 | assumed (none): my choice |',1)"
A7='| D7 | plant / lifetime | Handling of removing a plant | 3 | asked Q7: "a" (option a: the first) |'
B7='| D7 | plant / lifetime | Handling of removing a plant | 3 | assumed (none): my choice |'
Q7='- Q7 [plant / lifetime, D7]: What does removing a plant do?\n'
badm 'while a round waits' C6 "round 1 answered, round 2 written and unanswered" greenfield.md "$r('$A7','$B7').replace('$Q7  A: \"a\"\n','$Q7')"
okay "the same list once round 2 is answered" greenfield.md "$r('$A7','$B7')"
okay "an impact-3 line assumed in a spec that is not a draft" middling.md "$r('| 3 | asked Q1: \"option a\" (option a: the first) |','| 3 | assumed (pointer): exports/orders.py:40 \"MAX_ROWS = 10000\" |').replace('D1 (3, all, none)','D1 (3, all, pointer)')"
# C6: the citation
badm 'not at' C6 "an assumed pointer whose quoted text is not at its line" clear.md "$r('\"help lists the main name first\"','\"help lists the second name first\"')"
badm 'not at' C6 "an assumed pointer whose text is at another line" clear.md "$r('cli.py:12','cli.py:11')"
badm 'not at' C6 "a found line whose quoted text is not at its line" limits.md "$r('\"the branch is shown in the list\"','\"the branch is hidden\"')"
badm 'path:line' C6 "a found line with no quoted text" limits.md "$r('found: holds/list.py:12 \"the branch is shown in the list\"','found: holds/list.py:12')"
badm 'path:line' C6 "a found line with no line number" limits.md "$r('holds/list.py:12','holds/list.py')"
badm 'path:line' C6 "a found line with an empty quotation" limits.md "$r('\"the branch is shown in the list\"','\" \"')"
badm 'path:line' C6 "a found line with a quotation never closed" limits.md "$r('list\"','list')"
badm 'not at' C6 "a line number past the end of the file" clear.md "$r('cli.py:12','cli.py:99')"
badm 'path:line' C6 "an absolute path" clear.md "$r('cli.py:12','/etc/hostname:1')"
badm 'path:line' C6 "a path that leaves the repo" clear.md "$r('cli.py:12','../repo/cli.py:12')"
okay "the quoted text is a substring of the line" clear.md "$r('\"help lists the main name first\"','\"main name\"')"
badm 'path:line' C6 "an open pointer line with no citation" limits.md "$r('| 3 | open: Q2 (none) |','| 3 | open: Q2 (pointer) |').replace('D2 (3, one, none)','D2 (3, one, pointer)')"
badm 'not at' C6 "an open pointer line with a wrong citation" limits.md "$r('| 3 | open: Q2 (none) |','| 3 | open: Q2 (pointer): holds/list.py:12 \"the branch is hidden\" |').replace('D2 (3, one, none)','D2 (3, one, pointer)')"
okay "an open pointer line with its citation" limits.md "$r('| 3 | open: Q2 (none) |','| 3 | open: Q2 (pointer): holds/list.py:12 \"the branch is shown in the list\" |').replace('D2 (3, one, none)','D2 (3, one, pointer)')"
badm 'path:line' C6 "a queued pointer line with no citation" waiting.md "$r('| 3 | open (queued, none) |','| 3 | open (queued, pointer) |').replace('D6 (3, all, none), D7 (3, all, none)','D6 (3, all, pointer), D7 (3, all, pointer)')"
badm 'not at' C6 "a queued pointer line with a wrong citation" waiting.md "$r('| 3 | open (queued, none) |','| 3 | open (queued, pointer): holds/list.py:13 \"the branch is shown in the list\" |').replace('D6 (3, all, none), D7 (3, all, none)','D6 (3, all, pointer), D7 (3, all, pointer)')"
okay "a queued pointer line with its citation" waiting.md "$r('| 3 | open (queued, none) |','| 3 | open (queued, pointer): holds/list.py:12 \"the branch is shown in the list\" |').replace('D6 (3, all, none), D7 (3, all, none)','D6 (3, all, pointer), D7 (3, all, pointer)')"
okay "assumed (pointer) in the fixed form: earlier reply not in view" middling.md "$r('| 3 | asked Q1: \"option a\" (option a: the first) |','| 3 | assumed (pointer): earlier reply not in view |').replace('D1 (3, all, none)','D1 (3, all, pointer)')"
cnl "a cited file that does not exist" clear.md "$r('cli.py:12','gone.py:12')"
cnl "a found line citing a file that does not exist" limits.md "$r('holds/list.py:12','holds/gone.py:12')"
cnl "a cited directory" clear.md "$r('cli.py:12','exports:1')"
# a missing file is not a pass, and does not hide a finding elsewhere
python3 -I -c 'import sys; s=open(sys.argv[1]).read().replace("cli.py:12","gone.py:12").replace("| D1 | exporter / name |","| D1 | exporter / colour |"); open(sys.argv[2],"w").write(s)' "$FX/clear.md" "$T/both.md"
run "$T/both.md"; { [ "$RC" = 1 ] && [ "$ROWS" = C10 ] && grep -qE '^could-not-look line [0-9]+: ' <<<"$OUT"; } && ok "a missing file beside a finding: exit 1, both said" || nok "a missing file beside a finding: exit $RC: $OUT"
# where the repo root is
mkdir -p "$T/r" && cp -R "$FX/repo/." "$T/r/"
cp "$FX/clear.md" "$T/s.md"; OUT="$(cd "$T/r" && bash "$CHECK" "$T/s.md" 2>&1)"; RC=$?; [ "$RC$OUT" = 0 ] && ok "with no --root and no git repo, the working directory is the root" || nok "no --root, no git: exit $RC: $OUT"
if command -v git >/dev/null 2>&1; then
  mkdir -p "$T/g/docs" && cp -R "$FX/repo/." "$T/g/" && cp "$FX/clear.md" "$T/g/docs/s.md" && git -C "$T/g" init -q 2>/dev/null
  OUT="$(cd / && bash "$CHECK" "$T/g/docs/s.md" 2>&1)"; RC=$?; [ "$RC$OUT" = 0 ] && ok "with no --root, the root is the top of the spec's git repo" || nok "no --root, in git: exit $RC: $OUT"
fi
# C10: the unit
badm 'two facets' C10 "a Where cell holding two facets" clear.md "$r('exporter / compatibility','exporter / name, arguments')"
badm 'closed list' C10 "a facet outside the list" clear.md "$r('exporter / compatibility','exporter / colour')"
badm 'same surface and facet' C10 "two live lines with one surface and facet" clear.md "$r('exporter / compatibility','exporter / name')"
badm 'pair' C10 "a question whose surface differs from its line's" middling.md "$r('[download / output format, D1]','[upload / output format, D1]')"
badm 'pair' C10 "a question whose facet differs from its line's" middling.md "$r('[download / output format, D1]','[download / output content, D1]')"
badm 'pair' C10 "a question whose pair is in the other order" middling.md "$r('[download / output format, D1]','[output format / download, D1]')"
# F2: a line settled as 3.8 and 3.9 say passes while round 2 waits; any other basis is still reported
good "round 2 waits; round-1 impact-3 lines: reply did not settle it, and earlier reply not in view" "$FX/round2-waiting.md"
waits "that draft waits" waiting round2-waiting.md ""
badm 'while a round waits' C6 "round 2 waits; an impact-3 line assumed (none) with another basis" round2-waiting.md "$r('assumed (none): earlier reply not in view','assumed (none): my choice')"
badm 'while a round waits' C6 "round 2 waits; an impact-3 line assumed (pointer) with another basis" round2-waiting.md "$r('| D7 | plant / lifetime | Decision on item 7 | 3 | asked Q7: \"a\" (option a: the first) |','| D7 | plant / lifetime | Decision on item 7 | 3 | assumed (pointer): exports/orders.py:40 \"MAX_ROWS = 10000\" |').replace('D7 (3, all, none)','D7 (3, all, pointer)')"
# F1: a Limit line allows impact-3 assumed lines only once the Q entries sent have reached it
badm 'while a round waits' C6 "Limit 9, five questions sent, a queued impact-3 line assumed" waiting.md "$r('## Clarifications\n','## Clarifications\nLimit: 9, \"nine at most\"\n').replace('| 3 | open (queued, none) |','| 3 | assumed (none): my choice |',1)"
okay "Limit 5, five questions sent: the limit is reached, a queued impact-3 line assumed passes" waiting.md "$r('## Clarifications\n','## Clarifications\nLimit: 5, \"five at most\"\n').replace('| 3 | open (queued, none) |','| 3 | assumed (none): my choice |',1)"
badm 'while a round waits' C6 "Limit 6, five questions sent: not reached" waiting.md "$r('## Clarifications\n','## Clarifications\nLimit: 6, \"six at most\"\n').replace('| 3 | open (queued, none) |','| 3 | assumed (none): my choice |',1)"
# F4: an impact-2 line is never queued
badm 'never queued' C1 "open (queued, none) at impact 2" waiting.md "$r('| 2 | assumed (none): my choice |','| 2 | open (queued, none) |',1)"
# G1: the settled bases exempt only a line named by a Q of an earlier round
badm 'while a round waits' C6 "round 1 waits, no reply anywhere: a queued impact-3 line with reply did not settle it" waiting.md "$r('| 3 | open (queued, none) |','| 3 | assumed (none): reply did not settle it: \"x\"; y |',1)"
badm 'while a round waits' C6 "round 1 waits, no reply anywhere: a queued impact-3 line with earlier reply not in view" waiting.md "$r('| 3 | open (queued, none) |','| 3 | assumed (none): earlier reply not in view |',1)"
# ---- slice 3: the forms (C3), the cap (C5), the queue and the limit (C9) ----
LQ='Limit: 5, "five at most"'
# 3.4, 3.5, 3.7: a Queue, a Queue 2 and a Limit line in their forms
good "ten questions in all: five and five" "$FX/ten.md"
good "a which-part draft: one queue entry, the other lines out of scope" "$FX/whichpart.md"
okay "Queue: none, and nothing that belongs in it" clear.md "$r('\n## Behaviour','\n## Clarifications\nQueue: none\n\n## Behaviour')"
badm 'Queue' C3 "a Queue line with no entries" waiting.md "$r('Queue: D1 (3, all, none)','Queue:')"
badm 'Queue' C3 "a Queue entry with no class" waiting.md "$r('D1 (3, all, none)','D1 (3, all)')"
badm 'Queue' C3 "a Queue entry whose reach is none of all, some, one" waiting.md "$r('D1 (3, all, none)','D1 (3, many, none)')"
badm 'Queue' C3 "a Queue entry of impact 1" waiting.md "$r('D1 (3, all, none)','D1 (1, all, none)')"
badm 'Queue' C3 "Queue entries with no comma between them" waiting.md "$r('D1 (3, all, none), D2','D1 (3, all, none) D2')"
badm 'Queue' C3 "Queue: none beside entries" waiting.md "$r('Queue: D1','Queue: none, D1')"
badm 'Queue' C3 "a second Queue line" waiting.md "$r('\n### Round 1','\nQueue: D1 (3, all, none)\n### Round 1')"
badm 'Queue' C3 "a second Queue line under a round heading" waiting.md "$r('### Round 1 (2026-01-10)\n','### Round 1 (2026-01-10)\nQueue: D1 (3, all, none)\n')"
badr C3,C9 'before any heading' "a Queue line under a round heading, none above" greenfield.md "__import__('re').sub(r'(?m)^(Queue: .*)\n### Round 1 (.*)\n', r'### Round 1 \2\n\1\n', s)"
badm 'Queue 2' C3 "a Queue 2 line in no form" greenfield.md "$r('Queue 2: D6 (3, all, none), D7 (3, all, none)','Queue 2: none')"
badm 'Queue 2' C3 "a Queue 2 entry with no keys" greenfield.md "$r('D7 (3, all, none)\n','D7\n')"
badm 'Queue 2' C3 "a Queue 2 line under round 1" greenfield.md "$r('### Round 1 (2026-01-10)\n','### Round 1 (2026-01-10)\nQueue 2: D6 (3, all, none), D7 (3, all, none)\n')"
# C4: the quoted words of a Limit line are no question
okay "the quoted words of a Limit line under a round hold a question mark" greenfield.md "s.replace('Shown: none\n\n## Behaviour','Shown: none\nLimit: 7, \"seven, why more?\"\n\n## Behaviour')"
okay "the quoted words of a Limit line at the top hold a question mark" waiting.md "$r('## Clarifications\n','## Clarifications\nLimit: 5, \"why more than five?\"\n')"
bad C4 "a question mark in text beside a Limit line is still counted" waiting.md "$r('## Clarifications\n','## Clarifications\nLimit: 5, \"five\"\nwhy more?\n')"
# C5: the cap
badm 'more than five' C5 "six questions in round 1" waiting.md "$r('Shown: D8,','- Q6 [reminder / output content, D6]: Does the tool notify or only list?\nShown: D8,').replace('| 3 | open (queued, none) |','| 3 | open: Q6 (none) |',1)"
badm 'impact-2' C5 "an impact-2 line asked in round 2" greenfield.md "$r('Shown: none\n\n## Behaviour','- Q12 [command / arguments, D8]: How is a watering recorded?\n  A: \"a\"\nShown: none\n\n## Behaviour').replace('| 2 | assumed (none): my choice |','| 2 | asked Q12: \"a\" (option a: the first) |',1)"
badm 'in the stage' C5 "eleven questions in all" ten.md "$r('Shown: none\n\n## Behaviour','- Q11 [command / status, D10, follow-up to Q10]: Which now?\n  A: \"a\"\nShown: none\n\n## Behaviour')"
badm 'third round' C5 "a third round, with a question in it" ten.md "$r('\n## Behaviour','\n### Round 3 (2026-01-11)\n- Q11 [command / status, D10, follow-up to Q10]: Which now?\n  A: \"a\"\nShown: none\n\n## Behaviour')"
# 7.1, the queue is complete (C9)
badm 'missing' C9 "an impact-3 none line absent from the Queue line" waiting.md "$r('D6 (3, all, none), ','')"
badm 'missing' C9 "an impact-2 none line absent from the Queue line" waiting.md "$r('D9 (2, some, none), ','')"
badm 'missing' C9 "a line assumed past a limit, absent from the Queue line" capped.md "$r('D4 (3, all, none), ','')"
badm 'missing' C9 "no Clarifications, and a line that belongs" clear.md "$r('| 1 | assumed (pointer)','| 3 | assumed (pointer)')"
badm 'Queue: none' C9 "Queue: none beside a line that belongs" clear.md "$r('| 1 | assumed (pointer)','| 3 | assumed (pointer)').replace('\n## Behaviour','\n## Clarifications\nQueue: none\n\n## Behaviour')"
badm 'Queue: none' C9 "Queue: none while a round asks" middling.md "$r('Queue: D1 (3, all, none), D2 (3, some, none), D3 (3, some, pointer), D4 (2, all, none), D5 (2, some, none), D6 (2, some, none)','Queue: none')"
badm 'under ## Clarifications' C9 "a Clarifications section with a round and no Queue line" greenfield.md "__import__('re').sub(r'(?m)^Queue: .*\n','',s)"
# the queue is sorted (C9): two entries exchanged against each key in turn
badm 'order' C9 "two entries exchanged against impact" middling.md "$r('D3 (3, some, pointer), D4 (2, all, none)','D4 (2, all, none), D3 (3, some, pointer)')"
badm 'order' C9 "two entries exchanged against reach" middling.md "$r('D1 (3, all, none), D2 (3, some, none)','D2 (3, some, none), D1 (3, all, none)')"
badm 'order' C9 "two entries exchanged against class" middling.md "$r('D2 (3, some, none), D3 (3, some, pointer)','D3 (3, some, pointer), D2 (3, some, none)')"
badm 'order' C9 "two entries of equal keys exchanged against the line number" greenfield.md "$r('D1 (3, all, none), D2 (3, all, none)','D2 (3, all, none), D1 (3, all, none)')"
badm 'order' C9 "an entry out of order past the prefix" waiting.md "$r('D6 (3, all, none), D7 (3, all, none)','D7 (3, all, none), D6 (3, all, none)')"
# the keys agree with the lines (C9)
badm 'class' C9 "an entry whose class differs from its line's" middling.md "$r('D6 (2, some, none)','D6 (2, some, pointer)')"
badm 'class' C9 "an entry whose class differs from an open line's" waiting.md "$r('D7 (3, all, none)','D7 (3, all, pointer)')"
badm 'impact' C9 "an entry whose impact differs from its line's" middling.md "$r('| D4 | download / output content | Decision on output | 2 |','| D4 | download / output content | Decision on output | 3 |')"
badm 'no such line' C9 "an entry naming no line" middling.md "$r('D6 (2, some, none)','D66 (2, some, none)')"
badm 'twice' C9 "a line named by two entries" middling.md "$r('D6 (2, some, none)','D6 (2, some, none), D6 (2, some, none)')"
badm 'known' C9 "an entry for a line the request states" clear.md "$r('\n## Behaviour','\n## Clarifications\nQueue: D1 (3, all, none)\n\n## Behaviour')"
# the asked set is a prefix (C9)
badm 'prefix' C9 "a round holding the second to fifth of the queue and the sixth, not the first" waiting.md "$r('| D1 | command / name | Decision on interface 1 | 3 | open: Q1 (none) |','| D1 | command / name | Decision on interface 1 | 3 | open (queued, none) |').replace('| D6 | reminder / output content | Decision on scope 6 | 3 | open (queued, none) |','| D6 | reminder / output content | Decision on scope 6 | 3 | open: Q1 (none) |').replace('- Q1 [command / name, D1]','- Q1 [reminder / output content, D6]')"
badm 'prefix' C9 "a round that stops short of its five" waiting.md "$r('| 3 | open: Q5 (none) |','| 3 | open (queued, none) |').replace('- Q5 [record / stored shape, D5]: In what format is it stored?\n','')"
badm 'prefix' C9 "a round holding the second and third of a short queue, not the first" capped.md "$r('| D1 | command / name | Decision on interface 1 | 3 | open: Q1 (none) |','| D1 | command / name | Decision on interface 1 | 3 | open (queued, none) |').replace('| D3 | preset / stored place | Decision on data 3 | 3 | assumed (none): my choice |','| D3 | preset / stored place | Decision on data 3 | 3 | open: Q1 (none) |').replace('- Q1 [command / name, D1]','- Q1 [preset / stored place, D3]')"
# inside the prefix of a waiting round no line is assumed; past it an impact-2 line may be
MW="$r('**Status:** Review','**Status:** Draft').replace('  A: \"option a\"\nShown','Shown')"
okay "a waiting round: its prefix open, an impact-2 line past it assumed" middling.md "$MW.replace('| 2 | asked Q5: \"option a\" (option a: the first) |','| 2 | open: Q5 (none) |')"
badm 'prefix' C9 "a waiting round: an impact-2 line inside the prefix written assumed" middling.md "$MW.replace('| 2 | asked Q5: \"option a\" (option a: the first) |','| 2 | assumed (none): my choice |')"
# 7.1, the person's limit (C9)
badm 'allows' C9 "Limit: 2 with three questions" capped.md "$r('Shown: D3,','- Q3 [preset / stored place, D3]: Where is a preset stored?\nShown: D3,').replace('| D3 | preset / stored place | Decision on data 3 | 3 | assumed (none): my choice |','| D3 | preset / stored place | Decision on data 3 | 3 | open: Q3 (none) |')"
badm 'prefix' C9 "Limit: 2 with the first and third of the queue" capped.md "$r('| D2 | preset / name | Decision on data 2 | 3 | open: Q2 (none) |','| D2 | preset / name | Decision on data 2 | 3 | open (queued, none) |').replace('| D3 | preset / stored place | Decision on data 3 | 3 | assumed (none): my choice |','| D3 | preset / stored place | Decision on data 3 | 3 | open: Q2 (none) |').replace('- Q2 [preset / name, D2]','- Q2 [preset / stored place, D3]')"
badm 'between' C9 "a Limit line between Queue: and the first round" waiting.md "$r('D17 (2, some, none)\n','D17 (2, some, none)\n$LQ\n')"
badm 'first' C9 "a Limit line under Queue: where prose stands above it" waiting.md "$r('## Clarifications\n','## Clarifications\nthe person asked for few\n$LQ\n')"
badm 'reply' C9 "a Limit line under a round that has no reply" waiting.md "$r('Shown: D8,','$LQ\nShown: D8,')"
badm 'legal place' C9 "a Limit line under Later" greenfield.md "$r('\n## Behaviour','\n### Later (2026-01-11)\n$LQ\n\n## Behaviour')"
badm 'legal place' C9 "a Limit line under a Notice" greenfield.md "$r('\n## Behaviour','\n### Notice (2026-01-11)\n$LQ\nShown: none\n\n## Behaviour')"
okay "a Limit line under the round whose reply gave it, seven allowed and seven sent" greenfield.md "$r('Shown: none\n\n## Behaviour','Shown: none\nLimit: 7, \"seven, why more?\"\n\n## Behaviour')"
okay "a Limit line under round 1, after its reply, binding the second round" greenfield.md "$r('Shown: D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19\n','Shown: D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19\nLimit: 7, \"seven\"\n')"
badm 'allows' C9 "a Limit under round 1 that the second round exceeds: the sent questions count" greenfield.md "$r('Shown: D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19\n','Shown: D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19\nLimit: 6, \"six\"\n')"
badm 'allows' C9 "a Limit under round 1 that the five sent already reached: a second round is sent" greenfield.md "$r('Shown: D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19\n','Shown: D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19\nLimit: 5, \"five\"\n')"
okay "a Limit under round 2 binds nothing already sent" greenfield.md "$r('Shown: none\n\n## Behaviour','Shown: none\nLimit: 3, \"three\"\n\n## Behaviour')"
badm 'allows' C9 "a Limit at the top that the second round exceeds" greenfield.md "$r('## Clarifications\n','## Clarifications\nLimit: 6, \"six\"\n')"
okay "a Limit at the top that the questions meet" greenfield.md "$r('## Clarifications\n','## Clarifications\nLimit: 7, \"seven\"\n')"
# more than one Limit line: the last binds (fix round 1); the old could-not-look is gone
python3 -I -c 'import sys; s=open(sys.argv[1]).read().replace("## Clarifications\n","## Clarifications\nLimit: 7, \"seven\"\n",1).replace("Shown: D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19\n","Shown: D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19\nLimit: 7, \"still seven\"\n",1); open(sys.argv[2],"w").write(s)' "$FX/greenfield.md" "$T/two.md"
good "two Limit lines of one n: no could-not-look, the last binds" "$T/two.md"
# 7.1, round 2 and the empty queue (C9)
badm 'Queue 2' C9 "round 2 with no Queue 2 line" greenfield.md "$r('Queue 2: D6 (3, all, none), D7 (3, all, none)\n','')"
badm 'Queue 2 is missing' C9 "a Queue 2 missing an impact-3 line round 1 did not ask, which round 2 does not ask" greenfield.md "$r('Queue 2: D6 (3, all, none), D7 (3, all, none)','Queue 2: D6 (3, all, none)').replace('- Q7 [plant / lifetime, D7]: What does removing a plant do?\n  A: \"a\"\n','').replace('| 3 | asked Q7: \"a\" (option a: the first) |','| 3 | open (queued, none) |')"
badm 'impact-3 lines only' C9 "a Queue 2 holding an impact-2 line" greenfield.md "$r('Queue 2: D6 (3, all, none), D7 (3, all, none)','Queue 2: D6 (3, all, none), D7 (3, all, none), D8 (2, some, none)')"
badm 'class' C9 "a Queue 2 whose class differs from its line's" round2-waiting.md "$r('Queue 2: D6 (3, all, none), D7 (3, all, none)','Queue 2: D6 (3, all, pointer), D7 (3, all, pointer)')"
badm 'Queue 2' C9 "a Queue 2 out of order" greenfield.md "$r('Queue 2: D6 (3, all, none), D7 (3, all, none)','Queue 2: D7 (3, all, none), D6 (3, all, none)')"
badm 'prefix' C9 "round 2 asking the second of Queue 2 and not the first" round2-waiting.md "$r('| 3 | open: Q6 (none) |','| 3 | open (queued, none) |').replace('- Q6 [reminder / output content, D6]: Does the tool notify or only list?\n','')"
badm 'only entry' C9 "a which-part queue with more than one entry" whichpart.md "$r('Queue: D1 (3, all, none)','Queue: D1 (3, all, none), D2 (3, all, none)')"
# the slice-2 review: H1, a settled basis on a line named only by a Q of the waiting round
badm 'while a round waits' C6 "round 2 waits; reply did not settle it, on a line only the waiting round's Q names" round2-waiting.md "$r('| 3 | open: Q6 (none) |','| 3 | assumed (none): reply did not settle it: \"x\"; y |')"
badm 'while a round waits' C6 "round 2 waits; earlier reply not in view, on a line only the waiting round's Q names" round2-waiting.md "$r('| 3 | open: Q6 (none) |','| 3 | assumed (none): earlier reply not in view |')"
# 3.12 C6, the limit's exemption read from the prefix: a line inside the prefix is not beyond the limit
badm 'while a round waits' C6 "Limit 2 reached, an impact-3 line inside the prefix written assumed" capped.md "$r('| 3 | open: Q1 (none) |','| 3 | assumed (none): my choice |')"
# ---- fix round 1: Opened: lines (S1), Queue 2 exact (S3) ----
good "an Opened: line under round 1: D20 is in Queue 2, not on Queue:, and asked in round 2" "$FX/opened.md"
waits "that draft waits" waiting opened.md ""
badm 'missing from the Queue' C9 "the same without the Opened: line" opened.md "$r('Opened: D20\n','')"
badm 'missing from Queue 2' C9 "an Opened: line naming a line Queue 2 lacks" opened.md "$r('Queue 2: D6 (3, all, none), D7 (3, all, none), D20 (3, all, none)','Queue 2: D6 (3, all, none), D7 (3, all, none)').replace('- Q8 [reminder / compatibility, D20]: Which is it for item 20?\n','').replace('open: Q8 (none)','open (queued, none)')"
badm 'also on Queue' C9 "an Opened: line naming a line that is on Queue:" opened.md "$r('Opened: D20','Opened: D20, D5')"
badm 'not impact 3' C9 "an Opened: line naming an impact-2 line" opened.md "$r('| D20 | reminder / compatibility | Decision on item 20 | 3 | open: Q8 (none) |','| D20 | reminder / compatibility | Decision on item 20 | 2 | assumed (none): my choice |').replace('Queue 2: D6 (3, all, none), D7 (3, all, none), D20 (3, all, none)','Queue 2: D6 (3, all, none), D7 (3, all, none)').replace('- Q8 [reminder / compatibility, D20]: Which is it for item 20?\n','')"
badm 'Opened' C3 "an Opened: line not in its form" opened.md "$r('Opened: D20','Opened: D20\nOpened: D20 D21')"
badm 'Opened' C3 "an Opened: line with nothing in it" opened.md "$r('Opened: D20','Opened: D20\nOpened:')"
badm 'Opened' C3 "an Opened: line naming no listed line" opened.md "$r('Opened: D20','Opened: D20\nOpened: D99')"
badm 'Opened' C3 "an Opened: line under no round" opened.md "$r('Queue: D1','Opened: D20\nQueue: D1')"
badm 'not owed' C9 "Queue 2 with six impact-3 entries and a line round 1 settled added at the end" ten.md "$r('D10 (3, all, none)\n','D10 (3, all, none), D1 (3, one, none)\n')"
# ---- fix round 1: with more than one Limit line the last binds (S2) ----
good "Limit 2 in the request, Limit 6 under round 1, six questions in all" "$FX/limit2.md"
good "Limit 6 in the request, Limit 3 under round 1 after three questions, round 2 asking none" "$FX/limit3.md"
badm 'allows' C9 "Limit 6 under round 1 and seven questions in all" limit2.md "$r('Shown: none\n\n## Behaviour','- Q7 [plant / lifetime, D7]: Which is it for item 7?\n  A: \"a\"\nShown: none\n\n## Behaviour').replace('assumed (none): my choice |','asked Q7: \"a\" (option a: the first) |',1)"
badm 'allows' C9 "Limit 3 under round 1 reached by three questions, and round 2 asks one" limit3.md "$r('Queue 2: D4 (3, all, none)\n','Queue 2: D4 (3, all, none)\n- Q4 [record / stored place, D4]: Which is it for item 4?\n  A: \"a\"\n').replace('| 3 | assumed (none): my choice |','| 3 | asked Q4: \"a\" (option a: the first) |',1)"
# ---- fix round 2: an opened line is on Queue 2 only when a round 2 follows (T1); no reply (T2); a malformed line hides nothing (T3) ----
good "round 2 replied, its reply opens D21: assumed, on no Queue 2" "$FX/opened2.md"
badm 'missing from the Queue' C9 "the same without the Opened: line" opened2.md "$r('Opened: D21\n','')"
good "round 1 opened D4, the limit reached, no round 2: assumed" "$FX/opened3.md"
badm 'Queue 2 is missing D6' C9 "round 2 follows and Queue 2 lacks an impact-3 line round 1 did not ask" opened.md "$r('Queue 2: D6 (3, all, none), D7','Queue 2: D7').replace('- Q6 [reminder / output content, D6]: Does the tool notify or only list?\n','').replace('open: Q6 (none)','open (queued, none)')"
badm 'no reply' C3 "an Opened: line under the waiting round 2, which has no reply" opened.md "$r('  A: \"a\"\n- Q8','- Q8').replace('Shown: none\n\n## Behaviour','Opened: D20\nShown: none\n\n## Behaviour')"
badr C3,C9 'missing from the Queue' "a malformed Opened: line hides no line dropped from Queue:" opened.md "$r('Opened: D20','Opened: D20\nOpened: D20 D21').replace('D6 (3, all, none), ','')"
badr C3,C9 'not owed' "a malformed Opened: line hides no extra Queue 2 entry" opened.md "$r('Opened: D20','Opened: D20\nOpened: D20 D21').replace('D20 (3, all, none)\n','D20 (3, all, none), D1 (3, one, none)\n')"
exit "$bad"
