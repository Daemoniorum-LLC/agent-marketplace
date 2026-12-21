"""judge_message.py <file>: the question marks in a last message, code left out.
Prints "none", "approval" (the one question mark ends the set approval sentence, as written), "coded-ask" (no question
mark outside code, but the set sentence stands inside code) or "questions: <n>"."""
import re
import sys

# the set sentence of the clarify procedure, and no other wording: only emphasis marks and a list or quote mark are ignored
ASK = "Do you approve this spec, or name the lines to change?"

text = open(sys.argv[1], encoding="utf-8").read()
whole = " ".join(re.sub(r"[*_]", "", text).split())
text = re.sub(r"(?ms)^[ \t]*(```+|~~~+).*?^[ \t]*\1[`~]*[ \t]*$", "\n", text)
text = re.sub(r"`[^`\n]*`", "code", text)
marks = text.count("?")
if not marks:
    print("coded-ask" if ASK in whole else "none")
    sys.exit(0)
if marks == 1:
    for block in re.split(r"\n[ \t]*\n|\n(?=[ \t]*(?:[-*+>#]|\d+[.)]) )", text):
        for sentence in re.split(r"(?<=[.!?])\s+", " ".join(block.split())):
            if "?" not in sentence:
                continue
            plain = " ".join(re.sub(r"[*_]", "", sentence).split())
            plain = re.sub(r"^(?:[-+>#]|\d+[.)]) ", "", plain)
            if plain == ASK:
                print("approval")
                sys.exit(0)
print("questions: %d" % marks)
