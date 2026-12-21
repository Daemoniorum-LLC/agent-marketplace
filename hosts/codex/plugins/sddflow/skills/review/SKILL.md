---
name: review
description: Review the work after the last commit and before the push, record it where the sddflow gate (R4) reads it, and prepare the required change-request evidence (R9). Use before git push, at the end of each phase, and before opening a PR/MR. Ends with a CODE-REVIEW record in the evidence directory.
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# sddflow review

Use after the last commit and before the push. The gate's rule R4 reads the record this skill ends with, and rule R9 reads the PR/MR body.

The bundled documents are in `${CLAUDE_PLUGIN_ROOT}/methodologies/`. Keep compatible project rules, including stricter ones. Stop on conflicts and ask the human lead.

Where `reviewflow:review` is installed, use it to do the review; this skill adds where the record goes and what the gate reads. Without it, review the diff yourself against the Review Map, and label it author review. Never substitute this for independent review. Require a distinct context, findings and resolutions on this exact head for Critical work.

For Minor follow the combined record instructions below instead of the separate file steps.

## Inputs

- `worst` (string): the headline category, the worst one the review found.
- `could_not_verify` (array of strings): each thing not checked and why. Required, and may be empty.
- `by` (string): `reviewflow:review`, or the fallback used when it is not installed.
- `base` (string) gives the full base commit.
- `subject` (string) gives the reviewed subject digest.
- `algorithm` (string) is SHA-256.
- `exclusions` (array) lists only the review record if excluded.

## Steps

1. Run author review before each push. Use the appropriate review map and resolve findings. Author review cannot replace independent review.

2. Append to CODE-REVIEW.md in this phase’s evidence home. Start a fresh record on a keyless phase change. Cover each review category, worst first, and record gaps.

3. Build the review object with every required schema field including the subject evidence below. Record current commit and UTC time.

4. End the new section with its own block: a line `<!-- sddflow-record`, the object, then a line `-->`. Inside any JSON string write `>` as `\u003e`, so `-->` never appears inside the block. The gate reads the last block in the file.
5. Rerun on changed head, base or result.

6. End with a Could not verify line that is specific about what was not checked and why. Say so when no must-fail probe was run on a behaviour you claim works. Never omit the line. (CODE-REVIEW.md §6.4 Could Not Verify)
7. Include Worst and Could not verify lines and all applicable Code Review §7 evidence in the proposal.

8. Run `sddflow:status` to see R4. A record with no valid block satisfies nothing: the gate cannot read it, and a record written before the block existed is the same until this skill is run again.
Use a separate evidence home per keyless phase. Preserve earlier phases.
Keep sanitized evidence only. Never record secrets or raw sessions.

For Standard and Critical work include base (full commit), algorithm
(SHA-256), subject (digest of changes) and exclusions (exact paths).
Fix exclusions before review. Only current regular review records qualify.
Use [] or ["CODE-REVIEW.md"] relative to the active phase evidence home.
R4 checks record shape only. Manually verify the review proof.
Check excluded edits for accuracy and disclosure. Compare the digest, base
and exclusions to the reviewed snapshot. Reject any drift or missing proof.
Include Worst and Could not verify lines with evidence in the proposal.
For Critical work require a separate reviewer on the final revision,
findings, resolutions and tested rollback. Include those in the proposal.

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

## Sources

(CODE-REVIEW.md §2 What To Run)
(CODE-REVIEW.md §3 Where It's Recorded)
(CODE-REVIEW.md §4 When It's Required)
(CODE-REVIEW.md §4.1 What the review covers)
(CODE-REVIEW.md §7 The Change-Request Description Is Part of the Diff)
