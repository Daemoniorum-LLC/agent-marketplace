# The plan, the approval point, publishing

Nothing reaches the host until a person has seen exactly what will be posted and
said yes. The plan is that "exactly".

## The plan

One JSON file with every write this round would make:

```
{
  "host": "github" | "gitlab", "repo": "<o>/<r> or <group/proj>", "number": <n>,
  "head": "<full sha>", "createdAt": "<iso time>",
  "inline":  [{ "id": "<finding id>", "path": "...", "line": <n>, "body": "..." }],
  "replies": [{ "thread": "<comment or discussion id>", "id": "<finding id>", "body": "..." }],
  "resolve": [{ "thread": "<id>", "id": "<finding id>", "why": "fixed at <short sha>" }],
  "summary": { "edit": "<comment or note id> | null", "body": "..." }
}
```

Save it under the repo's git directory, outside the working tree:
`$(git rev-parse --git-common-dir)/reviewflow/<host>-<repo with / as _>-<n>-<short head>.json`.

### Bodies

- **Inline finding:** the finding marker line, then `**<severity>** · <category> · \`<id>\``,
  then `what`, `why` and `fix` from the finding, each one or two sentences. Evidence
  goes as `path:line` references. No praise, no hedging.
- **Reply:** the reply marker, then the verdict (`still open`, `fixed at <sha>`,
  `gone`) and one sentence of why, from the code.
- **Summary:** the summary marker, then `Reviewed up to <short sha> (<scope>)`, the
  headline, the category table, a list of open findings (id, severity, one line,
  link or location), the findings closed this round, and Could not verify. Same
  shape as the local record. No grade, no average, no "LGTM".

The summary lists ALL open findings: carried over and new. `open=` in its marker
is that same list of ids.

## The approval point

Show the plan, rendered as it will appear: each inline comment with its file and
line, each reply, each resolve, the summary body in full. Then ask one question:
**post this plan to <host> <repo>#<n>?**

- Ask with whatever way of asking the person the environment offers. If something
  in the session says approvals go elsewhere, use that instead.
- If no person can be asked (a non-interactive run), do not post. Print the plan
  file's path and stop. A later run with `post` publishes it.
- Anything other than a clear yes is a no. A changed request means a new plan and
  a new question.

## Publishing

1. Load the plan (with `post`: the newest plan file for this change).
2. Fetch the change's head again. If it is not the plan's `head`, stop: new
   commits arrived, and the plan describes code that is no longer the head. Review again.
3. Post in this order: inline findings (GitHub: one review, event `COMMENT`;
   GitLab: one discussion each), then replies, then resolves (only your own
   threads), then the summary: edit `summary.edit` if set, else create it.
4. Stop at the first failed write (`hosts.md`, "When a command fails").
5. Re-read the comments and check each planned item is present with its marker.
   Report `posted <n>/<n>` and anything missing.
6. Delete the plan file once everything is confirmed.

Never post a finding that is not in the plan, or change a body after approval.
