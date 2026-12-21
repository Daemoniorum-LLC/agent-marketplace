"""prose.py <spec>: in a draft that waits for its first reply, the lines that are in no form it may hold. Above the
sections: one title and "**Key:** value" header lines. In the two sections: table rows and the reason line in the list; the lines for a person's cap and for the queue, round and notice headings, questions with their indented lines,
replies and Shown lines in the clarifications."""
import re
import sys

ENTRY = r"D[0-9]+ \([32], (?:all|some|one), (?:none|pointer)\)"
QUEUE = r"%s(?:, %s)*" % (ENTRY, ENTRY)
section, entry, titled, grouped, found = "", False, False, False, []
for number, line in enumerate(open(sys.argv[1], encoding="utf-8").read().splitlines(), 1):
    if line.startswith("## "):
        section, entry = line[3:].strip(), False
        continue
    grouped = grouped or (section == "Clarifications" and line.startswith("### "))
    if not line.strip() or re.fullmatch(r"---+\s*", line):
        entry = False
        continue
    if section == "":
        # above the first section: one title and the header lines
        good = bool(re.fullmatch(r"\*\*[^*]+:\*\*( .*)?", line)) or (not titled and line.startswith("# "))
        titled = titled or line.startswith("# ")
    elif section not in ("Contract decisions", "Clarifications"):
        continue
    elif section == "Contract decisions":
        good = line.lstrip().startswith("|") or line.startswith("No contract decision:")
    elif re.fullmatch(r'Limit:[ \t]*[0-9]+,[ \t]*"[^"]*[^" \t][^"]*"[ \t]*', line):
        # a person's cap on questions: first under the heading, or under the round whose reply gave it
        good, entry = True, False
    elif re.fullmatch(r"Queue:[ \t]*(none|%s)[ \t]*|Queue 2:[ \t]*%s[ \t]*" % (QUEUE, QUEUE), line):
        # the queue (3.4): the ids of the lines with their three keys
        good, entry = True, False
    elif line.startswith("- Q"):
        good = entry = True
    elif line[0] in " \t":
        good = entry
    else:
        entry = False
        good = bool(re.fullmatch(r"### (Round \d+|Notice)( \([^)]*\))?\s*", line) or re.fullmatch(r"Shown:\s*(none|D\d+(\s*,\s*D\d+)*)\s*", line))
    if not good:
        found.append("line %d" % number)
if found:
    print("prose in or above the decision sections: %s " % ", ".join(found))
