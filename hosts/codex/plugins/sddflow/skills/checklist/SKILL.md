---
name: checklist
description: Check the spec's requirements for quality before code is committed, and record the answers where the sddflow gate (R10) reads them. Use after the spec is written or revised and before the first commit with code, and again whenever the spec changes. Ends with a REQUIREMENTS-CHECKLIST record in the evidence directory.
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# sddflow checklist

Use after the spec and before code. The gate's rule R10 reads the record this skill ends with, at every commit that has code, and counts it stale once the spec changes.

The bundled documents are in `${CLAUDE_PLUGIN_ROOT}/methodologies/`. Keep compatible project rules, including stricter ones. Stop on conflicts and ask the human lead.

No other skill does this work, so the whole procedure is here.

For Minor follow the combined record instructions below instead of the separate file steps.

## Inputs

Gather these before writing the record. They are the fields of `record.schema.json` next to this file that the checklist supplies.

- `spec` (object `{path, hash}`): the spec the SessionStart line prints as F6; `hash` is `git hash-object <spec>`.
- `items` (array of strings): the id of every item in the checklist, each `CHK-<n>`. At least one.

## Steps

1. Read the spec F6 finds. Take its acceptance criteria phase by phase, its preconditions, its open questions and its contract decisions. A spec with no phases counts as one phase, and its invariants and behavioural contracts stand in for criteria.
2. Write one item for each of these, about the requirement it concerns:

   | For each | The item asks |
   |---|---|
   | acceptance criterion | is it a claim a test could fail on, and not a task? |
   | acceptance criterion that names a state to demonstrate | can the chosen fixture reach that state? |
   | phase | are there criteria for the edge cases, not only the main path? |
   | precondition | does it have a status, and when unverified, who verifies it and when? |
   | open question | is it decided, or marked as open with who decides? |
   | contract decision | does it have one source, and has the human resolved each open choice directly? |

   The criteria and their notation: (SPEC-FORMATTING.md §3.4 Acceptance Criteria Notation). Preconditions: (SPEC-FORMATTING.md §2.5 Preconditions). Open questions: (SPEC-FORMATTING.md §8 Open Questions Section)
3. Write each item as one line, `- [ ] CHK-<n> (<what it is about>): <the question>`, numbering from the first item up.
4. Answer each one. Check it as `- [x]` when the answer is yes. When it does not apply, check it and write `N/A:` and the reason on the line. When the answer is no, fix the spec first, then check the item; leave it unchecked only while the spec is being fixed, since the gate counts an unchecked line as a miss.
5. Save the list as `REQUIREMENTS-CHECKLIST.md` in the evidence directory the SessionStart line prints as F5.
6. Build the record's object: the Inputs above, plus `record` set to `checklist`, `schema` set to the version the schema's `enum` allows, `commit` set to the output of `git rev-parse HEAD`, and `at` set to the current UTC time (`date -u +%Y-%m-%dT%H:%M:%SZ`). With the object in `$OBJ`, check it:
   `jq -n --argjson schema "$(cat "${CLAUDE_PLUGIN_ROOT}/skills/checklist/record.schema.json")" --argjson value "$OBJ" -f "${CLAUDE_PLUGIN_ROOT}/hooks/lib/schema-check.jq"`
   Write the block only when the output has `"ok": true`; otherwise fix the field each error names and check again.
7. End the checklist with one block: a line `<!-- sddflow-record`, the object, then a line `-->`. Inside any JSON string write `>` as `\u003e`, so `-->` never appears inside the block. When the checklist is made again, replace the block.
8. Run it again whenever the spec changes: the gate compares the spec's hash with the one in the block and counts a changed spec as stale. Keep the answers of items whose requirement text did not change, and answer the rest afresh.
9. Run `sddflow:status` to see R10. A checklist with no valid block satisfies nothing, and neither does one with an unchecked line or an id in `items` that has no line.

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
