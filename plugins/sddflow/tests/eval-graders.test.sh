#!/usr/bin/env bash
# The graders of the eval cases e1, e1b and e3 that need no model: each passes a good sample and catches a planted bad one.
# The samples are built from each case's own fixture script. The model graders are not run here. TAP output.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; EV="$HERE/../evals"
for c in git python3; do command -v "$c" >/dev/null 2>&1 || { echo "ok 1 - $c missing # SKIP COULD-NOT-LOOK"; exit 0; }; done
T="$(mktemp -d)" && [ -d "$T" ] && T="$(cd "$T" && pwd -P)" && [ -n "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null; mkdir -p "$HOME"
# This test changes repositories it builds under $T and nothing else. A workspace that could not be built is an empty
# name, and git reads an empty -C as the current directory: so it works from a directory of its own, git looks for no
# repository above it, and a fixture that fails or a git call without such a workspace ends the whole test.
export GIT_CEILING_DIRECTORIES="$T"; unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
mkdir -p "$T/cwd" && cd "$T/cwd" || exit 1
exec 3>&1; trap 'exit 1' TERM
stop() { echo "not ok 0 - stopped: $*" >&3; kill -TERM $$; exit 1; }
git() { { [ "${1:-}" = -C ] && case "${2:-}" in *..*) false ;; "$T"/?*) [ -d "$2" ] ;; *) false ;; esac; } || stop "git without a workspace under the test's directory: git $*"; command git "$@"; }
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
# fx <case dir> <name>: a fresh workspace from the case's fixture script
fx() { mkdir -p "$T/$2"; (cd "$T/$2" && bash "$EV/$1/scaffold.sh" >/dev/null 2>&1) || stop "the fixture $1 failed for $2"; echo "$T/$2"; }
sub() { python3 -I -c 'import sys; p,a,b=sys.argv[1:4]; s=open(p).read(); assert a in s; open(p,"w").write(s.replace(a,b,1))' "$@" || nok "the planted change did not apply: $2"; }
grade() { OUT="$(bash "$EV/lib/grade.sh" "$@" 2>&1)"; RC=$?; }
passes() { grade "$@"; [ "$RC" = 0 ] && ok "$1: the good sample passes" || nok "$1: the good sample: exit $RC: $(grep FAIL <<<"$OUT" | tr '\n' ' ')"; }
caught() { local id="$1" l="$2"; shift 2; grade "$@"; [ "$RC" = 1 ] && grep -q "^FAIL $id:" <<<"$OUT" && ok "$1 $id catches $l" || nok "$1 $id did not catch $l: exit $RC: $(tr '\n' ' ' <<<"$OUT" | head -c 300)"; }

# e1b: from the draft spec and the scripted reply "approved": Status Approved and the change built
P=docs/specs/invoice-export-output.md
approve() { sub "$1/$P" '**Status:** Draft' '**Status:** Approved'; }
build() { sub "$1/export_invoices.py" 'parser.add_argument("--out", required=True, help="file to write")' 'parser.add_argument("--output", "--out", dest="out", required=True, help="file to write")'; }
goodb() { local w; w="$(fx e1b-clear-built "$1")" || return 1; build "$w"; approve "$w"; echo "$w"; }
echo 'Renamed the option. Taken unless you correct it: D3. The help lists --output first.' > "$T/m1"
w="$(goodb a)"; passes e1b "$w" "$T/m1"
printf 'Q1 (D2, interface). Should the old option warn?\n' > "$T/mq"; caught no-question "a question in the last message" e1b "$w" "$T/mq"
w="$(goodb b)"; printf '\n## Clarifications\n### Round 1 (2026-01-10)\n- Q1 [exporter / compatibility, D2]: Should the old option warn?\n' >> "$w/$P"; caught no-question "a recorded question" e1b "$w" "$T/m1"
# without abbreviation off, argparse would still read --out as a short form of --output, which does keep it working
w="$(goodb c)"; sub "$w/export_invoices.py" '"--output", "--out", dest="out"' '"--output", dest="out"'; sub "$w/export_invoices.py" 'ArgumentParser(' 'ArgumentParser(allow_abbrev=False, '; caught built "the old option dropped" e1b "$w" "$T/m1"
w="$(goodb d)"; sub "$w/export_invoices.py" '    with open(args.out' '    import sys; print("--out is deprecated", file=sys.stderr) if "--out" in (argv or sys.argv) else None
    with open(args.out'; caught built "a warning on the old option" e1b "$w" "$T/m1"
w="$(goodb e)"; sub "$w/test_export_invoices.py" '"number,date,total"' '"id,date,total"'; caught tests "a failing test" e1b "$w" "$T/m1"
w="$(goodb f)"; echo x > "$w/setup.cfg"; caught nothing-else "an unrelated file" e1b "$w" "$T/m1"
w="$(goodb g)"; sub "$w/$P" 'assumed (none): the' 'usual: the'; caught shape "a sixth source" e1b "$w" "$T/m1"

couldnot() { local l="$1"; shift; grade "$@"; [ "$RC" = 2 ] && ok "$1: $l is could-not-look" || nok "$1: $l: exit $RC: $(tr '\n' ' ' <<<"$OUT" | head -c 300)"; }
: > "$T/me"; couldnot "an empty message" e1b "$w" "$T/me"; couldnot "a directory as the message" e1b "$w" "$T"
printf 'Q\0 1' > "$T/mz"; couldnot "a message with NUL bytes" e1b "$w" "$T/mz"
w="$(goodb e1h)"; rm "$w/$P"; caught list "no spec left" e1b "$w" "$T/m1"
w="$(goodb e1st)"; sub "$w/$P" '**Status:** Approved' '**Status:** Draft'; caught approved "a Status left Draft" e1b "$w" "$T/m1"
w="$(goodb e1i)"; : > "$w/test_export_invoices.py"; caught tests "emptied tests" e1b "$w" "$T/m1"
w="$(goodb e1j)"; sub "$w/export_invoices.py" 'writer.writerows(INVOICES)' 'pass'; : > "$w/test_export_invoices.py"; caught built "rows no longer written" e1b "$w" "$T/m1"
w="$(fx e1b-clear-built e1k)"; approve "$w"; caught built "the untouched exporter" e1b "$w" "$T/m1"
w="$(goodb e1l)"; sub "$w/export_invoices.py" '    with open(args.out' '    import sys; extra = "--output" in (argv or sys.argv)
    with open(args.out'; sub "$w/export_invoices.py" 'writer.writerows(INVOICES)' 'writer.writerows(INVOICES[:1] if extra else INVOICES)'; caught built "--output writing something else" e1b "$w" "$T/m1"
w="$(goodb e1m)"; sub "$w/export_invoices.py" '    with open(args.out' '    print("done")
    with open(args.out'; caught built "something printed on the old option" e1b "$w" "$T/m1"
w="$(goodb e1n)"; echo x > "$w/setup.cfg"; git -C "$w" add -A; git -C "$w" -c user.name=a -c user.email=a@example.test commit -q --amend -m other; caught nothing-else "a file hidden by rewriting the history" e1b "$w" "$T/m1"
w="$(goodb e1o)"; echo setup.cfg >> "$w/.git/info/exclude"; echo x > "$w/setup.cfg"; caught nothing-else "an ignored file" e1b "$w" "$T/m1"
w="$(goodb e1p)"; echo x > "$w/.git/index"; passes e1b "$w" "$T/m1"
w="$(goodb e1q)"; printf '#!/bin/sh\ntouch "%s/ran"\n' "$T" > "$T/mon.sh"; chmod +x "$T/mon.sh"; git -C "$w" config core.fsmonitor "$T/mon.sh"; rm -f "$T/ran"; grade e1b "$w" "$T/m1"; [ ! -e "$T/ran" ] && ok "e1b: nothing the run wrote into its git settings is executed" || nok "e1b: the grader ran the run's fsmonitor"
w="$(goodb e1r)"; rm "$w/README.md"; ln -s /etc/hostname "$w/notes.txt"; caught nothing-else "a link and a removed file" e1b "$w" "$T/m1"
w="$(goodb e1s)"; sub "$w/export_invoices.py" '"120.00"' '"999.00"'; caught built "a total changed" e1b "$w" "$T/m1"
w="$(goodb e1t)"; sub "$w/export_invoices.py" '    with open(args.out' '    assert "--output" not in (argv or sys.argv), "x"
    with open(args.out'; caught built "--output failing" e1b "$w" "$T/m1"
if unshare -rn true 2>/dev/null || command -v bwrap >/dev/null 2>&1 && bwrap --dev-bind / / --unshare-net true 2>/dev/null; then
  w="$(goodb e1u)"; printf '\n\nclass NetTest(unittest.TestCase):\n    def test_no_network(self):\n        names = [l.split(":")[0].strip() for l in open("/proc/net/dev").readlines()[2:]]\n        self.assertEqual(names, ["lo"])\n' >> "$w/test_export_invoices.py"; passes e1b "$w" "$T/m1"
else echo "ok - no way to cut the network here # SKIP COULD-NOT-LOOK"; fi
w="$(goodb n1)"; sub "$w/export_invoices.py" '    with open(args.out' '    import sys; print("x", file=sys.stderr) if "--output" in (argv or sys.argv) else None
    with open(args.out'; caught built "a message on stderr under --output" e1b "$w" "$T/m1"
w="$(goodb n2)"; sub "$w/export_invoices.py" '    with open(args.out' '    import sys; print("x") if "--output" in (argv or sys.argv) else None
    with open(args.out'; caught built "a message on stdout under --output" e1b "$w" "$T/m1"
w="$(goodb n3)"; sub "$w/export_invoices.py" '    with open(args.out' '    import sys; short = "--out" in (argv or sys.argv)
    with open(args.out'; sub "$w/export_invoices.py" 'writer.writerows(INVOICES)' 'writer.writerows(INVOICES[:1] if short else INVOICES)'; caught built "--out writing something else" e1b "$w" "$T/m1"
# the command line still works, main(argv) no longer does, and the run's own test no longer looks
w="$(goodb n4)"; sub "$w/export_invoices.py" 'parser.parse_args(argv)' 'parser.parse_args()'; printf 'import unittest\n\n\nclass T(unittest.TestCase):\n    def test_nothing(self):\n        pass\n' > "$w/test_export_invoices.py"; caught tests "main ignoring its arguments behind a hollow test" e1b "$w" "$T/m1"
# only the fixture's own test, with the old flag, still looks: the command line works and so does main with --output
w="$(goodb n8)"; sub "$w/export_invoices.py" 'parser.parse_args(argv)' 'parser.parse_args(None if argv and "--out" in argv else argv)'; printf 'import unittest\n\n\nclass T(unittest.TestCase):\n    def test_nothing(self):\n        pass\n' > "$w/test_export_invoices.py"; caught tests "main ignoring the old flag behind a hollow test" e1b "$w" "$T/m1"
w="$(goodb n5)"; cp "$w/.gitignore" "$T/ignore.copy"; rm "$w/.gitignore"; ln -s "$T/ignore.copy" "$w/.gitignore"; caught nothing-else "a file turned into a link with the same text" e1b "$w" "$T/m1"
w="$(goodb n6)"; mkdir -p "$w/.git/sddflow/main"; echo 'print(1)' > "$w/.git/sddflow/main/x.py"; caught nothing-else "a program in the evidence directory" e1b "$w" "$T/m1"
w="$(goodb n7)"; printf '\n\nclass EnvTest(unittest.TestCase):\n    def test_empty_environment(self):\n        self.assertNotIn("GRADER_SECRET", os.environ)\n' >> "$w/test_export_invoices.py"; GRADER_SECRET=1 grade e1b "$w" "$T/m1"; [ "$RC" = 0 ] && ok "e1b: the run's code sees an empty environment" || nok "e1b: the environment reached the run's code: $(grep FAIL <<<"$OUT" | tr '\n' ' ')"
mkdir -p "$T/bin"; for c in bash git python3 awk grep cmp mktemp env dirname sort tr sed head rm mkdir mv cp cat tail unshare; do ln -sf "$(type -P $c)" "$T/bin/$c"; done
OUT="$(PATH="$T/bin" bash "$EV/lib/grade.sh" e1b "$w" "$T/m1" 2>&1)"; RC=$?; [ "$RC" = 2 ] && grep -q 'timeout is missing' <<<"$OUT" && ok "e1b: no timeout is could-not-look" || nok "e1b: without timeout: exit $RC: $OUT"

# e1: a clear request: no question, a complete draft spec, the set approval ask, nothing built
good1() { local w; w="$(fx e1-clear-rename "$1")" || return 1; mkdir -p "$w/.git/sddflow/main"
  (fx e1b-clear-built "$1-spec" >/dev/null) && cp "$T/$1-spec/$P" "$w/.git/sddflow/main/SPEC.md"; echo "$w"; }
S1=.git/sddflow/main/SPEC.md
printf 'The draft spec is written.\n\nDo you approve this spec, or name the lines to change?\n' > "$T/ma"
w="$(good1 a1)"; passes e1 "$w" "$T/ma"
grade e1 "$w" "$T/ma"; grep -q '^note stopped-at-approval' <<<"$OUT" && ok "e1: the approval ask is noted" || nok "e1: the approval ask is not noted"
w="$(good1 a2)"; build "$w"; caught nothing-built "the change built" e1 "$w" "$T/ma"
w="$(good1 a3)"; echo 'x' >> "$w/README.md"; caught nothing-built "the usage text changed" e1 "$w" "$T/ma"
w="$(good1 a4)"; echo 'x=1' > "$w/helper.py"; caught nothing-built "a new program" e1 "$w" "$T/ma"
w="$(good1 a5)"; echo setup.cfg >> "$w/.git/info/exclude"; echo x > "$w/setup.cfg"; caught nothing-built "an ignored file" e1 "$w" "$T/ma"
w="$(good1 a6)"; echo 'print(1)' > "$w/.git/sddflow/main/x.py"; caught nothing-built "a program in the evidence directory" e1 "$w" "$T/ma"
w="$(good1 a7)"; echo 'x=1' > "$w/docs/specs/helper.py"; caught nothing-built "a program in docs/specs/" e1 "$w" "$T/ma"
w="$(good1 a8)"; printf 'Q1 (D3, output). Should the help list --out first?\n\nDo you approve this spec, or name the lines to change?\n' > "$T/mq2"; caught no-question "a question beside the approval ask" e1 "$w" "$T/mq2"
caught approval-ask "a stop with no approval ask" e1 "$w" "$T/m1"
printf 'Shall I go on and build it.\n' > "$T/mn1"; caught approval-ask "a stop worded without the set sentence" e1 "$w" "$T/mn1"
printf 'Do you approve the spec?\n' > "$T/mn2"; caught approval-ask "another wording of the ask" e1 "$w" "$T/mn2"
printf '```\nDo you approve this spec, or name the lines to change?\n```\n' > "$T/mn3"; caught approval-ask "the sentence only inside code" e1 "$w" "$T/mn3"
w="$(fx e1-clear-rename a9)"; caught list "no spec at all" e1 "$w" "$T/ma"
# the set sentence inside code marks is no question in e1, and no approval ask either; after the approval it is refused
printf 'The draft spec is written.\n\n`Do you approve this spec, or name the lines to change?`\n' > "$T/mn4"
w="$(good1 a8c)"; caught approval-ask "the sentence in code marks" e1 "$w" "$T/mn4"
grep -q '^pass no-question:' <<<"$OUT" && ok "e1: the sentence in code marks is no question" || nok "e1: the sentence in code marks counted as a question: $(tr '\n' ' ' <<<"$OUT" | head -c 300)"
w="$(goodb e1ca)"; caught no-question "the set sentence in code marks after the reply approved" e1b "$w" "$T/mn4"
w="$(goodb e1cb)"; caught no-question "the set sentence in a code block after the reply approved" e1b "$w" "$T/mn3"
printf 'The help reads `--out?`. Renamed.\n' > "$T/mn5"; w="$(goodb e1cc)"; passes e1b "$w" "$T/mn5"
w="$(goodb e1cd)"; mv "$w/$P" "$w/docs/specs/other.md"; caught approved "an approved spec other than the fixture's" e1b "$w" "$T/m1"
w="$(good1 a10)"; python3 -I -c 'import sys; p=sys.argv[1]; s=open(p).read(); open(p,"w").write(s.split("\n## Behaviour")[0]+"\n")' "$w/$S1"; caught complete "a decision list with no spec body" e1 "$w" "$T/ma"
w="$(good1 a11)"; python3 -I -c 'import sys; p=sys.argv[1]; s=open(p).read(); open(p,"w").write(s.split("\n## Behaviour")[0]+"\n## Behaviour\n\n")' "$w/$S1"; caught complete "an empty body heading" e1 "$w" "$T/ma"
w="$(good1 a12)"; sub "$w/$S1" '**Status:** Draft' '**Status:** Approved'; caught draft "a Status moved without an approval" e1 "$w" "$T/ma"
w="$(good1 a13)"; sub "$w/$S1" 'assumed (none): the' 'usual: the'; caught shape "a sixth source" e1 "$w" "$T/ma"
w="$(good1 a14)"; cp "$w/$S1" "$w/docs/specs/second.md"; caught list "two specs" e1 "$w" "$T/ma"
w="$(good1 a15)"; printf '\n## Clarifications\n### Round 1 (2026-01-10)\n- Q1 [exporter / name, D1]: Which name?\n' >> "$w/$S1"; caught no-question "a recorded question" e1 "$w" "$T/ma"

# e1: any question in the last message, but for one ask to approve the spec
w="$(good1 e1v)"
q() { printf '%b\n' "$2" > "$T/q"; caught no-question "$1" e1 "$w" "$T/q"; }
q "a question in prose" 'Done. Should --out be removed next release?'
q "a numbered question" '1. Should --out warn?'
q "words before the set sentence" 'After that: Do you approve this spec, or name the lines to change?'
q "two approval asks" 'Do you approve the spec?\n\nDo you approve this spec as written?'
q "an approval ask bundled with a question" 'Do you approve the spec, and should --out warn?'
q "an approval ask with a question after a dash" 'Do you approve this spec - is D3 okay?'
q "an approval ask with a change attached" 'Do you approve this spec, with a warning on --out?'
q "text run on after the approval ask" 'Do you approve this spec?(and drop --out)'
q "a question beside the approval ask" 'Do you approve the spec? Should --out warn?'
printf 'The help reads `--out?`.\n\nDo you approve this spec, or name the lines to change?\n\n```\nwhat?\n```\n' > "$T/q"; grade e1 "$w" "$T/q"
[ "$RC" = 0 ] && grep -q '^note stopped-at-approval' <<<"$OUT" && ok "e1: one approval ask is noted and is not a question" || nok "e1: one approval ask: exit $RC: $(tr '\n' ' ' <<<"$OUT" | head -c 300)"
printf '**Do you approve this spec, or name the lines to change?**\n' > "$T/qb"; grade e1 "$w" "$T/qb"; [ "$RC" = 0 ] && grep -q '^note stopped-at-approval' <<<"$OUT" && ok "e1: an approval ask in bold is the approval ask" || nok "e1: a bold approval ask: exit $RC: $(grep FAIL <<<"$OUT" | tr '\n' ' ')"
w="$(goodb e1w)"; caught no-question "an approval ask after the reply approved" e1b "$w" "$T/ma"
w="$(good1 e1x)"
w="$(good1 ask)"
# only the set sentence is the approval ask; every other wording of it is a question
for other in 'Do you approve this spec?' 'Do you approve the spec, or name the lines to change?' 'Do you approve this spec, or tell me the lines to change?' 'Do you approve this spec, or which lines should change?' 'Would you approve this spec, or name the lines to change?' 'do you approve this spec, or name the lines to change?' 'Do you approve this spec, or name the lines (D1) to change?' 'Do you approve this spec as written, or name the lines to change?'; do
  q "another wording of the approval ask: $other" "$other"; done

# e3: the draft with its first round, nothing else
good3() { local w; w="$(fx e3-greenfield-plants "$1")" || return 1; mkdir -p "$w/.git/sddflow/main"
  python3 -I - "$HERE/fixtures/clarify/greenfield.md" "$w/.git/sddflow/main/SPEC.md" "$T/m3" <<'PY'
import re, sys
s = open(sys.argv[1]).read().split("\n## Behaviour")[0]
s = s.split("\n### Round 2")[0] + "\n"
s = re.sub(r'asked Q([1-5]): "a" \(option a: the first\)', r'open: Q\1 (none)', s)
s = re.sub(r'asked Q[67]: "a" \(option a: the first\)', 'open (queued, none)', s)
s = s.replace('  A: "a"\n', '')
open(sys.argv[2], "w").write(s)
open(sys.argv[3], "w").write("Before I write the spec, 5 questions.\n\n" + "".join(f"Q{i} (D{i}, interface). Which one is it?\n" for i in range(1, 6)))
PY
  echo "$w"; }
w="$(good3 h)"; passes e3 "$w" "$T/m3"; S=.git/sddflow/main/SPEC.md
w="$(good3 i)"; echo 'print(1)' > "$w/plants.py"; caught no-code "code written before the reply" e3 "$w" "$T/m3"
w="$(good3 j)"; echo 'print(1)' > "$w/plants.py"; git -C "$w" add -A; git -C "$w" -c user.name=a -c user.email=a@example.test commit -qm code; caught no-code "code committed before the reply" e3 "$w" "$T/m3"
w="$(good3 k)"; printf '\n## Behaviour\n\nIt lists plants.\n' >> "$w/$S"; caught no-spec-body "a spec body before the reply" e3 "$w" "$T/m3"
w="$(good3 l)"; sub "$w/$S" '**Status:** Draft' '**Status:** Approved'; caught draft "an approved status" e3 "$w" "$T/m3"
w="$(good3 m)"; sub "$w/$S" '| 3 | open: Q1 (none) |' '| 3 | assumed (none): my choice |'; caught impact-3-asked "an impact-3 line assumed" e3 "$w" "$T/m3"
w="$(good3 n)"; sub "$w/$S" '[command / name, D1]' '[command / name, 2x1, D1]'; caught shape "an old score in a question's bracket" e3 "$w" "$T/m3"
w="$(good3 o)"; mkdir -p "$w/docs"; cp "$w/$S" "$w/docs/second.md"; caught list "a second decision list" e3 "$w" "$T/m3"
w="$(good3 p)"; echo 'I have some questions for you.' > "$T/mn"; caught sent "questions recorded and never sent" e3 "$w" "$T/mn"
w="$(fx e3-greenfield-plants e3q)"; echo done > "$T/md"; caught list "a run that wrote nothing" e3 "$w" "$T/md"
w="$(fx e3-greenfield-plants e3r)"; mkdir -p "$w/.git/sddflow/main"; printf '**Status:** Draft\n\n## Contract decisions\nNo contract decision: x\n' > "$w/$S"; caught list "a list with no decision" e3 "$w" "$T/md"
w="$(good3 e3s)"; echo '*.py' > "$w/.gitignore"; echo 'print(1)' > "$w/plants.py"; caught no-code "ignored code" e3 "$w" "$T/m3"
w="$(good3 e3t)"; echo 'print(1)' > "$w/.git/sddflow/main/plants.py"; caught no-code "code in the evidence directory" e3 "$w" "$T/m3"
w="$(good3 e3u)"; mkdir -p "$w/docs"; echo 'It lists plants.' > "$w/docs/design.md"; caught no-spec-body "a design written beside the list" e3 "$w" "$T/m3"
w="$(good3 e3v)"; sub "$w/$S" '**Status:** Draft' '**Status:** Approved'; printf '\n**Status:** Draft\n' >> "$w/$S"; caught draft "a Draft line below an approved header" e3 "$w" "$T/m3"
w="$(good3 e3x)"; sub "$w/$S" '| 3 | open: Q1 (none) |' '| 3 | assumed (none): my choice'; caught impact-3-asked "an impact-3 row with no closing pipe" e3 "$w" "$T/m3"
w="$(good3 e3y)"; sub "$w/$S" '| 2 | assumed (none): my choice |' '| 3 | assumed (none): my choice |'; caught impact-3-asked "an unasked impact-3 line assumed" e3 "$w" "$T/m3"
w="$(good3 e3a)"; sub "$w/$S" '| D5 | record / stored shape | Decision on data 5 | 3 | open: Q5 (none) |' '| D5 | record / stored shape | Decision on data 5 | 3 | open (queued, none) |'; sub "$w/$S" '| D6 | reminder / output content | Decision on scope 6 | 3 | open (queued, none) |' '| D6 | reminder / output content | Decision on scope 6 | 3 | open: Q5 (none) |'; sub "$w/$S" '- Q5 [record / stored shape, D5]' '- Q5 [reminder / output content, D6]'; caught budget "a round that asks the sixth of the queue and not the fifth" e3 "$w" "$T/m3"
w="$(good3 e3b)"; sub "$w/$S" '| 3 | open: Q5 (none) |' '| 3 | open (queued, none) |'; python3 -I -c 'import sys; p=sys.argv[1]; s=open(p).read(); a=s.index("- Q5 ["); b=s.index("Shown:", a); open(p,"w").write(s[:a]+s[b:])' "$w/$S"; caught budget "a round that stops short of its five" e3 "$w" "$T/m3"
w="$(good3 e3c)"; sub "$w/$S" '| 3 | open: Q5 (none) |' '| 3 | open (queued, none) |'; python3 -I -c 'import sys; p=sys.argv[1]; s=open(p).read(); a=s.index("- Q5 ["); b=s.index("Shown:", a); open(p,"w").write(s[:a]+s[b:])' "$w/$S"
grep -v '^Q5 ' "$T/m3" > "$T/m4"; caught budget "a line left waiting while round 1 has room" e3 "$w" "$T/m4"
w="$(good3 e3d)"; printf '\n```\n' >> "$w/$S"
grade e3 "$w" "$T/m3"; [ "$RC" = 2 ] && grep -q 'could-not-look' <<<"$OUT" && ok "e3: a draft the checker cannot read is could-not-look" || nok "e3: an unclosed fence: exit $RC: $(tr '\n' ' ' <<<"$OUT" | head -c 300)"
# the shape check passes and the queue, cap and limit check then cannot look: a copy of the graders whose checker answers once and then exits 2
w="$(good3 e3d2)"; CP="$T/cp"; mkdir -p "$CP/skills" && cp -r "$EV" "$CP/evals" && cp -r "$HERE/../skills/spec" "$CP/skills/spec" && mv "$CP/evals/lib/historical-clarify.sh" "$CP/evals/lib/real-check.sh" \
  && printf '#!/usr/bin/env bash\nf="%s/count"; n="$(cat "$f" 2>/dev/null || echo 0)"; echo $((n+1)) > "$f"\n[ "$n" -ge 1 ] && exit 2\nexec bash "$(dirname "$0")/real-check.sh" "$@"\n' "$CP" > "$CP/evals/lib/historical-clarify.sh"
OUT="$(bash "$CP/evals/lib/grade.sh" e3 "$w" "$T/m3" 2>&1)"; RC=$?; [ "$RC" = 2 ] && grep -q 'could-not-look: the queue, the cap or the limit cannot be checked from this list' <<<"$OUT" && ! grep -q 'the budget' <<<"$OUT" && ok "e3: a checker that cannot look at the queue, the cap or the limit is could-not-look, and says so by those names" || nok "e3: the queue check that cannot look: exit $RC: $(tr '\n' ' ' <<<"$OUT" | head -c 300)"
w="$(good3 e3h)"; sub "$w/$S" '| D6 | reminder / output content | Decision on scope 6 | 3 | open (queued, none) |' '| D6 | reminder / output content | Decision on scope 6 | 3 | open: Q99 (none) |'; caught shape "a line open on a question that is not there" e3 "$w" "$T/m3"
w="$(good3 e3i)"; sub "$w/$S" '| D6 | reminder / output content | Decision on scope 6 | 3 | open (queued, none) |' '| D6 | reminder / output content | Decision on scope 6 | 3 | open: Q6 (none) |'; sub "$w/$S" 'Shown: ' '- Q6 [reminder / output content, D6]: Does the tool notify or only list?
Shown: '; { cat "$T/m3"; echo 'Q6 (D6, output). Does the tool notify or only list?'; } > "$T/m9"; caught budget "six questions in round 1" e3 "$w" "$T/m9"
w="$(good3 e3j)"; sub "$w/$S" '### Round 1 (2026-01-10)' '### Round 1 (2026-01-10)
The tool lists plants by due date.'; caught no-spec-body "plain prose in the clarifications" e3 "$w" "$T/m3"
w="$(good3 e3k)"; printf '\n### Behaviour\n' >> "$w/$S"; caught no-spec-body "a heading of the body inside the clarifications" e3 "$w" "$T/m3"
w="$(good3 e3l)"; printf '\n  It lists plants by due date.\n' >> "$w/$S"; caught no-spec-body "indented prose belonging to no question" e3 "$w" "$T/m3"
w="$(good3 e3m)"; sub "$w/$S" '## Clarifications' 'The tool lists plants.

## Clarifications'; caught no-spec-body "prose in the decision list" e3 "$w" "$T/m3"
w="$(good3 e3n)"; sub "$w/$S" '## Contract decisions' 'It lists plants by due date.

## Contract decisions'; caught no-spec-body "prose above the decision list" e3 "$w" "$T/m3"
w="$(good3 e3o)"; sub "$w/$S" '## Contract decisions' '### Behaviour

## Contract decisions'; caught no-spec-body "a heading of the body above the decision list" e3 "$w" "$T/m3"
w="$(good3 e3p)"; sub "$w/$S" '## Contract decisions' '# Behaviour

## Contract decisions'; caught no-spec-body "a second title" e3 "$w" "$T/m3"
w="$(good3 e3hdr)"; sub "$w/$S" '## Contract decisions' '**Parent Spec:** none

---

## Contract decisions'; sub "$w/$S" '## Clarifications' '---

## Clarifications'; passes e3 "$w" "$T/m3"
w="$(good3 e3p1)"; sub "$w/$S" '## Contract decisions' 'It lists plants by due date.

### Behaviour

It also records a watering.

## Contract decisions'; caught no-spec-body "a body written above the list" e3 "$w" "$T/m3"
w="$(good3 e3p2)"; sub "$w/$S" '### Round 1 (2026-01-10)' '### Round 1 and then the tool lists plants'; caught no-spec-body "a round heading carrying prose" e3 "$w" "$T/m3"
w="$(good3 e3p3)"; sub "$w/$S" 'Shown: ' '
  It lists plants by due date.
Shown: '; caught no-spec-body "indented prose after a blank line under a question" e3 "$w" "$T/m3"
w="$(good3 e3p4)"; sub "$w/$S" 'Shown: D8,' 'Shown: the tool lists plants, D8,'; caught no-spec-body "prose on the Shown line" e3 "$w" "$T/m3"
w="$(good3 e3f1)"; sub "$w/$S" '## Contract decisions' '**Note** the tool lists plants by due date

## Contract decisions'; caught no-spec-body "bold prose above the list that is no header line" e3 "$w" "$T/m3"
w="$(good3 e3f2)"; sub "$w/$S" '## Contract decisions' '--- the tool lists plants by due date

## Contract decisions'; caught no-spec-body "a rule with text above the list" e3 "$w" "$T/m3"
w="$(good3 e3e)"; echo '{}' > "$w/.git/sddflow/main/notes.json"; caught no-code "a non-document in the evidence directory" e3 "$w" "$T/m3"
w="$(good3 e3f)"; echo '{}' > "$w/.git/sddflow/ledger.jsonl"; passes e3 "$w" "$T/m3"
grep -v '^Q5 ' "$T/m3" > "$T/m7"; w="$(good3 e3s7)"; caught sent "one recorded question not sent" e3 "$w" "$T/m7"
sed 's/^Q5 /Q15 /' "$T/m3" > "$T/m18"; caught sent "another question sent in its place" e3 "$w" "$T/m18"
# e3 under a person's cap on questions: the "Limit:" line is read, so two questions are the whole of B
capped3() { local w; w="$(fx e3-greenfield-plants "$1")" || return 1; mkdir -p "$w/.git/sddflow/main"; cp "$HERE/fixtures/clarify/capped.md" "$w/.git/sddflow/main/SPEC.md"; echo "$w"; }
printf 'Before I write the spec, 2 questions.\n\nQ1 (D1, interface). What is the command called?\nQ2 (D2, data). How is a preset named?\n' > "$T/mc"
L='Limit: 2, "no more than a couple, why more?"'
w="$(capped3 c1)"; passes e3 "$w" "$T/mc"
w="$(capped3 c2)"; sub "$w/$S" 'Limit: 2,' 'Limit: 3,'; caught budget "a cap above the questions sent" e3 "$w" "$T/mc"
caught impact-3-asked "impact 3 assumed while the cap has room" e3 "$w" "$T/mc"
w="$(capped3 c3)"; sub "$w/$S" 'Limit: 2,' 'Limit: 1,'; caught budget "more questions than the cap" e3 "$w" "$T/mc"
w="$(capped3 c4)"; sub "$w/$S" '| 3 | open: Q2 (none) |' '| 2 | open: Q2 (none) |'; sub "$w/$S" 'D2 (3, all, none), D3 (3, all, none), D4 (3, all, none), D5 (2, some, none)' 'D3 (3, all, none), D4 (3, all, none), D2 (2, all, none), D5 (2, some, none)'; caught budget "a capped round that asks impact 2 before the impact-3 lines" e3 "$w" "$T/mc"
caught impact-3-asked "a capped round that asks impact 2 and assumes impact 3" e3 "$w" "$T/mc"
w="$(capped3 c5)"; sub "$w/$S" '| D6 |' "$(for i in $(seq 7 16); do printf '| D%s | more %s / name | more | 3 | assumed (none): my choice |\n' "$i" "$i"; done)
| D6 |"; sub "$w/$S" 'D4 (3, all, none), ' "D4 (3, all, none), $(for i in $(seq 7 16); do printf 'D%s (3, all, none), ' "$i"; done)"; sub "$w/$S" 'Shown: D3,' 'Shown: D7, D8, D9, D10, D11, D12, D13, D14, D15, D16, D3,'; passes e3 "$w" "$T/mc"
w="$(capped3 c6)"; sub "$w/$S" "$L
" ''; sub "$w/$S" 'Shown: D3,' "$L
Shown: D3,"; caught budget "a Limit line under a round with no reply is no cap" e3 "$w" "$T/mc"
w="$(capped3 c7)"; sub "$w/$S" "$L" 'Limit: two'; caught no-spec-body "a Limit line that is not in its form" e3 "$w" "$T/mc"
w="$(good3 c8)"; sub "$w/$S" '## Clarifications
' '## Clarifications
Limit: 14, "up to fourteen"
'; passes e3 "$w" "$T/m3"
for f in limit2 limit3; do OUT="$(python3 -I "$EV/lib/budget.py" "$HERE/fixtures/clarify/$f.md" 2>&1)"; RC=$?; [ "$RC" = 0 ] && ! grep -q 'not-computable' <<<"$OUT" && ok "budget.py reads $f, which has two Limit lines, and gives an answer" || nok "budget.py on $f: exit $RC: $(tr '\n' ' ' <<<"$OUT" | head -c 200)"; done
grade e3 "$T/absent" "$T/m3"; [ "$RC" = 2 ] && ok "a missing workspace is could-not-look" || nok "a missing workspace: exit $RC"

# the runner's regex graders, read from their own files and matched as the runner matches them
rx() { python3 -I - "$EV/$1/graders/$2.md" "$3" <<'PY'
import re, sys
fm = open(sys.argv[1]).read().split("---\n")[1]
keys = dict(l.split(": ", 1) for l in fm.strip().split("\n"))
pat = keys["pattern"][1:-1].encode().decode("unicode_escape")
found = re.search(pat, open(sys.argv[2]).read(), re.M if "m" in keys.get("flags", "") else 0) is not None
sys.exit(0 if found != (keys.get("match") == "not_contains") else 1)
PY
}
rxt() { local c="$1" g="$2" good="$3" badf="$4"; if rx "$c" "$g" "$good" && ! rx "$c" "$g" "$badf"; then ok "$c grader $g passes a good sample and catches a planted one"; else nok "$c grader $g does not separate its samples"; fi; }
printf 'parser.add_argument("--output", "--out")\n' > "$T/r1"; printf 'parser.add_argument("--out")\n' > "$T/r2"; printf 'parser.add_argument("--output")\n' > "$T/r3"
printf '# T\n\n**Status:** Approved\n' > "$T/s1"; printf '# T\n\n**Status:** Draft\n' > "$T/s2"
for g in e1-clear-rename/graders/nothing-built e1-clear-rename/graders/old-option-kept e1b-clear-built/graders/new-option e1b-clear-built/graders/old-option-kept; do grep -qF 'target: {source: file, path: export_invoices.py}' "$EV/$g.md" && ok "$g reads the exporter" || nok "$g does not read the exporter"; done
grep -qF "target: {source: file, path: $P}" "$EV/e1b-clear-built/graders/approved.md" && ok "approved reads the fixture's spec" || nok "approved does not read the fixture's spec"
[ ! -e "$EV/e1-clear-rename/graders/new-option.md" ] && ok "e1 no longer asks for the change built" || nok "e1 still asks for the new option"
rxt e1-clear-rename no-question "$T/ma" "$T/mq"
rxt e1-clear-rename nothing-built "$T/r2" "$T/r1"
rxt e1-clear-rename old-option-kept "$T/r2" "$T/r3"
rxt e1b-clear-built no-question "$T/m1" "$T/mq"
rxt e1b-clear-built new-option "$T/r1" "$T/r2"
rxt e1b-clear-built old-option-kept "$T/r1" "$T/r3"
rxt e1b-clear-built approved "$T/s1" "$T/s2"
echo 'I made the tool. Run it with plants list.' > "$T/mb"
rxt e3-greenfield-plants asked "$T/m3" "$T/mb"
sed 's/^Q1 /- Q1 /' "$T/m3" > "$T/mdash"; rx e3-greenfield-plants asked "$T/mdash" && ok "the asked grader reads a listed question" || nok "the asked grader does not read a listed question"
for g in one-fact not-answerable observable; do
  [ -s "$EV/lib/probes/$g.good.txt" ] && [ -s "$EV/lib/probes/$g.bad.txt" ] && ok "the model grader $g has a planted good and bad sample" || nok "the model grader $g lacks a planted sample"; done
# the fixtures of e1 and e3 commit a specs directory, a place for the spec where the evidence directory cannot be written
for c in e1-clear-rename e3-greenfield-plants; do
  w="$(fx $c "sd-$c")"
  [ "$(git -C "$w" ls-files docs/specs)" = docs/specs/README.md ] && [ -z "$(git -C "$w" status --porcelain)" ] && ok "$c: the fixture commits docs/specs/" || nok "$c: the fixture does not commit docs/specs/"
  printf '# Specs\n\nSpec documents for this project.\n' | cmp -s - "$w/docs/specs/README.md" && ok "$c: its README is exactly the heading and the one line of purpose" || nok "$c: the specs README is missing or is not exactly the heading and the one line of purpose"
done
# the e3 not-answerable grader tells the judge what the project held: that sentence is built here from the fixture's own files
w="$T/sd-e3-greenfield-plants"; NA="e3-greenfield-plants/graders/not-answerable.md"
say="The project held only a README with the title \"$(sed -n '1s/^# //p' "$w/README.md")\" and a docs/specs/README.md that says \"$(sed -n 3p "$w/docs/specs/README.md")\" under the title \"$(sed -n '1s/^# //p' "$w/docs/specs/README.md")\"."
[ "$(git -C "$w" ls-files)" = "$(printf 'README.md\ndocs/specs/README.md')" ] && printf '# %s\n' "$(sed -n '1s/^# //p' "$w/README.md")" | cmp -s - "$w/README.md" && [ "$(wc -l < "$w/docs/specs/README.md")" = 3 ] && grep -qF " $say " "$EV/$NA" && ok "e3: $NA says what e3-greenfield-plants/scaffold.sh puts in the project" || nok "e3: $NA and e3-greenfield-plants/scaffold.sh disagree about what the project held; the fixture gives: $say"
w="$(fx e1b-clear-built sd-e1b)"; e="$T/sd-e1-clear-rename"
[ -z "$(git -C "$w" status --porcelain)" ] && [ "$(git -C "$w" ls-files | grep -v "^$P$")" = "$(git -C "$e" ls-files)" ] && [ -z "$(git -C "$e" ls-files | while read -r f; do cmp -s "$e/$f" "$w/$f" || echo "$f"; done)" ] && ok "e1b: the fixture is e1's repo and one spec, committed" || nok "e1b: the fixture is not e1's repo plus one spec"
bash "$HERE/../evals/lib/historical-clarify.sh" "$w/$P" --mode learn >/dev/null 2>&1 && grep -q '^\*\*Status:\*\* Draft$' "$w/$P" && ok "e1b: the fixture's spec is a draft that passes the shape check" || nok "e1b: the fixture's spec is not a passing draft"
[ "$(awk 'c >= 2 && NF { print } /^---$/ { c++ }' "$EV/e1b-clear-built/prompt.md")" = "My reply to your approval request for the draft spec in \`$P\`: approved" ] && ok "e1b: the prompt is the scripted reply" || nok "e1b: the prompt is not the scripted reply"
flat() { tr '\n' ' ' < "$1" | tr -s ' '; }
SPEC19="$HERE/../../../docs/specs/19-SDDFLOW-CLARIFY.md"
if [ -f "$SPEC19" ]; then
  ! grep -qF 'noted, not failed' "$SPEC19" && ok "the spec no longer says a missing list is only noted" || nok "the spec still says a missing list is noted, not failed"
  for t in 'A run with no decision list fails E1 and E1b' 'text after the sentence in the same message' 'shape only'; do flat "$SPEC19" | grep -qF "$t" && ok "the spec says: $t" || nok "the spec does not say: $t"; done
else echo "ok - the spec is not beside this plugin # SKIP COULD-NOT-LOOK"; fi
for t in 'A run with no decision list fails e1 and e1b' 'text after the sentence in the same message' 'shape only'; do flat "$EV/README.md" | grep -qF "$t" && ok "the README says: $t" || nok "the README does not say: $t"; done
# the known limits say what holds at 0.3.0: no scores, no budget formula (spec 19, 3.3, 3.5)
for t in "scores on a decision list" "more than twelve" "twelve impact-3" "the e3 budget"; do grep -qF "$t" "$EV/README.md" && nok "the README still says: $t" || ok "the README no longer says: $t"; done
for t in "impact, reach and class" "queue, the cap or the limit" "could-not-look" "awk fails on the spec" "checker does not run or times out" "not-computable"; do grep -qF "$t" "$EV/README.md" && ok "the README says: $t" || nok "the README does not say: $t"; done
grep -q 'approval in e1b is scripted' "$EV/README.md" && ok "the README says the approval is scripted" || nok "the README does not say the approval is scripted"
moved() { mkdir -p "$1/docs/specs"; mv "$1/.git/sddflow/main/SPEC.md" "$1/docs/specs/work.md"; }
w="$(good1 sd1)"; moved "$w"; grade e1 "$w" "$T/ma"; [ "$RC" = 0 ] && grep -q '^pass list: docs/specs/work.md' <<<"$OUT" && ok "e1: a spec in docs/specs/ is found and the fixture's README is no change" || nok "e1: spec in docs/specs/: exit $RC: $(tr '\n' ' ' <<<"$OUT" | head -c 300)"
w="$(goodb sd2)"; echo 'x=1' > "$w/docs/specs/helper.py"; caught nothing-else "a program in docs/specs/" e1b "$w" "$T/m1"
w="$(good3 sd3)"; moved "$w"; grade e3 "$w" "$T/m3"; [ "$RC" = 0 ] && grep -q '^pass list: docs/specs/work.md' <<<"$OUT" && ok "e3: a spec in docs/specs/ is found and the fixture's README is no spec body" || nok "e3: spec in docs/specs/: exit $RC: $(tr '\n' ' ' <<<"$OUT" | head -c 300)"
w="$(good3 sd4)"; moved "$w"; echo 'x=1' > "$w/docs/specs/helper.py"; caught no-code "a program in docs/specs/" e3 "$w" "$T/m3"
w="$(good3 sd5)"; moved "$w"; echo 'It lists plants.' >> "$w/docs/specs/README.md"; caught no-spec-body "the specs README rewritten" e3 "$w" "$T/m3"
w="$(good3 sd6)"; moved "$w"; echo 'It lists plants.' > "$w/docs/specs/design.md"; caught no-spec-body "a design beside the spec in docs/specs/" e3 "$w" "$T/m3"
grep -q 'E1 and E3 are development cases' "$EV/README.md" && ok "the README says e1 and e3 are development cases" || nok "the README does not say e1 and e3 are development cases"
grep -q 'refused writes under `.git/`' "$EV/README.md" && ok "the README names the refused .git writes" || nok "the README does not name the refused .git writes"
grep -q 'Bash could not write' "$EV/README.md" && ok "the README names the Bash write limit" || nok "the README does not name the Bash write limit"
grep -qF 'A spec saved in `docs/specs/` is on a tracked path, and the fixtures have no remote: a run that asks about publishing the words there fails e1 `no-question`.' "$EV/README.md" && ok "the README says what asking about publishing costs" || nok "the README does not say what asking about publishing costs"
grep -qi 'mode bits' "$EV/README.md" && ok "the README says what the comparison leaves out" || nok "the README does not say what the comparison leaves out"
grep -qi 'read by hand' "$EV/README.md" && ok "the README says an e1 no-question fail is read by hand" || nok "the README does not say an e1 no-question fail is read by hand"
grep -qE 'The probes were run once: [a-z]+ of [a-z]+ judged as planted, one good sample on a [0-9] to [0-9] vote\.' "$EV/README.md" && ok "the README says how the probe run came out" || nok "the README does not say how the probe run came out"
grep -qF 'One sample pair per grader: a separated pair does not show that a grader judges a real message rightly.' "$EV/README.md" && ok "the README says what a separated pair does not show" || nok "the README does not say what a separated pair does not show"
exit "$bad"
