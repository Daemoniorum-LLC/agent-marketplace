---
name: record
description: Declare, for the current branch, a quality-gate command, a failing check seen, or a waiver for a rule, in the sddflow ledger. Use when no gate run was observed, when the failing run happened outside the session, or when a rule does not apply and the reason should be on record. It writes nothing else; review, audit and live-test records are written by their own skills.
argument-hint: "gate \"<command>\" | red \"<command>\" \"<failure line>\" | waive R<n> \"<reason>\""
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# sddflow record

Three declarations, each one line in the ledger for this branch. Nothing else is written here: the review, audit and live-test records belong to `sddflow:review`, `sddflow:audit` and `sddflow:e2e`.

Run one of these from inside the repo, with the quoted words replaced:

- Gate command: `bash -c '. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/ledger.sh"; ledger_declare_gate "$(git rev-parse --show-toplevel)" "$(git symbolic-ref --short HEAD)" "<command>"'`
- A failure seen: `bash -c '. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/ledger.sh"; ledger_declare_red "$(git rev-parse --show-toplevel)" "$(git symbolic-ref --short HEAD)" "<command>" "<failure line>"'`
- A waiver: `bash -c '. "${CLAUDE_PLUGIN_ROOT}/hooks/lib/ledger.sh"; ledger_declare_waiver "$(git rev-parse --show-toplevel)" "$(git symbolic-ref --short HEAD)" "R<n>" "<reason>"'`

1. A gate command is for a repo where no run is recognised; the next time it runs, its run is recorded.
2. A red is a failing run you saw but the session did not observe. Give the exact command and the line that showed the failure.
3. Only record permitted waivers with reasons. List them in the proposal and keep them separate from passes. Never waive R1.

4. Check the result with `sddflow:status`.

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
