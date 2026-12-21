# Trackers

Which trackers are available is decided by what is configured, never assumed:

| Tracker | Available when |
|---|---|
| GitHub issues | `gh auth status` succeeds and the repo is on GitHub |
| GitLab issues | `glab auth status` succeeds and the repo is on GitLab |
| Jira | a Jira MCP server is connected, OR `JIRA_BASE_URL`, `JIRA_EMAIL` and `JIRA_API_TOKEN` are all set |

Offer only the available ones. With no Jira configured, never offer Jira or ask
for Jira details; saying once that it is not configured is fine.
Never ask for a token in the conversation, and never put one on a command line
(another process can read it there).

**Text on a command line.** Search words and anything else taken from a ticket or
the person that must go on a command line are first reduced to plain words
(letters, digits, spaces, and `-.,:`) and passed single-quoted. Titles, bodies,
descriptions and comments always go in a file.

## Jira (REST, when no Jira MCP server is connected)

Authenticate without exposing the token. Shell functions do not survive between
separate command runs, so define the helper in the same command that uses it:

```
jira() { case "$JIRA_BASE_URL" in https://*) ;; *) echo "JIRA_BASE_URL must be https" >&2; return 2;; esac
  local n=0 a; for a in "$@"; do case "$a" in
    http://*|https://*) n=$((n+1)); case "$a" in "$JIRA_BASE_URL"/*) ;; *) echo "refusing a URL outside JIRA_BASE_URL" >&2; return 2;; esac;;
    -L|-[!-]*L*|--location*|-x*|--proxy*|--url|-K*|--config|--next|-:) echo "refusing curl option $a" >&2; return 2;;
  esac; done
  [ "$n" = 1 ] || { echo "exactly one URL, under JIRA_BASE_URL" >&2; return 2; }
  curl -sS --fail-with-body --proto '=https' --max-redirs 0 \
    --config <(printf 'user = "%s:%s"\n' "$JIRA_EMAIL" "$JIRA_API_TOKEN") \
    -H 'Accept: application/json' -H 'Content-Type: application/json' "$@"; }
```

The helper takes exactly one URL, under `JIRA_BASE_URL`, and refuses redirect,
proxy, extra-URL and config options, so credentials go only to that site, over
https, with no redirects; a link found in a ticket (an attachment, a remote link) is never passed to
it. A failed create is not retried blind: search for the issue first, since the
request may have landed. An issue key or project key put into a URL must match
`^[A-Z][A-Z0-9_]*(-[0-9]+)?$`; anything else is refused.

| Need | Request |
|---|---|
| read an issue | `jira "$JIRA_BASE_URL/rest/api/2/issue/<KEY>?expand=names"` (`names` maps field ids to names) |
| comments | `jira "$JIRA_BASE_URL/rest/api/2/issue/<KEY>/comment"` |
| issue types of a project | `jira "$JIRA_BASE_URL/rest/api/2/issue/createmeta/<PROJECT>/issuetypes"` |
| fields of one issue type | `jira "$JIRA_BASE_URL/rest/api/2/issue/createmeta/<PROJECT>/issuetypes/<typeId>"` (`required`, `allowedValues`, `name`) |
| fields a transition needs | `jira "$JIRA_BASE_URL/rest/api/2/issue/<KEY>/transitions?expand=transitions.fields"` |
| editable fields of an issue | `jira "$JIRA_BASE_URL/rest/api/2/issue/<KEY>/editmeta"` |
| search (duplicates) | `jira -G --data-urlencode 'jql=project = <P> AND text ~ "<words>" ORDER BY created DESC' --data-urlencode maxResults=10 "$JIRA_BASE_URL/rest/api/2/search"`; `<words>` are plain words only: drop quotes, backslashes and JQL reserved characters |
| create | `jira -X POST --data @<file> "$JIRA_BASE_URL/rest/api/2/issue"` with `{"fields": {...}}` |
| edit | `jira -X PUT --data @<file> "$JIRA_BASE_URL/rest/api/2/issue/<KEY>"` |
| comment | `jira -X POST --data @<file> "$JIRA_BASE_URL/rest/api/2/issue/<KEY>/comment"` with `{"body": "..."}` |

Field ids (`customfield_…`) differ per site. Always learn them from `createmeta`,
`editmeta` or `names` on this site, at run time. Never write one from memory or
copy one from another site. A required field with `allowedValues` takes one of
those values exactly.

If a Jira MCP server is connected, use its tools for the same operations and keep
the same rules: learn required fields first, show everything before writing.

## GitHub issues (`gh`)

| Need | Command |
|---|---|
| read | `gh issue view <n> -R <o>/<r> --json number,title,body,state,labels,assignees,milestone,comments,url` |
| templates (what the repo expects) | files under `.github/ISSUE_TEMPLATE/` in the repo |
| labels, milestones | `gh label list -R <o>/<r>`, `gh api repos/<o>/<r>/milestones` |
| search (duplicates) | `gh issue list -R <o>/<r> --state all --search '<words>' --limit 10` |
| create | `gh api -X POST repos/<o>/<r>/issues --input <f>` with `{"title", "body", "labels"}` |
| edit | `gh api -X PATCH repos/<o>/<r>/issues/<n> --input <f>` |
| comment | `gh issue comment <n> -R <o>/<r> --body-file <f>` |

## GitLab issues (`glab`)

| Need | Command |
|---|---|
| read | `glab api projects/<pid>/issues/<n>` and `…/issues/<n>/notes` |
| templates | files under `.gitlab/issue_templates/` in the repo |
| labels, milestones | `glab api projects/<pid>/labels`, `glab api projects/<pid>/milestones` |
| search (duplicates) | `glab api "projects/<pid>/issues?per_page=10&search=$(jq -rn --arg w '<words>' '$w\|@uri')"` |
| create | `glab api -X POST projects/<pid>/issues -H 'Content-Type: application/json' --input <file>` with `{"title": …, "description": …, "labels": …}` |
| edit | `glab api -X PUT projects/<pid>/issues/<n> -H 'Content-Type: application/json' --input <file>` |
| comment | `glab api -X POST projects/<pid>/issues/<n>/notes -H 'Content-Type: application/json' --input <file>` with `{"body": …}` |

`<pid>` is the URL-encoded project path. Text from a ticket or the person always
goes in a file, never on the command line: quotes or `$(...)` in it would break
the command, and long text can exceed the argument limit.

## After every write

Read the issue back and compare each field you wrote with what is stored. A
mismatch, or a field that silently did not change, is reported, not assumed fine.
For a list field (labels, components), send the whole intended list, and then
check it.
