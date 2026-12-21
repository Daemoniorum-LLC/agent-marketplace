---
name: spec
description: Asks what the request leaves open, then writes or revises the spec before code is committed, in the shape the sddflow gate (R1) looks for. Use when starting work that changes code and no approved spec exists, or when building showed the spec to be wrong. The record it ends with is a spec file with a numbered list of contract decisions and a Status line.
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# sddflow spec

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
3. For Minor use the linked single record. Otherwise draft the spec and same-version companion next to it as NAME-human.md.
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

Open [the record instructions](ref/clarify.md#selected-records) before drafting.
Follow the combined record steps there for Minor changes.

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

(SPEC-DRIVEN-DEVELOPMENT.md §2.1 The SDD Cycle)
(SPEC-FORMATTING.md §2.5 Preconditions)
(SPEC-FORMATTING.md §8 Open Questions Section)
