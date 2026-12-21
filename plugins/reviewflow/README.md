# reviewflow

Needs: nothing.

Code review for any repository. No hooks, no bundled servers. A local review
needs no network; a PR/MR review needs `gh` or `glab`, logged in.

## Skills

| Skill | Does |
|---|---|
| `reviewflow:review-pr` | Reviews a GitHub pull request or GitLab merge request by URL or number, through `gh` or `glab`. Re-checks earlier findings at the new head, reviews only what changed since the last round, and posts inline comments plus one standing summary, only after you approve the exact plan. `post` publishes a saved plan; `adversarial` adds breaker agents; `full` re-reviews everything. Never approves, merges or resolves other people's threads. |
| `reviewflow:review` | Reviews a local change: the staged diff by default, or `branch [base]`, `range A..B`, `patch <file>`, or paths. Add `fix` to fix blocking findings afterwards. |

A review produces a record: ten categories, each scored 1-5 or marked not
touched with a reason; the worst touched category as the headline; typed
findings with stable ids; and a Could not verify list that is never left out.

## Agents

| Agent | Does |
|---|---|
| `breaker` | Read-only adversarial reviewer for one attack surface (security, design, operations, tests). Started on high-risk diffs or when an adversarial review is asked for. Runs on the session's model. |
| `lens` | Read-only reviewer for one group of categories. The review skill starts up to four in parallel on a large or risky diff. Runs on the `sonnet` model by default; change `model:` in `agents/lens.md` to use another. |

## How it decides

- `skills/review/ref/review-map.md`: the categories and scoring.
- `skills/review/ref/finding.md`: finding shape, rule keys, stable ids, merging.
- `skills/review/ref/risk.md`: risk score, inline vs fan-out, thresholds.
- `skills/review/ref/tests.md`, `evidence.md`, `refutation.md`: what counts.
- `skills/review-pr/ref/hosts.md`, `rounds.md`, `posting.md`: host commands, review rounds, the approval point.

A repository's own `REVIEW.md` or code-review document outranks these files.

## Install

Add the public marketplace as shown in the repository's root README, or add a local checkout instead.

    claude plugin marketplace add /path/to/checkout

Then install the plugin.

    claude plugin install reviewflow@agent-tools

Uninstalling removes it completely; it writes nothing outside the session.

## Evals

`evals/` holds `claude plugin eval` cases for what can be checked without a person. Each case writes its fixture files with a scaffold script, so run it with `--scaffold`:

```
claude plugin eval plugins/reviewflow --scaffold
```

Run output goes to `evals/results/`, which is not committed.
