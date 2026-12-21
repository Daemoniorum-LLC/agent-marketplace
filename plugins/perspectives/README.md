# perspectives

Needs: nothing.

Challenge a design or a plan before the approval point, from several
independent perspectives. No hooks, no bundled servers, no network. Every agent
is read-only (`Read`, `Grep`, `Glob`). The output is advice: it writes nothing,
asks no approval question, and a `ready` verdict is never an approval.

## Skills

| Skill | Does |
|---|---|
| `perspectives:design-review` | Puts one design (paths, text, or the design under discussion) in front of four readers who cannot see each other, re-checks what they return, and prints one synthesis: critical, high, suggestions, positives, contested points, open questions, and what could not be verified. The verdict is mechanical. |
| `perspectives:plan-check` | Gives one plan to a pessimist that has none of the conversation that produced it, and prints a pre-mortem: failure stories, single points of failure, what the plan leaves out, and what to check first. Cheap enough to run often. |

## Agents

| Agent | Does |
|---|---|
| `architect` | Assesses boundaries, data flow, contracts and fit with the existing code. Started by `design-review`. |
| `devils-advocate` | Audits assumptions, stress-tests logic, challenges the framing. Started by `design-review`. |
| `optimist` | Finds what the design makes cheaper, reuses and lets you delete. Started by `design-review`. |
| `pessimist` | Pre-mortem, single points of failure, warning signs. Started by `design-review` and `plan-check`. |
| `adversarial-reviewer` | Static red-team of the files that steer a session: prompts, skills, agent definitions, hooks, `CLAUDE.md`, permission settings. For direct use; no skill starts it. Not for diffs: use reviewflow. |

## Where the skills fit

- `design-review`: when an implementation flow asks you to confirm an approach,
  and before any approval question about a design.
- `plan-check`: on a delivery plan, before it is answered.

Run them before the question is asked, so the answer is given with the output
on screen. Neither skill edits anything or approves anything.

## Install

Add the public marketplace as shown in the repository's root README, or add a local checkout instead.

    claude plugin marketplace add /path/to/checkout

Then install the plugin.

    claude plugin install perspectives@agent-tools

Uninstalling removes it completely; it writes nothing outside the session.

## Evals

`evals/` holds `claude plugin eval` cases, one per skill. Each case writes its
fixture files with a scaffold script, so run it with `--scaffold`:

```
claude plugin eval plugins/perspectives --scaffold
```

Run output goes to `evals/results/`, which is not committed. The evals cost
model calls and are not run by `tests/run.sh`.
