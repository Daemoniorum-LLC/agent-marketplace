---
name: triage
description: Triage a bug report, ticket or issue — from Jira, GitHub, GitLab, or plain text. Checks what is missing, finds the cause or the best hypothesis in the code, picks the cheapest proof that would show the defect, checks for work already under way, and recommends the next step. Writes to the tracker only after the approval point. Use for "triage <ticket>", "look into this bug report", "is this a real bug?".
argument-hint: "<ticket key | issue URL | text> [comment]"
---

# Triage

Answer four questions about a report: what is it, where in the code, how would
we prove it, and what happens next. Read-only until the approval point.

References, in `ref/` next to this skill (the ticket reference is in the ticket
skill's folder):

| File | Used in |
|---|---|
| `stages.md` | throughout: plan, work, act; the approval point |
| `proof.md` | step 4 |
| `fanout.md` | step 3, when several repos are involved |
| `../ticket/ref/trackers.md` | step 1 and step 6: reading and commenting on a ticket |

## Step 1 — Read the report

From a key or URL, fetch the ticket with `trackers.md`: title, description,
type, status, reporter, comments, linked items, attachments. From text, use the
text. Print `TICKET <tracker> <key>` or `TICKET text`.

## Step 2 — What is missing

List what a fixer needs and the report does not give: steps to reproduce,
expected vs actual, version or environment, the data or account affected, logs or
a stack trace. Mark each `given`, `missing`, or `not needed`. Missing items
become questions in the comment (step 6), not guesses.

## Step 3 — Find it in the code

- Identify the repo or repos (ask if it cannot be told).
- Read the repo's rules (`stages.md`).
- Trace the path the report describes: entry point, the code it calls, the data
  it touches. Read both sides of any call into another service or module.
- Check the code is the code that shipped: the branch or tag the reporter runs,
  if the report says.
- Several repos: one read-only helper each (`fanout.md`).

Result: the **cause**, with `path:line` evidence, or the **leading hypothesis**,
with what would confirm it. Never present a hypothesis as the cause.

## Step 4 — How to prove it

Pick the proof form with `proof.md` and write the `proof:` block. For a race,
leak or state-machine defect, the form is never `static`.

## Step 5 — Work already under way

Search for branches and open PRs/MRs that name the ticket key or touch the same
code, and for linked or duplicate tickets. Note who and how far. Recommend
joining that work, not starting a parallel fix.

## Step 6 — Report, and act only if asked

Report:

```
TRIAGE <ticket>
kind: bug | not a bug | needs info | duplicate of <x>
missing: <list or "nothing">
cause: <one line> (evidence: path:line …)   |   hypothesis: <one line> (confirm by: …)
proof: <the proof.md block>
existing work: <branches / PRs / none>
next: <implement | ask reporter | close | join <PR>>
```

With the `comment` argument, the Act step is a comment on the ticket carrying that
report and the questions from step 2. Show the exact text and follow the approval
point (`stages.md`): with no one to ask, the comment is saved as a plan, and a later
`comment` run posts it. No other tracker field changes here: priority, assignee and
status are the team's decisions.
