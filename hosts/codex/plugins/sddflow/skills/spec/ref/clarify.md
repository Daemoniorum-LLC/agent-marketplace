> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

Start with the local kit (index.md §Start here) at the plugin root. Run
`bash "${CLAUDE_PLUGIN_ROOT}/skills/spec/clarify-check.sh" --kit` first.
If the check is unavailable, stop and restore Python 3, the installed plugin and its guides.

1. Ask the human lead for scope (S0). Quote the request. Keep the work-item key
   or record none. Apply the highest whole-change review level reached.
   Retain compatible stricter requirements. Stop migration on any conflict.
   (ADOPTING.md §1 Five Steps) and (LIFECYCLE.md §1.1 Choosing the level of review)
2. Name terms and boundaries. Record observable behavior, risks, limits and
   each user-visible choice. Check the project's design system.
   (DOMAIN-MODELING.md §1.2 Meaning Has a Boundary)
   (BEHAVIOR-SCENARIOS.md §2 The Scenario Form)
   (SECURITY.md §2 The Threat Model)
   (QUALITY-ATTRIBUTES.md §2 The Quality Profile)
   (UI-UX-DESIGN.md §1 Start with the task)
3. For Minor use the single record below. Otherwise draft the spec and same-version companion next to it as NAME-human.md.
   Use the canonical header. In the companion put the spec filename after
   **Companion to:** followed by a comma, a space and version X.Y.Z.
   (SPEC-FORMATTING.md §2.1 Header) and (SPEC-FORMATTING.md §2.6 The Companion for Human Readers)
4. Under a Decisions level-two heading put one question with a recommendation.
   Use “Q1. Which order? Recommend reading order.” then wait. Record only a
   direct answer as “A1. Decided — Reading order.” Continue sequentially. On pause resume
   at the first unanswered choice. Never cap decisions or infer an answer.
   With no open choices the section can be empty. Respect historical records.
   (LIFECYCLE.md §3 The Sign-offs)
5. Before S1 only research, draft and test. Obtain direct approval for the
   entire version. Record Approved (YYYY-MM-DD, by the human project lead)
   only after approval. Run clarify-check.sh with the spec path. A structural
   pass never grants approval. Never rely on Assumed, silence or agent claims.
   Strict and autonomous R1 refuse missing evidence on production commits.
   Learn advises and off does nothing. Human requirements always apply.
   (LIFECYCLE.md §4 What a Sign-off Is Not)
6. Ask S2 separately for each unresolved visible choice. Update both documents
   and history when the plan changes. For changed behavior stop affected work
   and renew S1 for that part. Update diagrams when boundaries change.
   (LIFECYCLE.md §5 Re-approval) and (DIAGRAMS.md §1 Why Diagrams Are Part of the Model)
7. Obtain S3 on the running interface before proposal. Require independent review and rollback evidence for Critical changes.

## Selected records

Use Python 3.9 or later. Work from the repository root. Identify the human
before starting. Mirror the reviewed assignment in docs/PROFILE.md using
`Who gives the sign-offs in LIFECYCLE.md: Alex` and optionally
`Delegates (optional): S1 -> Robin` for a single unambiguous assignment.
Resolve scope conflicts directly. Without a profile the checker recognizes
the explicit role “the human project lead”. Never infer that the role is filled.

Use one primary file under docs/specs or another supported spec folder.
Stage it with the work or include it in the branch. Use a current safe export
for an external record. Stop if none is available. Keep private material out.
A local evidence directory alone cannot supply S1. Inspect dependencies,
constraints and authoritative sources before asking. Cite accessible paths
at a revision or stable run links, verify quoted text and line numbers,
and resolve prerequisites before dependent choices. Preserve old answers
and queues read-only. Never discard a choice based on a score.

Use one labelled line per field in the first 30 lines. For example,
`**Record ID:** label-correction`. Include Version (X.Y.Z), Status,
Human lead, Review level, Scope, Reason, Criteria and a stable Record ID.
Use the lead's name or the explicit project lead role in both Human lead
and the dated Status. Use Standard or Critical for a pair. The companion
must identify the exact primary and version. Keep one `## Decisions`
section even if empty. Preserve every Q and its explicit A in order.

For a reviewed pair with pending headers, retain the exact bytes and use
NAME-decisions.md. Write only the following lines, in order, using the
actual values. Omit Supersedes if both already show the same approval.

    **Version:** 1.0.0
    **Status:** Approved (2026-12-16, by Alex)
    **Supersedes:** Pending S1 in both reviewed documents
    **Primary:** NAME.md SHA256
    **Companion:** NAME-human.md SHA256

Use lowercase hex over each complete file. Confirm any changed binding with
the assigned human. Stop on withdrawal, missing data or conflicting approval.
The checker cannot establish authorship, safe disclosure or truthfulness.

## Minor record

For Minor changes use the combined record in place of the separate spec,
companion, checklist, audit and review. Keep the same obligations. Record
the checklist before implementation. Under `## Findings` append results
mapped to criteria, then record the review and audit on the last revision
that changed work outside the record. Use Review level Minor and a single literal source path as Scope. Record
Intent and Approved intent (version followed by “ — ” and the exact intent),
Risk, Affected data, Quality, Verification, Nearest unaffected test, Rollback
and Checklist. Use the Screen value “Localized, reversible, unchanged
contracts, no Critical triggers” only after checking SECURITY.md §2.2.
Exclude dependencies, authentication, build, CI and deployment settings.
Escalate uncertainty. Obtain new S1 and increment the version on intent change.
Append `**Results:** Passed <criteria and observations>`,
`**Review:** Passed <full commit>` and `**Audit:** Passed <full commit>`
only after those checks pass. Record failures honestly and pause on gaps.
Keep final S4 outside Git.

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
