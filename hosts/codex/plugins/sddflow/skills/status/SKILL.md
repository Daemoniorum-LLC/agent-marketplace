---
name: status
description: Show what a commit, a push and a PR/MR open would be told right now by the sddflow gate, per rule, without recording anything or blocking anything; show one rule's document section; show the ledger counts. Use before committing or pushing, or when a message cites a rule and you want its source. Read-only.
argument-hint: "[R1..R10]"
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# sddflow status

Read-only. It runs the rule code for each moment and prints the answer; it writes nothing and refuses nothing.

1. Run, from inside the repo: `bash "${CLAUDE_PLUGIN_ROOT}/hooks/status.sh"`.
2. Distinguish advice from refusal. Strict and autonomous R1 block production commits on missing evidence. Other autonomous checks remain due at handoff. Unreadable evidence never passes.

3. Resolve the exact local section.

4. The last lines are the ledger counts per rule and outcome. They are counts, not a rate: nothing is totalled or scored.
5. Route missing S1 to the human.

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
