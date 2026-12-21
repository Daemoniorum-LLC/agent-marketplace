# devflow

Needs: reviewflow (optional, recommended); see Needs below.

Development workflow for any repository: triage, investigate, implement
test-first, and file or update tickets. No hooks, no bundled servers.

Nothing outside the working tree changes before the approval point. That means
no commit, push, PR/MR, ticket write or comment until a person has seen exactly
what will happen and said yes. A run with no one to ask ends with the plan.

## Skills

| Skill | Does |
|---|---|
| `devflow:triage` | Reads a report (Jira, GitHub, GitLab, or text), lists what is missing, finds the cause or the best hypothesis in code, picks the cheapest proof of the defect, finds work already under way. `comment` posts the triage to the ticket after approval. |
| `devflow:investigate` | Answers a question about code with `path:line` evidence. Read-only. |
| `devflow:implement` | Branch, prove first (red), make it pass, run the repo's quality gate, independent self-review, then commit, push and open a PR/MR after approval. Also addresses review comments on a PR/MR. `stop-before-commit` ends at the report; `deliver` performs an approved delivery. |
| `devflow:ticket` | Creates a ticket, or audits and updates one, with the required fields learned from the tracker itself. `apply` performs an approved plan. |

## Agents

| Agent | Does |
|---|---|
| `cold-reader` | Reviews a finished change with only the criteria and the diff. Read-only. Returns accept or reject. |

## Needs

- `git`; `gh` and/or `glab`, logged in, for GitHub/GitLab.
- Jira is optional. Either a connected Jira MCP server, or `JIRA_BASE_URL`,
  `JIRA_EMAIL` and `JIRA_API_TOKEN` in the environment.
- For implement's self-review, the `reviewflow` plugin (recommended). Without it,
  only the cold reader reviews, and the report says so.

## Install

Add the public marketplace as shown in the repository's root README, or add a local checkout instead.

    claude plugin marketplace add /path/to/checkout

Then install the plugin.

    claude plugin install devflow@agent-tools

## Evals

`evals/` holds `claude plugin eval` cases for what can be checked without a person. Each case writes its fixture files with a scaffold script, so run it with `--scaffold`:

```
claude plugin eval plugins/devflow --scaffold
```

Run output goes to `evals/results/`, which is not committed.
