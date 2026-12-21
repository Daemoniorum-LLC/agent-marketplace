---
name: investigate
description: Answer a question about code by reading it — how something works, where it is defined, who calls it, what changed and why, or a sweep across a repo for every instance of a pattern. Read-only. Uses git, ripgrep and the host CLI; a code-search server is used if one is connected, never required. Use for "how does X work", "where is Y", "what calls Z", "find every place that…".
argument-hint: "<question> [repo paths...]"
---

# Investigate

Read code to answer one question, with evidence. Never edits.

## Step 1 — Pin the question and the scope

- Restate the question in one line, and what a complete answer looks like.
- Which repos: the current one, the paths given, or ask. Which ref: the checked-
  out branch by default; name it (`git rev-parse --abbrev-ref HEAD`, short sha).
  If the question is about what shipped, read that tag or branch instead
  (`git show <ref>:<path>`).
- Read the repo's own docs first: `CLAUDE.md`, `README`, architecture docs and
  diagrams can answer "how does it work" before the code does.

## Step 2 — Search

Choose by what is being looked for:

| Looking for | Use |
|---|---|
| a name, string or pattern | `rg -n`, `git grep -n <pattern> <ref>` |
| a definition and its callers | search the name, then each call site; follow imports and re-exports |
| why it is like this | `git log -S<text>`, `git log -L<range>:<file>`, `git blame` then the commit and its PR |
| what a dependency does | its source in the dependency directory, or its docs; not memory |
| several repos | one read-only helper each (`../triage/ref/fanout.md`) |

A connected code-search or code-index server may make broad searches faster. Use
it if present, and confirm its hits by reading the files.

A sweep ("every place that…") is exhaustive: say the exact search, the count,
and how you know nothing was missed (generated code, other languages, string
building, dynamic dispatch).

## Step 3 — Read and trace

Read each relevant hit in context, not just the matching line. Trace calls
through every layer the answer depends on. A search that returns nothing is
checked for a wrong pattern or a wrong scope before it is reported as "not there".

## Step 4 — Answer

```
ANSWER <question>
scope: <repos> @ <ref, short sha>
<the answer, a few lines>
evidence:
- path:line — what it shows
inferred (not confirmed in code):
- …
not checked:
- …
```

Every claim is either evidence (a `path:line` or a command and its output) or
listed as inferred. No edits, no commits, no posts.
