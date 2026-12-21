---
name: audit
description: Audit the implementation against its spec and record it where the sddflow gate (R5) reads it, before the work is called done or a PR/MR is opened. Use after finishing a spec phase, before claiming a feature is done, or when tests pass but something feels wrong. Ends with a COMPLIANCE-AUDIT record in the evidence directory.
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# sddflow audit

Use before the work is called done. The gate's rule R5 reads the record this skill ends with, and blocks a PR/MR open without a current one in strict mode.

The bundled documents are in `${CLAUDE_PLUGIN_ROOT}/methodologies/`. Keep compatible project rules, including stricter ones. Stop on conflicts and ask the human lead.

No other skill does this work, so the whole procedure is here.

For Minor follow the combined record instructions below instead of the separate file steps.

## Inputs

Gather these before writing the record. They are the fields of `record.schema.json` next to this file that the audit supplies.

- `spec` (object `{path, hash}`): the spec the SessionStart line prints as F6; `hash` is `git hash-object <spec>`.
- `rules` (object `{path, version, hash}`, or null): the project rule file F8 found, its `**Version:**` value as an integer and `git hash-object <file>`; null when F8 found none.
- `tasks` (boolean): true only when a task file was actually read.
- `findings` (array of objects `{id, priority, kind, text, refs}`): each finding, with a priority of CRITICAL, HIGH, MEDIUM, LOW or ACCEPTED and a kind of untested, no-task, orphan-task, deviation, gap, contradiction, rule-conflict or addition. May be empty.
- `could_not_check` (array of strings): what the audit could not check, including "no project rule file" and "no task file" when there is none. May be empty.

## Steps

1. Audit after completing a spec phase, before claiming a feature is done, when tests pass but something feels wrong, and during code review. (COMPLIANCE-AUDITS.md §4.2 When to Audit)
2. Read the spec F6 finds and list its requirements and acceptance criteria. Read the task file `TASKS.md` and the plan `TDD-ROADMAP.md` in the evidence directory when they are there, and the project rule file when F8 found one. Read the implementation, not only the tests, to find what each requirement became, and read the change in scope with its tests.
   Then check each of these, and write a finding of the kind named for each failure:

   | Check | A finding when | Kind |
   |---|---|---|
   | criteria to tests | a criterion has no test that would fail if it were not met | untested |
   | criteria to tasks, when there is a task file | a criterion has no task; a task cites a criterion the spec does not have | no-task; orphan-task |
   | spec to code | the code departs from a requirement, or lacks it, read line by line | deviation; gap |
   | between artifacts | the spec, the plan and the task file say different things about one requirement | contradiction |
   | project rules, when F8 found a rule file | the spec, the plan or the change conflicts with one of its rules | rule-conflict |

   Code that no requirement asks for is a finding of kind addition. With no task file, put "no task file" in `could_not_check`; with no rule file, "no project rule file".
3. Write the audit as a summary table of each requirement with its status and notes, then the details for each requirement: what the spec says with its line, what the implementation does with its file and line, and the status. End with the action items. (COMPLIANCE-AUDITS.md §7.1 Quick Audit Template)
4. Mark each requirement COMPLIANT, DEVIATION or GAP, and give a reason for each deviation or gap rather than leaving a blank.
5. Save COMPLIANCE-AUDIT.md in the configured evidence home for this phase. Keep earlier phases intact.

6. Build the record's object: the Inputs above, plus `record` set to `audit`, `schema` set to the version the schema's `enum` allows, `commit` set to the output of `git rev-parse HEAD`, and `at` set to the current UTC time (`date -u +%Y-%m-%dT%H:%M:%SZ`). A finding of kind rule-conflict is always CRITICAL: raise any that is not before going on, since the gate cannot read an audit that has one below CRITICAL. With the object in `$OBJ`, check it:
   `jq -n --argjson schema "$(cat "${CLAUDE_PLUGIN_ROOT}/skills/audit/record.schema.json")" --argjson value "$OBJ" -f "${CLAUDE_PLUGIN_ROOT}/hooks/lib/schema-check.jq"`
   Write the block only when the output has `"ok": true`; otherwise fix the field each error names and check again.
7. End the audit with one block: a line `<!-- sddflow-record`, the object, then a line `-->`. Inside any JSON string write `>` as `\u003e`, so `-->` never appears inside the block. When the audit is updated, replace the block.
8. When the phase already has a code review, cite that record as evidence in the audit. Audit again after a later commit, or after the spec or the project rule file changes: the gate treats an audit whose `commit` is not the latest commit in scope, or one made against an earlier spec or rule file, as missing. (CODE-REVIEW.md §4 When It's Required)
9. Run `sddflow:status` to see R5. An audit with no valid block satisfies nothing: the gate cannot read it, and an audit written before the block existed is the same until this skill is run again.
Use a separate evidence home per keyless phase. Preserve earlier phases.
Keep sanitized evidence only. Never record secrets or raw sessions.

For Minor changes use the combined record in place of the separate spec,
companion, checklist, audit and review. Keep the same obligations. Record
the checklist before implementation. Under `## Findings` append results
mapped to criteria, then record the review and audit on the last revision
that changed work outside the record. Use the fields in the spec skill.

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
