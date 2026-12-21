---
name: red
description: See a check fail before the fix, then pass, then run the repo's quality gate on the tree about to be pushed, so the sddflow gate (R2, R3) finds the runs it needs. Use when writing or changing code with tests, before pushing. The runs are recorded from the commands themselves; this skill says how to declare one when none is observed.
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# sddflow red

Use while implementing, and again before a push. The gate's rules R2 and R3 read the runs this skill produces.

The bundled documents are in `${CLAUDE_PLUGIN_ROOT}/methodologies/`. Keep compatible project rules, including stricter ones. Stop on conflicts and ask the human lead.

Where `devflow:implement` is installed, use it for the red, green and quality-gate steps; this skill adds only what the gate reads. Without it, follow the steps below.

1. Understand the existing code, tests and spec, then write the tests that express the required behaviour and run them to see them fail on the assertion. A compile error or a missing symbol proves nothing about what a test checks. (AGENT-TDD.md §2.1 The Cycle)
2. For a test written after the code, make it fail yourself: delete the guarded line or branch, run the same suite command you will report, and confirm the test named for that behaviour is among the failures. Restore the code and confirm green. (AGENT-TDD.md §2.5 A Test Nobody Has Seen Fail)
3. Run the probe with the same invocation as the real check. A different directory, binary or wrapper tests a different instrument. (MEASUREMENT-INTEGRITY.md §2.1 Can it fail? — the must-fail probe)
4. Implement the minimum to pass, then run the full suite for regressions. Run it again on the tree you are about to push, after the last change. (AGENT-TDD.md §2.1 The Cycle)
5. State what the result is about: the commit or tree it ran on, not only that tests pass. (MEASUREMENT-INTEGRITY.md §2.4 Is this the artifact I think it is? — identity before result)
6. Report the exact invocation, what it ran against, how much it examined, and the evidence it can fail, or say that none was run. (MEASUREMENT-INTEGRITY.md §4 Reporting)
7. The gate records a failing then a passing run of a recognised quality-gate command by itself. If the repo's command is not recognised, declare it with `sddflow:record gate "<command>"`. If the failure happened where the session could not see it, declare it with `sddflow:record red "<command>" "<failure line>"`.
8. Run `sddflow:status` to see R2 and R3. A run on an older tree does not count for a push of a newer one, and a declared red with no passing run after it satisfies nothing.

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
