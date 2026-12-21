---
name: tasks
description: Split the spec's work into tasks that cite its acceptance criteria, for sharing it between sessions or people. Use after the requirement checklist, when the work is to be split. Ends with a TASKS.md file in the evidence directory; no rule reads it.
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# sddflow tasks

Use after the checklist, when the work is to be split. No rule reads the file this skill ends with, and a missing one blocks nothing; `sddflow:audit` reads it when it is there.

The bundled documents are in `${CLAUDE_PLUGIN_ROOT}/methodologies/`. Keep compatible project rules, including stricter ones. Stop on conflicts and ask the human lead.

No other skill does this work, so the whole procedure is here.

## Inputs

- `spec` (file): the spec the SessionStart line prints as F6, with its phases and acceptance criteria.
- `tasks` (file, when there is one): the `TASKS.md` already in the evidence directory, whose ids are kept.

## Steps

1. Read the spec F6 finds. Take its phases in order, and inside each phase the stories its acceptance criteria describe. A spec with no phases counts as one phase. (SPEC-FORMATTING.md §2.4 Phased Specs)
2. Write the tasks grouped by phase, and inside a phase by story, as one list item each: `- T<n> <what to do> (<the criteria ids it serves>)`.
3. Give each task an id `T<n>`, numbering on from the highest id in the file. Never reuse an id: a task that is dropped keeps its line, marked dropped.
4. Cite, on each task, the acceptance criteria it serves, by id, as the spec writes them. (SPEC-FORMATTING.md §3.4 Acceptance Criteria Notation)
5. Do not write a task that serves no criterion: that work is not in the spec. Update the spec first, then write the task against the criterion it gains. (SPEC-DRIVEN-DEVELOPMENT.md §2.3 What "Update Spec" Means)
6. Mark `[P]` on a task that can be done at the same time as its neighbours. On a task that must wait, name what it waits for: `after: T<k>`.
7. Under each story, name its independent test: the one check that shows the story works with no other story built.
8. Save the list as `TASKS.md` in the evidence directory the SessionStart line prints as F5. It has no block and no schema: no hook reads it. It is shared by the worktrees of one clone and by nothing else, so a team on several machines attaches it to the ticket.
9. When the spec changes, run this again: keep the ids of tasks whose criteria did not change, mark the rest dropped, and add new ones with new ids.

## Approval and project rules

Keep compatible project rules, including stricter ones. Stop on conflicts and ask the human lead.
Only the assigned human may approve. Only that signer or a separately
authorized non-agent executor may merge. Agents never merge.
Require direct human S1 on the matching Minor record or the full pair
before production work. Never waive R1.
At S4 verify the signer through an authenticated channel outside agent control.
Bind approval to the exact head, base and tested result tree. Require atomic
enforcement for all three. If any changes, repeat review, checks and approval.
Missing proof blocks the merge. Verify the landed tree separately. On drift
stop release and tell the signer. A local check grants no authority.
