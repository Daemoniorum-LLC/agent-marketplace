---
name: e2e
description: Verify against a really running service and record it where the sddflow gate (R6) reads it, naming the commit it ran against; also how to cite work-item-local records without citing them bare (R7). Use before a push that touches a running-service boundary, and when a comment, test or PR/MR text cites a local-only record. Ends with an E2E-TEST-RESULTS record.
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# sddflow e2e

Use before a push that touches a running-service boundary. The gate's rule R6 reads the record this skill ends with, and rule R7 flags bare local references for manual review.

The bundled documents are in `${CLAUDE_PLUGIN_ROOT}/methodologies/`. Keep compatible project rules, including stricter ones. Stop on conflicts and ask the human lead.

No other skill does this work, so the whole procedure is here.

## Inputs

Gather these before writing the record. They are the fields of `record.schema.json` next to this file that the run supplies.

- `ran_against` (string): the full sha of the commit the service under test was built from, a commit in this branch's scope.
- `boundary` (string): what was exercised, the running service and the endpoint or interface.
- `discovered` (array) lists all case IDs.
- `executed` (array) lists the executed case IDs.
- `skipped` (array) lists the other case IDs.

## Steps

1. Exercise actual services in an authorized local, shared or isolated CI environment. Prove the test fails without the service.

2. Record rerun setup and reconcile observed case IDs and counts.

3. Save E2E-TEST-RESULTS.md in the configured evidence home. Keep separate records per keyless phase.

4. Name the commit the run was against, as a sha that is in this branch's scope, and say what the artifact under test was. A result with no identity is a claim, not a measurement. (MEASUREMENT-INTEGRITY.md §2.4 Is this the artifact I think it is? — identity before result)
5. Build the e2e object using every required field from the adjacent schema, including case IDs. Sanitize all inputs.

6. End the results with one block: a line `<!-- sddflow-record`, the object, then a line `-->`. Inside any JSON string write `>` as `\u003e`, so `-->` never appears inside the block. When the results are rerun, replace the block.
7. Check applicability and obtain required waiver authority.

8. Cite a repository path at a revision, a stable run link or an accessible attachment with its work-item key. Verify access.

9. Run `sddflow:status` to see R6. A results record with no valid block, or whose `ran_against` is not a commit in scope, satisfies nothing; one written before the block existed is the same until this skill is run again.
Use a separate evidence home per keyless phase. Preserve earlier phases.
Keep sanitized evidence only. Never record secrets or raw sessions.

Record case IDs in discovered, executed and skipped arrays. Reconcile them
one for one. Require an actual execution. Identify the suite, build, services, configuration and reset
steps. Keep nested failures visible and preserve sanitized rerun evidence.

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

## Sources

(LIVE-E2E-VERIFICATION.md §2 What Qualifies)
(LIVE-E2E-VERIFICATION.md §4 Evidence home)
(LIVE-E2E-VERIFICATION.md §4.1 Durable citations)
(LIVE-E2E-VERIFICATION.md §5 When It's Required)
