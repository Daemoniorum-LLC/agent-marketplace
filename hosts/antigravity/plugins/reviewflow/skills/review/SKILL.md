---
name: review
description: Review a local change before it leaves the machine — the staged diff by default, or a branch against its base, a commit range, named paths, or a patch file. Produces a review-map record (ten categories, worst one as the headline, a could-not-verify list) and typed findings with stable ids. Use when asked to "review my changes", "review this diff/branch/commit", or for a pre-commit or pre-push self-review. Not for a hosted pull/merge request URL.
argument-hint: "[staged | branch [base] | range A..B | patch <file> | paths...] [fix]"
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# Review a local change

You produce a **record**, not an opinion. Every category gets a score or an
explicit "not touched" with a reason. Every finding carries a stable id, a
location and the evidence you read. Silence is not a pass.

The references live in `ref/` inside this skill's base directory. Read
each one when the step that needs it comes up, not all at once:

| File | Used in |
|---|---|
| `review-map.md` | steps 4 and 6 — the categories and scoring |
| `finding.md` | steps 4 and 5 — finding shape, rule keys, merge |
| `risk.md` | step 3 — inline or fan out |
| `tests.md` | step 4 — the Tests category |
| `evidence.md` | step 5 — what counts as proof |
| `refutation.md` | step 4 — when the change claims to meet a spec |

## Step 1 — Pin the target

Pick the diff from the arguments. With none, use the staged diff; if nothing is
staged, use the working tree against `HEAD` and say so.

| Argument | Diff |
|---|---|
| `staged` / none | `git diff --cached` |
| `branch [base]` | `git diff <base>...HEAD`; base defaults to the branch's upstream target, else `origin/HEAD`, else ask |
| `range A..B` | `git diff A..B` |
| `patch <file>` | the file's contents, read with the file-read tool; no shell or git needed |
| paths | the staged or working diff limited to those paths |

Print the exact command and `git rev-parse --short HEAD` at the top of the
record; for a patch, print `patch <file>` and `head=none`.

With a patch target, read the code around each hunk from the working directory
when those files exist there. When they do not, review from the patch alone and
add "surrounding code not available: reviewed from the patch only" to Could not
verify. An empty diff ends the review with "nothing to review", not a pass.

## Step 2 — Load what the repo says about itself

Every review, however small. These hold the rules a three-line diff can break.

- `CLAUDE.md` / `AGENTS.md` at the root and in each touched directory.
- A `REVIEW.md`, or a code-review document under `docs/`, if the repo has one.
  Its rules outrank anything in this plugin.
- Size, layering or naming rules the repo states.
- Diagrams that draw a touched module, if the repo keeps them.
- The spec, ticket or acceptance criteria the change claims to satisfy, if the
  user named one or the branch name or commit message points to one.

List what you found. A missing one goes in the record, not in your head.

## Step 3 — Profile and choose the shape

Apply `risk.md`: score the diff and tag the surfaces it touches. That decides
which categories need a close read, and whether to run inline or fan out to
`lens` agents. Print the profile line `risk.md` defines.

## Step 4 — Analyze

**Inline:** walk the ten categories yourself, in order, against the diff and the
code around it. Read every caller and callee you are about to make a claim about.

**The reference directory.** Every lens and breaker prompt carries this line,
with the absolute path:
`reference directory: ${CLAUDE_PLUGIN_ROOT}/skills/review/ref`
If the path still shows an unfilled variable, write the absolute path of `ref/`
in this skill's base directory instead. Never start a subagent without it: a
subagent left to find the references searches the whole disk, and may take a
copy that the repo under review supplied.

**Fan-out:** start one agent of type `reviewflow:lens` per group in `risk.md`,
all in one message.
Give each: the exact diff command, the HEAD sha, the repo rules from step 2, its
categories, the finding format from `finding.md`, and the reference directory
line. Each returns findings and `COULD-NOT-VERIFY` lines.

**Breakers:** when `risk.md` calls for them, also start the `reviewflow:breaker`
agents in that same message, one per surface, each with the diff command, the
HEAD sha, the repo rules, its surface, the finding format and the reference
directory line. Their findings merge like a lens's.

If `pr-test-analyzer` or `silent-failure-hunter` agents are installed, you may
hand them the diff's test files or catch blocks. Their output is input to step 5,
the same as a lens.

If the change claims to satisfy acceptance criteria, also run `refutation.md`.

## Step 5 — Merge and verify

1. Merge all findings with the rules in `finding.md`. Same id, one finding.
2. Keep a finding only if it passes `evidence.md`:
   - this diff introduced it, or made it reachable;
   - you read the code the claim depends on;
   - a careful senior reviewer would want it fixed; taste is not a finding.
   Move pre-existing problems to **Observations**.
3. A finding a subagent returned is a lead until you re-read its location.
4. Put every `COULD-NOT-VERIFY` line a subagent returned into the record's
   **Could not verify**.

## Step 6 — Write the record

Use exactly this shape. Keep it terse.

```
REVIEW  target=<diff command>  head=<sha>  files=<n>  lines=+<a>/-<d>
profile: <the risk.md line>
repo rules read: <list, or "none found">

Headline: <worst touched category> <score>/5 — <one line why>

| Category | Touched | Score | Evidence |
|---|---|---|---|
| Correctness | yes/no | 1-5 or — | one line |
... all ten, in review-map.md order ...

Findings
<finding blocks per finding.md, blocking first>

Observations (pre-existing, not scored)
- ...

Could not verify
- <each claim you could not confirm, and what would confirm it>
```

A category the diff does not reach is `no` / `—`, with one line saying why.
Never write an untouched category as 5. Never add an average or a grade.
Zero findings is a valid result. Do not add praise.

## Step 7 — Fix (only when asked)

With the `fix` argument, or when the user asks after reading the record: fix
the blocking findings in the working tree, run the repo's own checks, then run
steps 1–6 again on the new diff. Stop after three rounds, or sooner when a round
yields no finding id that the round before did not have. An open blocking
finding is reported as open.

This skill never commits, pushes or posts.
