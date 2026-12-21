---
name: implement
description: Implement a spec, ticket or bug fix test-first in the current repo — branch, prove the defect or behaviour with a failing check, make it pass, run the repo's quality gate, get an independent self-review, then commit, push and open a PR/MR only after the approval point. Also addresses open review comments on an existing PR/MR. Use for "implement <ticket/spec>", "fix this bug", "address the review comments on <PR>". Add stop-before-commit to end at the report.
argument-hint: "<spec | ticket | goal | PR/MR URL> [stop-before-commit | deliver]"
---

# Implement

From a request to a reviewable PR/MR, test-first, with nothing outside the
working tree changed before a person says yes.

References: `ref/tdd.md`, `ref/deliver.md`, and in the triage skill's folder
`../triage/ref/stages.md` (stages, approval point), `../triage/ref/proof.md`
(proof of a fix), `../triage/ref/fanout.md` (helpers).

## Step 1 — Plan

- Pick the pathway:
  - **build**: a spec, ticket or goal;
  - **address review**: a PR/MR URL with open review comments.
- Read the request fully: for a ticket, use the ticket skill's `trackers.md`; for
  a spec, every acceptance criterion. List the criteria as testable lines. If none
  are written, write them and confirm them with the person.
- Read the repo's rules, and find its build, test, single-test, lint, format and
  typecheck commands. If the repo has no tests, say so and ask before setting
  up a framework.
- Look for existing work: branches and PRs/MRs naming the same ticket or
  touching the same code. If someone else is already on it, stop and say so.
- A change touching 3+ files, or with a design choice in it: state the approach
  in a few bullets and confirm it before writing code (when a person can be asked).

## Step 2 — Branch

Note the base branch. Create a work branch off it, named the repo's way, else
`fix/<short>` or `feature/<short>`. For **address review**, work on the PR/MR's own
source branch. Never commit to the base branch.

## Step 3 — Prove first

For each criterion or defect, choose the proof (`proof.md`), then get it red
(`tdd.md`). For a bug, red must show the reported defect. Record each red: the
command and its failure line.

## Step 4 — Make it pass

Least code to green, one behaviour at a time (`tdd.md`). Record each green. If a
fix treats the symptom rather than the cause, say what the cause is and why the
fix stops short; that goes in the PR/MR body.

**address review:** for each open review comment, decide from the code whether
it still applies. Fix the ones that do, test-first. Explain the ones that don't,
in a reply drafted for the Act step.

## Step 5 — Quality gate

Run, in order, what the repo has: build, the full test suite, lint, format check,
typecheck. Fix what fails and run the gate again. Report each check as passed,
failed, or **not available** (never "passed" for a check that did not run).

## Step 6 — Independent self-review

Get a review from readers who did not write the code:

First fix the scope. Mark new files with `git add -N <file>` (by name) so a diff
can see them, then use `git diff <base>...` plus `git diff` for uncommitted work,
or `git diff <base>...HEAD` once committed. Give both reviewers the same scope.

1. **reviewflow**: look at the skills available to you. If `reviewflow:review`
   is among them, invoking it is **required**. Run it with `branch <base>` once
   committed; before that, with the working-tree paths of the change, after the
   `git add -N` above. Its blocking findings join this step's open set. A
   small or obvious change is not a reason to skip it. Only if the skill is not
   available may this reviewer be missing; then the report says so.
2. **cold-reader** agent (this plugin), every time: give it only the criteria and
   the scope's exact diff commands. It returns accept or reject, with reasons.
   Key each reject reason as `cold:<path>:<few words of the reason>` (no line
   number, which a fix shifts) so rounds can be compared.

Print one line per round: `review round <n>: reviewflow <blocking ids | clean |
unavailable>, cold-reader <accept | reject>`.

Treat every blocking finding and every reject reason as open. Fix them, run the
quality gate again, and review again with fresh readers. Stop at the first of:
- **clean**: no open blocking finding;
- **no progress**: the open set did not shrink since the round before, or an id
  that an earlier round cleared is open again (a fix-one-break-another loop);
- **three rounds**.

Whatever is still open is **reported as open**, in the first lines of the report
and in the PR/MR body, never as done. If neither reviewer can run, say so: the
change is unreviewed.

## Step 7 — Report

```
IMPLEMENT <request>
branch: <work branch> (base <base>)
criteria: <met>/<total>
  - <criterion>: <test name or proof> — red: <command → failure>  green: <command → pass>
quality gate: build ✓|✗|n/a  tests ✓|✗|n/a  lint …  format …  typecheck …
self-review: <clean | stopped: no progress | stopped: 3 rounds> — open: <ids or none>
not verified: <list>
```

With `stop-before-commit`, the changes stay uncommitted; step 8 only saves the plan.

## Step 8 — Deliver (Act)

Build the delivery plan (`deliver.md`) and follow the approval point
(`stages.md`). The plan is saved under the work branch's name. With no one to
ask, stop; `deliver` performs it later (`stages.md`, "Saved plans and the Act
argument").

With `stop-before-commit`, the plan is built, shown and saved without asking,
and nothing is delivered; `deliver` is the yes.

**Entry with `deliver`:** skip steps 1-7. On the current work branch, load its
saved plan and follow `deliver.md` ("With `deliver`"). No plan: say so and stop.
