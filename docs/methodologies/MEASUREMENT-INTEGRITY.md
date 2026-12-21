# Measurement Integrity

**Version:** 2.1.4
**Status:** Public Domain
**Authors:** Claude (Opus 5) + Human
**Date:** 2026-12-21
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

Measurement Integrity is the practice of establishing that a check **actually
examined what you believe it examined**, and that it is **capable of failing**,
before its result is treated as evidence.

It answers a question orthogonal to the rest of the kit. Agent-TDD
(`AGENT-TDD.md`) asks what a test should assert. Live E2E Verification
(`LIVE-E2E-VERIFICATION.md`) asks where it runs and against what. Compliance
Audits (`COMPLIANCE-AUDITS.md`) ask whether the implementation matches the spec.
All three assume the instrument works. This document does not.

A check can be well-designed by every other standard in this kit and still
report a confident pass having measured **nothing at all**.

---

## 1. Philosophy

### 1.1 Core Principle

**A failing instrument and a passing subject produce the same output.**

`LIVE-E2E-VERIFICATION.md` §1.1 establishes that green tests prove internal
consistency, not that the thing works. This document takes the prior step:
before asking what a green light proves, establish that the light is wired to
anything.

The defect is not that checks are wrong. Wrong checks are discovered quickly,
because their answers conflict with reality. The defect is that checks **fail
silently, and silence is indistinguishable from success**:

| the instrument did this | it reported |
|---|---|
| iterated zero items | "0 failures" |
| errored, with stderr suppressed | "nothing found" |
| read the exit code of a pipe's last stage | "exit 0" |
| matched a glob against the wrong directory | a pass rate for a subset of the suite |
| ran a binary built from different source | a clean baseline |
| queried a pattern that matches no refs | "enforcement: active" |

Each example shows how the check itself can mislead a reader even when
the system under test behaves correctly.

### 1.2 Why This Is Not Covered By Testing The Tests

A test of the instrument is itself an instrument. The regress terminates not in
more tests but in a **positive control**: a run where the correct answer is known
to be *failure*, performed with the same instrument, immediately before or after
the run whose answer you intend to trust.

This is the discipline experimental science already uses, and for the same
reason: an assay that cannot distinguish the sample from the blank has not
measured the sample.

---

## 2. The Four Questions

Before a result becomes evidence, answer all four. Each maps to a distinct real
failure; none subsumes another.

### 2.1 Can it fail? — the must-fail probe

**Run the check against a case you know is bad, and confirm it goes red.**

An active rule can match none of the resources it should protect. For
example, a branch rule may use a pattern that misses its intended branch.
Probe the **real rule** with a throwaway branch in the repository it
protects. Choose a branch name its pattern is meant to match. Attempt a
prohibited update on that branch and verify that this rule caused the
refusal. A copy of the rule in another repository tests a different setup.

The probe must be run **with the same invocation** as the real check. A probe
run from a different directory, against a different binary, or through a
different wrapper tests a different instrument.

### 2.2 What did it count? — assert the denominator

**A pass rate is meaningless without the size of the corpus it ran over.**

Suppose a runner discovers tests with relative file patterns. Starting
in a subdirectory can silently restrict the run to a single category.
Repeating the same command on a baseline can produce the same incomplete
result. Compare the discovered IDs against an independent inventory of
the planned tests before reporting a pass rate.

> **An identical result from a control does not validate a measurement. It is
> equally consistent with both runs being broken.**

Record the count the instrument discovered, compare it to the count you expect,
and treat a mismatch as a failed run rather than a finding. A suspiciously round
or suspiciously perfect number — `0 failures`, `100%`, exactly the limit of a
paginated API — is the tell.

### 2.3 Could it have errored? — never suppress a measurement's stderr

`2>/dev/null` on a command whose *output* is your evidence converts an error into
an empty result, and an empty result into a conclusion.

For example, a file search can reject a time expression. If its diagnostic
is discarded, the empty output may look like evidence that a job stopped
writing files. Check the search status and confirm that it finds a known
recent file before drawing that conclusion.

Suppress stderr only where noise is expected *and* the exit code is checked
separately. If the output is the evidence, capture stderr and treat any content
as a failed measurement.

### 2.4 Is this the artifact I think it is? — identity before result

**Source, binary, branch, working directory and configuration are five
independent things, and any one of them can be the wrong one.**

- Compare the binary's stamped commit with the intended revision. A
  checkout can still contain a build from an earlier commit.
- Verify both refs before drawing conclusions from a branch comparison.
- Check which image actually booted before attributing a fault to a build.
- A detached checkout may report only `HEAD`. Record the full commit ID.
- Compare a local branch with the intended remote revision. Matching names
  can hide a stale local ref.

Report the artifact identity alongside the outcome. For example, a test
report can give the build ID, its verified source revision and the number
of tests passed out of the independently established total.

---

## 3. Structural Rules

Each rule addresses a way a broken check can report success.

### 3.1 Read an exit code bare

```sh
cmd | tail -5          # $? is tail's status, and tail almost always succeeds
echo "rc=$?"           # reports 0 for a command that failed
```

Capture the status immediately, before any pipe, and inspect the output
separately:

```sh
cmd > out.log 2>&1
rc=$?                  # bare, immediate
tail -5 out.log
```

### 3.2 The check must be able to change what happens next

A check is effective only if its result can stop the next action.
A script that prints a refusal and then continues has left the action
unprotected.

Gate first, in a separate step, and read the gate's answer before acting.

### 3.3 Know the shell you are in

Word splitting, array syntax and parameter modifiers differ between shells, and
the difference is silent.

```zsh
for f in $FILES; do ... done    # zsh: ONE iteration, $FILES is one word
```

The loop can treat an entire list as one item, parse no valid files and
report zero failures. Split explicitly with `while IFS= read -r` over a
file or the shell's own splitting form. Assert the iteration count (§2.2).

### 3.4 An assertion about the child does not constrain the parent

A guard that validates a child's environment cannot establish the
supervisor's configuration. Check which process a guard will affect
before letting it stop a process tree.

Name the subject of every assertion explicitly.

### 3.5 Absence of evidence is produced by broken queries

A uniform negative — every item failing, nothing found anywhere, zero matches
across a whole tree — is more often a broken query than a true finding. Before
reporting it, run the query against a case that **must** match (§2.1).

---

## 4. Reporting

A result is reported with the conditions that make it checkable:

1. **What ran** — the exact invocation, including working directory.
2. **What it ran against** — artifact identities and commits (§2.4).
3. **How much it examined** — the discovered count against the expected (§2.2).
4. **Evidence it can fail** — the must-fail probe, or an explicit statement that
   none was run (§2.1).

A claim that omits these is a claim, not a measurement. This applies with equal
force to results reported *by* an agent and results reported *to* one: a model's
completion report, its commit, and its exit code are three claims, not three
proofs.

### 4.1 Reporting a corrected measurement

When a faulty check has already informed a decision, state what it
actually measured and how you corrected it. For example, “The earlier
run covered only the current directory. We repeated it from the project
root and verified the discovered tests against the full inventory.”
Include the corrected result and its denominator.

---

## 5. Relationship To The Rest Of The Kit

| Document | Its question | Left to this document |
|---|---|---|
| `AGENT-TDD.md` | What should the test assert? | Did the test execute over the intended corpus? |
| `LIVE-E2E-VERIFICATION.md` | Where does it run, against what? | Is the thing it ran the artifact you named? |
| `COMPLIANCE-AUDITS.md` | Does implementation match spec? | Can the audit's own query fail? |
| `CODE-REVIEW.md` | Is the diff correct before it ships? | Was the evidence in the review measured or asserted? |
| `PROJECT-COORDINATION.md` | What did we learn? | A false pass is a lesson with no failure attached to it. |
| `QUALITY-ATTRIBUTES.md` | Does it meet its target? | A budget or growth result reports §4's four items plus the workload and environment it ran at (`QUALITY-ATTRIBUTES.md` §3); a result without them cannot be compared with its target. |

**Measurement integrity is a precondition for trusting any result.**
Ask the four questions before relying on it. A test can pass
every assertion it executes while measuring the wrong artifact or
omitting part of the intended workload.

---

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-09-17 | Adopted into the canonical set. |
| 1.0.1 | 2026-10-08 | Added the License and Revision History sections. |
| 2.0.0 | 2026-12-13 | Public edition: names no organization, platform or product as a requirement; tool bindings move to the project's adoption profile (ADOPTING.md). This document needed no binding changes; version aligned with the public kit. |
| 2.1.0 | 2026-12-13 | §5: a row for `QUALITY-ATTRIBUTES.md`: a budget or growth result reports §4's four items plus its workload and environment. |
| 2.1.1 | 2026-12-13 | "This canon" and the §5 heading say "kit". |
| 2.1.2 | 2026-12-15 | Use a fictional compiler label in the artifact identity example. |
| 2.1.3 | 2026-12-15 | Update the project coordination reference. |
| 2.1.4 | 2026-12-21 | Generalise measurement examples and show how to probe the actual rule using a throwaway branch. |
