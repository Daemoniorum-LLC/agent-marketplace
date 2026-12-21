---
name: docs
description: 'Write or change documentation so that it can be verified: pick its type, give it a machine-readable header, use requirement keywords consistently, and run the checklist. Use when writing or changing documentation. Advises only; no sddflow rule serves it and it writes no record.'
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# sddflow docs

Use when writing or changing documentation. No gate rule reads this skill and it writes no record.

The bundled documents are in `${CLAUDE_PLUGIN_ROOT}/methodologies/`. Keep compatible project rules, including stricter ones. Stop on conflicts and ask the human lead.

No other skill does this work, so the whole procedure is here.

1. Decide which type the document is: a spec, a reference, a guide, an architecture document or a session record. Each type has its own purpose, format, way of being verified and way of going stale. (AGENT-DOCUMENTATION.md §2.1 Type Hierarchy)
2. Follow the documentation cycle as a continuous loop: audit what exists, list it in a manifest, generate, verify, then maintain. (AGENT-DOCUMENTATION.md §3.1 Phase Overview)
3. Apply the header for this document type.

4. In specs, write the requirement keywords in capitals, and only with the guide's meaning: absolute, recommended or optional. (AGENT-DOCUMENTATION.md §4.3 Requirements Language)
5. Before calling the document finished, go through the checklist: header, spec and code references, runnable examples, a verification command, cross-references that resolve, no vague language, an entry in the manifest, and verification that passes. (AGENT-DOCUMENTATION.md §11.1 Documentation Checklist)
6. Nothing here writes a record, and no rule blocks on it. A claim in a document that you did not run or open is a claim to mark as unverified.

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

(AGENT-DOCUMENTATION.md §4.1 Header Block)
