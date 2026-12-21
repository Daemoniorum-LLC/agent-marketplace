---
name: review-pr
description: 'Review a hosted pull request (GitHub) or merge request (GitLab) by URL or number. Re-checks earlier findings against the current head before anything else, reviews only what changed since the last review, and writes the same review-map record as a local review. Posts inline comments and one standing summary only after the approval point. Use for "review PR #12", "review this MR <url>", "re-review the PR". Not for a local diff with no PR (use the review skill).'
argument-hint: "<url | number> [post] [adversarial] [full]"
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# Review a pull or merge request

Same record and same rules as the local review. What this skill adds: it fetches
the change from the host, carries findings across review rounds, and publishes
to the host only after the approval point.

References:

| File | Where | Used in |
|---|---|---|
| `hosts.md` | `ref/` in this skill | steps 1, 2, 7: every host command |
| `rounds.md` | `ref/` in this skill | steps 2, 3: prior findings, delta, the summary marker |
| `posting.md` | `ref/` in this skill | steps 6, 7: the plan, the approval point, publishing |
| `review-map.md`, `finding.md`, `risk.md`, `tests.md`, `evidence.md`, `refutation.md` | `../review/ref/` | steps 4, 5: same as the local review |

Arguments: `post` publishes a plan already shown and approved (step 7 only).
`adversarial` asks for breaker agents whatever the risk. `full` ignores the
previous round and reviews the whole change.

## Step 1 — Identify the change

1. Resolve the host, repo and number from the URL. A bare number means the
   current repo's default remote. `hosts.md` says how to tell GitHub from GitLab.
2. Fetch the metadata: title, description, base branch, **head sha**, base sha,
   state, author, and whether it is a draft.
3. Refuse a merged or closed change. Say so and stop.
4. Make the head commit readable locally (`hosts.md`, "Reading the code"). Read
   code AT THE HEAD SHA (`git show <sha>:<path>`, `git grep <pattern> <sha>`), never
   from whatever the working tree has checked out.

Print: `PR <host> <repo>#<n> head=<short sha> base=<branch>`.

## Step 2 — Load what was said before

Fetch every comment and thread on the change, all pages (`hosts.md`). From them:

- **Your previous summary**, found by its marker (`rounds.md`). It gives the
  previous round's head sha and the open finding ids.
- **Your previous inline findings**, each found by its finding marker.
- **Human threads**: replies to your findings, and questions addressed to the review.

Then the repo's own rules, as in the local review's step 2, read at the head sha.

## Step 3 — Re-check prior findings first

Before reading anything new, decide each prior open finding from the code at
HEAD, following `rounds.md`, "Re-checking a finding". Order matters: form your
verdict from the code, then read the author's reply. A reply can send you to look
somewhere else. It cannot close a finding the code does not close.

Each prior finding ends as `fixed`, `open`, or `gone` (its code was deleted or
moved). Record why.

## Step 4 — Choose the scope and review

Decide the scope with `rounds.md`, "Delta": the change since the previous round's
head, or the whole change for a first round, a rewritten history, or `full`. Print
`scope: delta <old>..<new>` or `scope: full (<reason>)`.

Then run the local review's steps 3 to 5 over that scope, with its references in
`../review/ref/`: profile, analyze (lenses, plus breakers per `risk.md`), merge,
verify. Read callers and callees at the head sha, across the whole repo, not only
in the scope.

Put this line, with the absolute path, in every lens and every breaker prompt:
`reference directory: ${CLAUDE_PLUGIN_ROOT}/skills/review/ref`
If the path still shows an unfilled variable, write the absolute path of
`../review/ref/` from this skill's base directory instead.

A new finding whose id matches a prior open finding is the SAME finding. Keep
one, never two.

## Step 5 — Write the record

The local review's record, with these lines added at the top:

```
PR <host> <repo>#<n>  head=<sha>  scope=<delta a..b | full (reason)>
prior: <n> fixed, <n> still open, <n> gone, <n> unanswered human threads
```

## Step 6 — The plan and the approval point

Build the publish plan with `posting.md`: the inline comments, the replies, the
threads to resolve, and the full new summary text. Show the plan exactly as it
would be posted.

Then the approval point (`posting.md`). Nothing is posted, edited or resolved
before a yes. Without an explicit yes, the review ends here, and the plan is saved
for a later `post`.

## Step 7 — Publish (only after a yes, or with `post`)

Follow `posting.md`, "Publishing". The head must still be the planned head. Edit
the one standing summary rather than adding another. Afterwards, re-read the
change's comments and confirm each planned item is there; report any that are not.

Never approve, request changes, merge, close, label, or resolve a thread you did
not open. Those are the people's decisions.
