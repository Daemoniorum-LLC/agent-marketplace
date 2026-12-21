# Host commands

Use the host's own CLI, already logged in by the user: `gh` for GitHub, `glab`
for GitLab. If the CLI is missing or not logged in, stop and say which one, and
the login command (`gh auth login`, `glab auth login`). Never ask for a token in
the conversation, and never put one on a command line.

## Which host

| Clue | Host |
|---|---|
| URL path contains `/pull/<n>` | GitHub (github.com or a GitHub Enterprise host) |
| URL path contains `/-/merge_requests/<n>` | GitLab (gitlab.com or a self-managed host) |
| a bare number | the `origin` remote's host, by the same test on its URL |

For a host other than github.com or gitlab.com, pass it: `gh api --hostname <host>`,
`glab api --hostname <host>`.

`<o>/<r>` below is the GitHub owner/repo. `<pid>` is the GitLab project path,
URL-encoded (`group/sub/proj` → `group%2Fsub%2Fproj`).

Always page fully: `gh api --paginate`, `glab api --paginate`. One page is never "all".

## Reading the code

Work in a local clone of the repo (the current directory, or ask for one). Fetch
the head without touching the working tree:

| Host | Fetch |
|---|---|
| GitHub | `git fetch origin pull/<n>/head` |
| GitLab | `git fetch origin merge-requests/<n>/head` |

Then confirm `git rev-parse FETCH_HEAD` equals the head sha from the metadata.
Read with `git show <sha>:<path>`, `git grep -n <pattern> <sha>`, and diff with
`git diff <base>...<sha>`.

## GitHub (`gh`)

| Need | Command |
|---|---|
| metadata | `gh pr view <n> -R <o>/<r> --json number,title,body,state,isDraft,author,baseRefName,baseRefOid,headRefOid,url` |
| who you are | `gh api user --jq .login` |
| conversation comments | `gh api --paginate repos/<o>/<r>/issues/<n>/comments` |
| inline review comments | `gh api --paginate repos/<o>/<r>/pulls/<n>/comments` (`in_reply_to_id` groups a thread) |
| thread resolved state | GraphQL `pullRequest.reviewThreads { id isResolved comments(first:1){ nodes { databaseId } } }` via `gh api graphql` |
| post inline findings | `gh api -X POST repos/<o>/<r>/pulls/<n>/reviews --input <file>` with `{"commit_id": <head>, "event": "COMMENT", "body": "", "comments": [{"path", "line", "side": "RIGHT", "body"}]}` |
| reply in a thread | `gh api -X POST repos/<o>/<r>/pulls/<n>/comments/<comment_id>/replies -f body=@<file>` |
| post the summary | `gh api -X POST repos/<o>/<r>/issues/<n>/comments -F body=@<file>` |
| edit the summary | `gh api -X PATCH repos/<o>/<r>/issues/comments/<id> -F body=@<file>` |
| resolve your thread | `gh api graphql -f query='mutation($id:ID!){resolveReviewThread(input:{threadId:$id}){thread{isResolved}}}' -F id=<thread node id>` |

`event` is always `COMMENT`. Never `APPROVE` or `REQUEST_CHANGES`.

An inline comment's `line` must be a line of the head side that appears in the
PR's diff. A finding on any other line goes in the summary, with its location.

## GitLab (`glab`)

| Need | Command |
|---|---|
| metadata | `glab api projects/<pid>/merge_requests/<n>` (`diff_refs` holds `base_sha`, `start_sha`, `head_sha`) |
| who you are | `glab api user` (`username`) |
| all discussions | `glab api --paginate projects/<pid>/merge_requests/<n>/discussions` (inline ones carry `position`; `resolved` per note) |
| post an inline finding | `glab api -X POST projects/<pid>/merge_requests/<n>/discussions` with fields `body`, `position[position_type]=text`, `position[base_sha]`, `position[start_sha]`, `position[head_sha]`, `position[old_path]`, `position[new_path]`, `position[new_line]` |
| reply in a thread | `glab api -X POST projects/<pid>/merge_requests/<n>/discussions/<discussion_id>/notes -f body=...` |
| post the summary | `glab api -X POST projects/<pid>/merge_requests/<n>/notes -f body=...` |
| edit the summary | `glab api -X PUT projects/<pid>/merge_requests/<n>/notes/<note_id> -f body=...` |
| resolve your thread | `glab api -X PUT projects/<pid>/merge_requests/<n>/discussions/<discussion_id> -f resolved=true` |

Never call the approve, merge, or rebase endpoints.

## When a command fails

Report the command, its exit code and the host's message, then stop the publish.
Never retry a POST blindly: re-read the comments first, because the first attempt
may have landed. A failed read is never "no comments".
