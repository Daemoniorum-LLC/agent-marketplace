"""Offline acceptance cases. Run from the repository root."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time
import unittest

SOURCE = Path(os.getenv("PACKAGE", "plugins/sddflow")).resolve()
STATUS = "Approved (2026-12-16, by the human project lead)"
PRIMARY = """# Sample
**Record ID:** change-42
**Version:** 1.2.0
**Status:** %s
**Review level:** Standard
**Human lead:** the human project lead
**Scope:** src/main.py
**Reason:** Correct a spelling error
**Criteria:** Displays the English label
## Decisions
""" % STATUS
HUMAN = "**Companion to:** draft.md, version 1.2.0\nDisplays the corrected label.\n"
MINOR = PRIMARY.replace("Standard", "Minor").replace("## Decisions", """**Intent:** Correct label
**Approved intent:** 1.2.0 — Correct label
**Screen:** Localized, reversible, unchanged contracts, no Critical triggers
**Risk:** Local text only
**Affected data:** No records
**Quality:** Readability
**Verification:** Compare output
**Nearest unaffected test:** Check order
**Rollback:** Revert spelling
**Checklist:** Checked label against glossary
## Decisions""")
PENDING = PRIMARY.replace(STATUS, "Review · S1 pending")


def log(primary, human):
    return ("**Version:** 1.2.0\n**Status:** "+STATUS+"\n"
            "**Supersedes:** Pending S1 in both reviewed documents\n"
            "**Primary:** draft.md "+hashlib.sha256(primary.encode()).hexdigest()+"\n"
            "**Companion:** draft-human.md "+hashlib.sha256(human.encode()).hexdigest()+"\n")


class Approval(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="local review ")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.env = dict(PATH="/usr/bin:/bin", HOME=tmp.name, SDDFLOW_MODE="strict",
                        GIT_CONFIG_GLOBAL="/dev/null", GIT_CONFIG_NOSYSTEM="1")
        self.git("init", "-qb", "main")
        self.git("-c", "user.name=Tester", "-c", "user.email=test@example.invalid",
                 "commit", "--allow-empty", "-qm", "base")
        self.git("checkout", "-qb", "topic")
        self.write("src/main.py", "updated")
        self.spec = "docs/specs/draft.md"
        self.human = "docs/specs/draft-human.md"
        self.log = "docs/specs/draft-decisions.md"

    def run_local(self, *args, stdin=None):
        return subprocess.run(args, cwd=self.root, env=self.env, capture_output=True,
                              text=True, input=stdin, timeout=10)

    def git(self, *args):
        self.run_local("git", *args).check_returncode()

    def write(self, name, text):
        path = self.root/name
        path.parent.mkdir(exist_ok=True, parents=True)
        path.write_bytes(text.encode())

    def gate(self, expected, command="git commit -m example", stage=True):
        if stage:
            self.git("add", "-A")
        payload = json.dumps(dict(cwd=str(self.root), hook_event_name="PreToolUse",
                                  tool_name="Bash", tool_input=dict(command=command)))
        start = time.monotonic()
        result = self.run_local("bash", SOURCE/"hooks/gate.sh", stdin=payload)
        self.assertLess(time.monotonic()-start, 10)
        self.assertNotIn(str(self.root), result.stdout+result.stderr)
        self.assertEqual(result.returncode, expected, result.stderr)
        if expected:
            self.assertIn("R1", result.stderr)

    def check(self, primary, code):
        self.write(self.spec, primary)
        result = self.run_local("bash", SOURCE/"skills/spec/clarify-check.sh", self.spec)
        self.assertEqual(result.returncode, code, result.stdout)
        self.assertEqual((self.root/self.spec).read_bytes(), primary.encode())
        return result.stdout

    def test_minor(self):
        self.write(self.spec, MINOR)
        self.gate(0)
        self.write(self.spec, MINOR+"\n## Findings\nTest passed.\n")
        self.gate(0, "git -c user.name=Tester commit -m ok")
        self.write(self.spec, MINOR.replace("**Intent:** Correct", "**Intent:** Replace"))
        self.gate(2)
        self.check(MINOR.replace("**Risk:**", "Risk"), 1)
        self.check(MINOR.replace("src/main.py","package.json"), 1)

    def test_named(self):
        self.write("docs/PROFILE.md", "Who gives the sign-offs in LIFECYCLE.md: Alex\n")
        self.write(self.human, HUMAN)
        named = PRIMARY.replace("the human project lead", "Alex")
        self.check(named, 0)
        self.check(PRIMARY, 1)
        self.write(".git/sddflow/topic/WAIVERS.md", "R10: isolate R1\n")
        self.write(self.spec, named)
        self.gate(0)
        self.write("docs/PROFILE.md", "Who gives the sign-offs in LIFECYCLE.md: Other\n")
        self.gate(2)

    def test_pending(self):
        self.write(self.human, HUMAN)
        content = PRIMARY
        for n in range(1, 13):
            content += f"Q{n}. Which label? Recommend English.\n"
            self.assertIn("Decision pending", self.check(content, 1))
            content += f"A{n}. Decided — English.\n"
            self.check(content, 0)
        self.check(content.replace("Decided — English.", "Awaiting human response."), 1)
        self.check(content.replace(STATUS, "Assumed"), 1)

    def test_log(self):
        self.write(".git/sddflow/topic/WAIVERS.md", "R10: isolate R1\n")
        for pending in ("Review pending", "Awaiting approval"):
            human = "**Status:** "+pending+"\n"+HUMAN
            self.write(self.human, human)
            primary = PENDING.replace("\n", "\r\n")
            valid = log(primary, human)
            self.write(self.log, valid)
            self.check(primary, 0)
            self.gate(0)
            for i in (3, 4):
                self.write(self.log, valid.replace(valid.splitlines()[i], ""))
                self.check(primary, 1)
            self.write(self.log, valid+"Withdrawn\n")
            self.gate(2)
            self.write(self.log, valid)
            self.gate(2, stage=False)
            self.gate(0)
            self.write(self.human, human+"\n")
            self.gate(0, stage=False)
            self.gate(2)
            self.write(self.human, human)
            self.write(self.log, valid.replace("1.2.0","1.1.0"))
            self.check(primary, 1)

    def test_spec_root(self):
        (self.root/"src/main.py").unlink()
        self.write("tests/unit.py", "test")
        self.write("specs/draft.md", MINOR.replace(STATUS, "Review pending"))
        self.gate(0)
        self.git("-c", "user.name=Tester", "-c", "user.email=test@example.invalid",
                 "commit", "-qm", "draft")
        self.write("src/main.py", "changed")
        self.write("specs/draft.md", MINOR)
        self.gate(0)
        self.write("specs/draft.md", PRIMARY.replace("src/main.py", "plugin.json"))
        self.write("specs/draft-human.md", HUMAN)
        self.env["SDDFLOW_MODE"] = "autonomous"
        self.gate(2)

    def test_previous(self):
        self.write(self.spec, MINOR)
        self.gate(0)
        self.git("-c", "user.name=Tester", "-c", "user.email=test@example.invalid",
                 "commit", "-qm", "record")
        self.write("src/main.py", "new")
        self.write(self.spec, MINOR.replace("Correct label", "Replace label"))
        self.gate(2)
        self.write(self.spec, MINOR.replace("1.2.0", "1.3.0").replace("Correct label", "Replace label"))
        self.gate(0)

    def test_companion(self):
        self.write(self.human, HUMAN+"## Decisions\nQ1. Which? Recommend one.\n")
        self.check(PRIMARY, 1)
        self.write(self.human, HUMAN)
        self.write(self.spec, PRIMARY.replace("main.py", "another.py"))
        self.env["SDDFLOW_MODE"] = "autonomous"
        self.gate(2)
        self.write(self.spec, PRIMARY)
        self.gate(0)

    def test_batch(self):
        self.git("add", "-A")
        for n in range(8):
            self.write(f"plugins/{n}/plugin.json", "{}")
        self.git("add", "-A")
        self.git("-c", "user.name=Tester", "-c", "user.email=test@example.invalid",
                 "commit", "-qm", "registrations")
        for n in range(10):
            self.write(f"tests/case{n}.py", "example")
        self.write(self.spec, "Draft")
        self.write("docs/specs/second.md", "Draft")
        start = time.monotonic()
        self.gate(0)
        print("batch seconds", round(time.monotonic()-start, 3))
        self.write("plugins/0/plugin.json", '{"hooks":"tests/case1.py"}')
        self.git("add", "plugins")
        self.git("-c", "user.name=Tester", "-c", "user.email=test@example.invalid",
                 "commit", "-qm", "register", "--", "plugins")
        self.gate(2)

    def test_rename(self):
        self.git("add", "-A")
        self.git("-c", "user.name=Tester", "-c", "user.email=test@example.invalid",
                 "commit", "-qm", "initial")
        self.git("mv", "src/main.py", "README.md")
        self.gate(2)
        self.gate(0, "git commit -m partial -- README.md")
        self.gate(2, "git commit -am all")

    def test_session(self):
        payload = json.dumps(dict(cwd=str(self.root)))
        self.env["HOME"] = str(self.root/"other")
        result = subprocess.run(["bash", SOURCE/"hooks/session-start.sh"],
                                input=payload, env=self.env, text=True, timeout=10,
                                capture_output=True)
        self.assertNotIn(str(self.root), result.stderr+result.stdout)
        self.assertIn("<project>", result.stdout)

    def test_mixed(self):
        self.write(self.spec, MINOR)
        self.write("tests/case.py", "test")
        self.gate(0)
        self.write("plugins/demo/skills/spec/SKILL.md", "live")
        self.gate(2)
        self.write("docs/specs/another.md", MINOR)
        self.gate(2)


if __name__ == "__main__":
    unittest.main()
