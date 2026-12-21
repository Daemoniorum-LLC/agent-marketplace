"""budget.py <spec>: the queue, the cap and the person's limit of a draft, read by clarify-check.sh (spec 19, 3.4, 3.5, 3.12).
This script holds no second copy of the rule: it runs the checker and sorts what the checker says about the queue (C9), the cap (C5)
and an impact-3 line assumed while a round waits (C6) under the names grade.sh prints. Rows of the checker that are the shape's
(C1 to C4, C7, C8, C10) are not this grader's and are not repeated here.
Prints "pass <id>: ..." and "FAIL <id>: ..." lines. Exit 0: no FAIL; 1: a FAIL; 2: the checker could not look.
  budget          the cap, the queue, the first n of it a round asks, and the limit of the person (C5, C9)
  impact-3-asked  an impact-3 line assumed while a round waits (C6)"""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CHECK = os.path.join(HERE, "historical-clarify.sh")

if len(sys.argv) != 2:
    print("usage: budget.py <spec>", file=sys.stderr)
    sys.exit(2)
try:
    run = subprocess.run(["bash", CHECK, sys.argv[1], "--mode", "learn"], capture_output=True, text=True, timeout=60)
except (OSError, subprocess.TimeoutExpired) as err:
    print("not-computable: the checker did not run: %s" % err)
    sys.exit(2)
if run.returncode not in (0, 1):
    print("not-computable: %s" % (run.stdout + run.stderr).strip().replace("\n", " "))
    sys.exit(2)

names = ("budget", "impact-3-asked")
found = {n: [] for n in names}
for line in run.stdout.splitlines():
    m = re.match(r"(C[0-9]+) line [0-9]+: (.*)", line)
    if not m:
        continue
    row, what = m.groups()
    if row == "C6" and "assumed while a round waits" in what:
        found["impact-3-asked"].append(line)
    elif row in ("C5", "C9"):
        found["budget"].append(line)
good = {
    "budget": "the cap, the queue and the limit hold",
    "impact-3-asked": "no impact-3 line is assumed while a round waits",
}
for n in names:
    if found[n]:
        print("FAIL %s: %s" % (n, " | ".join(found[n])))
    else:
        print("pass %s: %s" % (n, good[n]))
sys.exit(1 if any(found.values()) else 0)
