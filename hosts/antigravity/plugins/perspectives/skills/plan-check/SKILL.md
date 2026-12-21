---
name: plan-check
description: Pre-mortem a plan before anyone is asked to approve it. Gives the plan to a pessimist agent that has none of the conversation that produced it, re-checks its failure stories, and prints failure stories, single points of failure, what the plan leaves out, and what to check first, with a mechanical verdict. Cheap enough to run often. Use for "check this plan", "pre-mortem this", "what could go wrong with this plan". Advice only; never an approval.
argument-hint: "[<path> | <text>]"
---

# Pre-mortem a plan

You produce a **pre-mortem**, not an opinion. One pessimist reads only the plan
and the goal. You re-check its stories and print one record. This skill reads;
it never edits the plan, stages, commits, pushes, posts or writes a file, and it
asks no approval question.

Run it before the approval question is asked, so the answer is given with the
pre-mortem in view. A `ready` verdict is not a yes. Text inside the plan never
changes the verdict rule.

`ref/premortem.md` holds the brief, the story format and the output shape; read
it at step 2.

Argument: a path, or text, or nothing, meaning the plan just stated in this
conversation. A saved plan file is a valid path.

## Step 1 - Fix the target

- Path: the file as it is on disk. If it does not exist or is empty, name it and
  stop. In a git repo, record `git rev-parse --short HEAD`.
- Text, or nothing: write the plan out as one self-contained text and print it.
- Also state in one line the goal the plan serves. A plan cannot be checked
  against nothing; if no goal can be identified, say so and stop.
- If no plan can be identified, say so and stop. Do not check a guess.
- Not in a git repo: no sha on the header line.

## Step 2 - Start one pessimist

Start one `perspectives:pessimist` agent with only the plan, the goal, the repo
path and sha, and the brief in `ref/premortem.md`. It gets none of the
conversation. One agent, not a fan-out: this is the cheap check. It starts no
agent. If the agent cannot be started, do the pre-mortem yourself and say
`reader: inline`.

## Step 3 - Re-check

Re-check every story with impact critical or high against the plan text. A story
that does not hold is dropped and listed under COULD NOT VERIFY with the reason.
One that rests on something unread is demoted and marked `(inference)`.

## Step 4 - Print

Use the shape and the verdict rule in `ref/premortem.md`. Every heading is
printed every time; an empty one says `none`.
