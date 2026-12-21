# Delivering the change

Everything here is Act (`../triage/ref/stages.md`): it happens only after the
approval point, or with the `deliver` argument once a person has said yes.

## Before showing the plan

- `git status`: the plan names every file that will be committed. Files the task
  did not touch are left out and listed as "left alone".
- The quality gate has passed on exactly this working tree (implement step 5), and the self-review (step 6) has run on it.
- The branch is a work branch, never the base branch itself.
- The host CLI is installed and signed in (`gh auth status` / `glab auth status`),
  and the remote is reachable (`git ls-remote origin`). Otherwise stop and say so.

## The plan

```
branch: <work branch>  base: <branch the PR/MR targets>
commit: <subject line>
        <body: what changed, why, the proof before/after>
files: <each file>
push: origin <work branch>
PR/MR: <title> → <base>
  body: <what, why, how it was verified, what was not verified>
```

The commit and PR/MR follow the repo's own conventions when it states them:
subject format, ticket key, sign-off, template. The PR/MR body includes the
proof (before and after), the self-review's result, and anything not verified.

## Doing it

1. Stage the planned files by name. Never add everything at once.
2. Commit with the message from a file (`git commit -F <file>`). If a hook
   rejects it, stop and report: never bypass hooks.
3. Push the work branch: `git push -u origin <branch>`. Never force-push a branch
   someone else may have pulled, and never push to the base branch.
4. Open the PR/MR:

| Host | Command |
|---|---|
| GitHub | `gh api -X POST repos/<o>/<r>/pulls --input <f>` with `{"head", "base", "title", "body"}` |
| GitLab | `glab api -X POST projects/<pid>/merge_requests -H 'Content-Type: application/json' --input <f>` with `{"source_branch", "target_branch", "title", "description"}` |

5. Read the PR/MR back, and report its URL, head sha and checks
   (`gh pr checks`, `glab ci status`). A failing check is reported, not ignored.

Never merge, approve or mark ready-for-merge. That is the reviewer's decision.

## Address review

For the **address review** pathway the plan has no new PR/MR. It pushes to the
PR/MR's own source branch, and lists each reply drafted in implement step 4 with
the thread it answers. Replies are posted from files after the push
(`gh api -X POST repos/<o>/<r>/pulls/<n>/comments/<id>/replies --input <f>`;
`glab api -X POST projects/<pid>/merge_requests/<n>/discussions/<id>/notes --input <f>`).
It never resolves a thread someone else opened.

## With `deliver`

`deliver` follows `stages.md` ("Saved plans and the Act argument"): it loads the
plan saved for this work branch, re-runs the quality gate on the current working
tree, and delivers nothing if the gate fails. If the change's digest differs from
the plan's, the code is not what was approved: stop, and build and show a new
plan. Steps already done (a commit, a push) are skipped, so a failed push or PR
creation is resumed, not restarted. Before re-running a create step, look for
what it would create (an open PR/MR for the branch, the ticket by title): it may
have landed before the failure.
