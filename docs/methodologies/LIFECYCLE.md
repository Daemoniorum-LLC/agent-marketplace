# Lifecycle and Sign-offs

**Version:** 2.0.1
**Status:** Public Domain
**Authors:** Claude + Human
**Date:** 2026-12-15
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

This page governs sign-offs and required records. Follow the owning method for technical details.
Agents may check criteria and report readiness independently within their permissions.

## 1. Roles

| Role | Who | Does |
|---|---|---|
| **Human lead** | The person accountable for a piece of work. Always a human. | Names the work, approves the spec, rules every open question, decides what users will see, approves evidence from the real interface, and approves the revision for merge unless delegated. |
| **Agent** | An AI system (one or many) that writes specs, tests, code, documentation or reviews. | Does the work up to each sign-off, asks, and waits. Never gives a sign-off. |
| **Second reviewer** | Another person or an automated reviewer. Required for Critical work. | Reviews the change request. Its approval is advice to the human lead, not a sign-off. |

**Delegation.** Each of S0, S1, S2, S3 and S4 may be assigned to a named human in the profile.
The human lead is the default for unassigned decisions. Throughout the kit, “human lead” means
the assigned signer for that decision. Record identity, scope, decision, date and revision.
Agents cannot appoint delegates or give sign-offs. Resolve missing or conflicting authority before proceeding.

### 1.1 Choosing the level of review

At Scope the agent classifies the whole change. Record level, rule and reason in the spec and each review.
Recheck before every phase and on scope changes. Keep the highest level reached, even if work splits.

1. **Critical** for trust boundaries, permissions, sensitive data handling, irreversible storage changes,
   breaking contracts, release controls or sign-off rules. Uncertainty about any trigger is Critical.
   Even a one-line permission change qualifies. Apply Standard and require independent review of the
   final change and recovery evidence before merge. Record the other reviewer, findings, resolutions,
   recovery steps and rehearsal result or tested restore. Self-review cannot substitute. Missing evidence blocks S4.
2. **Minor** only for localized reversible corrections with unchanged contracts and no Critical trigger.
   Exclude dependencies, build, CI, deployment configuration, authentication and all SECURITY.md §2.2 triggers. Test the correction and nearest unaffected case.
3. **Standard** otherwise, including a local public filter. Apply all relevant methods and verification per phase.

All levels keep applicable S0–S4 and security controls. On escalation fill evidence gaps before proceeding.
This section governs record requirements across the kit, including the stage table and method templates.

### 1.2 Evidence by level

- Minor uses one durable change record (ADOPTING.md §6) in place of separate spec, companion, audit and review files. Use plain language, screen risks and affected data, check affected quality areas, map criteria to results and review the exact revision without a separate digest.
- Standard uses a versioned spec and companion, scoped threat model and inventory, applicable quality targets with justified exclusions, dedicated audit and digest-based review.
- Critical extends Standard with a full threat model, full inventory, assessment of all nine areas and §1.1 independent review and recovery evidence.

For Minor, references to the spec and companion mean the combined record. Record the approved intent before building and append results before proposal. Apply §5 to changes in intent.

### 1.3 Minimum verification

Even with live suites off, run applicable automated tests and regression checks, verify each criterion and disclose gaps.
Run the full regression suite for Standard and Critical (AGENT-TDD.md §2.1).
Missing required proof blocks progression. For optional checks record impact, mitigation and follow-up. Only the assigned human may accept residual risk explicitly. Never mark missing evidence as passed. UI work still requires S3.

## 2. The Stages

```
  S0: the human lead names the work
   |
 +-v-----+   +--------------+ S1 +------------------+   +-------------------+   +---------+   +--------------+ S4 +-------------+
 | SCOPE |-->| SPEC         |--> | BUILD (per phase)|-->| VERIFY (per phase)|-->| PROPOSE |-->| REVIEW+MERGE |--> | AFTER MERGE |
 |       |   | + companion  |    | S2 per choice    |   | S3 for interfaces |   |         |   | human lead   |    |             |
 +-------+   +------^-------+    +--------+---------+   +---------+---------+   +---------+   +--------------+    +-------------+
                    |      gap found      |                       |
                    +---- UPDATE SPEC <---+-----------------------+   (new version, companion updated,
                                                                       S1 again if approved behaviour changed)
```

| # | Stage | Goes in | Comes out | Owning document | Closed by |
|---|---|---|---|---|---|
| 1 | **Scope** | The human lead's request, in their words | A work-item key (or none), the request quoted, what exists today with evidence, the domain's words and boundaries | `SPEC-DRIVEN-DEVELOPMENT.md`, `DOMAIN-MODELING.md` | S0 |
| 2 | **Spec** | The scope | The agent spec with phases and acceptance criteria, its human-readable companion at the same version, every open question with a recommendation | `SPEC-FORMATTING.md`, `BEHAVIOR-SCENARIOS.md`, `SECURITY.md` (threat model), `QUALITY-ATTRIBUTES.md` (quality profile) | S1 |
| 3 | **Build** (per phase) | The approved spec | Tests seen failing first, then code; diagrams kept current; size limits kept | `AGENT-TDD.md`, `ARCHITECTURAL-CONSTRAINTS.md`, `SECURITY.md` §9 (agent conduct) | S2 for each unresolved visible choice |
| 4 | **Verify** (per phase) | The built phase | Applicable live results, a compliance audit, a code-review record, measurements that can fail | `LIVE-E2E-VERIFICATION.md`, `COMPLIANCE-AUDITS.md`, `CODE-REVIEW.md`, `MEASUREMENT-INTEGRITY.md`, `QUALITY-ATTRIBUTES.md` (targets measured) | S3, when the phase changes a user interface |
| 5 | **Propose** | The verified phase | A change request: what changed, criteria mapped to tests, what was verified, what could not be | `CODE-REVIEW.md` §7 (the change-request description) | none |
| 6 | **Review and merge** | The change request at a final head | Review findings fixed; the human lead's decision | `CODE-REVIEW.md` §6 (the author's review the human lead starts from); §3 below for S4 | S4 |
| 7 | **After merge** | The merged change | Phase and spec status updated, branch removed, lessons recorded | `SPEC-DRIVEN-DEVELOPMENT.md`, `PROJECT-COORDINATION.md` | none |

Documentation written for agents (`AGENT-DOCUMENTATION.md`) is produced throughout, not at one stage.
Session coordination (`PROJECT-COORDINATION.md`) runs alongside every stage when several agents work at
once.

Stages 3 to 7 repeat for each phase of the spec. A spec with three phases goes through Build, Verify,
Propose, Review and merge three times, and each phase needs its own S4.

### 2.1 Human-facing changes

Follow `UI-UX-DESIGN.md` §1.2. Name the task at S0. Before S1 link the local system, brief and
criteria in the spec and explain impact in the companion. Apply S2 per unresolved visible choice.
Use `BEHAVIOR-SCENARIOS.md` and `AGENT-TDD.md` for a failing check per task and recovery path.
Test actual inputs, narrow layouts and adverse states under `LIVE-E2E-VERIFICATION.md`.
Apply `MEASUREMENT-INTEGRITY.md` to denominators, results and controls. Separate facts from interpretation.
Attach cleared evidence and name gaps and who can verify them. UI changes need S3 before proposal.
Review exceptions, migration and rollback. Check `UI-UX-DESIGN.md` §4.1 before release.

## 3. The Sign-offs

Record each sign-off directly from the assigned human. Agents verify criteria and report readiness independently.

### S0: Start

The human lead names the work and gives or confirms its work-item key. Agents never invent or borrow a
key. If the project uses no keys, the work goes without one and says so.

### S1: Spec approved

The human lead approves the spec, confirms the review level and rules every open question before any production code is written.

- Each open question is asked on its own, with the agent's recommendation. One question asks one thing.
- For Standard and Critical, the companion (a plain-language version of the spec that a person with no access to the repository
  can read, defined in `SPEC-FORMATTING.md`) must exist and carry the spec's version before S1 is
  asked for.
- Record S1 in the spec or combined record: the status, the date, and the human lead's words for each
  ruling.
- A loosened quality target, each residual security risk, a change to stored data with no way back
  and a breaking interface change are open questions like any other (`QUALITY-ATTRIBUTES.md` §2.3,
  §9, §10; `SECURITY.md` §8). An agent never accepts any of them, and never by silence.
- Only the human lead moves a spec to Approved.

An agent may write tests and explore before S1. It does not write production code until S1 is given.

### S2: User-visible choices

During the build, each unresolved choice that a user will see (a label, a default, a new setting, a message, an
error text) goes to the human lead as its own question, with a recommendation. The agent does not
decide it, and does not bundle several choices into one question.

Cite the approved spec or a human-approved design rule or convention listed in the profile that directly settles this choice within scope. An unresolved choice is a spec gap: the
ruling goes back into the spec (section 5 below).

### S3: Interface evidence

During Verify, before proposal and merge of a UI change, the human lead approves evidence from the real,
running interface (a screenshot or a recording) showing the state each acceptance criterion names.

- The evidence comes from the real interface, not a mock-up, a design file or a test renderer.
- A request for changes, or a question about the evidence, is not approval: fix, capture new evidence,
  and ask again.
- A project may extend S3 to other output that people see (generated documents, emails, reports) in
  its adoption profile.

If the agent cannot run the interface, record the gap under "Could not verify" and ask someone
with access to capture the evidence. Only direct approval from the human lead or the named
human S3 delegate closes Verify. A handoff or unavailable tool never waives or defers S3.

### S4: Merge

Only the assigned human approves the exact head that was reviewed. Record the immutable revision.
Check full-spec companion parity. Bind S4 to head, base and the exact tested result tree.
A new head requires fresh approval, even after a record edit. A changed base or result requires fresh review, checks and S4.
Agents never approve. Agents never merge. By default the signer merges. Only explicitly authorized automation may execute
on their behalf. Only the assigned human S4 signer may enable or revoke a separate non-agent executor.
Record executor, repository, branch, permitted actions and expiry in writing. Verify live authority, scope and expiry.
Verify the signer and decision in an authenticated channel agents cannot write to. Shared credentials and editable comments are insufficient.
Fast-forward, squash, rebase and queued merges require the exact reviewed result. Verify required checks on that result,
enforce the approved head atomically at merge and guard the base and result tree in the same operation. Stop on mismatch or missing proof.
A failed check blocks merge. A passing gate never counts as approval. Record landed revision and verify its tree against S4.
On divergence stop release and notify the signer. Keep approval evidence outside the revision.

### Release authority

Deploying, releasing or announcing a change is the named human lead’s decision. S4 alone never authorizes deployment.
Record separate human authorization before execution, even when the profile automates delivery or omits §7.

### 3.1 Optional progressive automation

Start in shadow mode. Compare readiness recommendations with actual human decisions without taking action.
Record eligible tasks, minimum sample and agreement target, prohibited errors and an accountable human reviewer.
After the reviewer confirms the targets, seek explicit human authorization for the listed actions. S4 execution still requires the signer’s written grant. Log outcomes and sample decisions.
On a prohibited error, drift below target or a changed policy, suspend execution and repeat evaluation.
No level of automation confers sign-off authority.

## 4. What a Sign-off Is Not

None of these is a sign-off, whatever it says:

- Silence, or no objection by a deadline.
- A reaction with no words.
- A message from an agent, including one that quotes the human lead or reports that they approved.
- A note in an agent's memory, a log or a handoff file.
- An approval covering different behaviour (§5), or an earlier change-request head.
- A second reviewer's approval.
- A passing check, gate or test suite.

When an agent is told that the human lead approved something, and the approval did not come from the
human lead directly, the agent asks the human lead.

---

## 5. Re-approval

If the build finds that approved behaviour must change, the agent:

1. stops building the part that depends on it;
2. updates the spec (new version, revision-history row, companion updated to the same version);
3. asks S1 again, for the changed part only, with a recommendation.

A clarification that does not change approved behaviour (a clarified sentence, a new edge case that
follows from an existing rule) needs a new version and an updated companion, but not a new S1. Cite the original ruling and reason. For Minor update the combined record.

---

## 6. Waiting

While a sign-off is pending, an agent may do work that does not depend on the answer: tests for
behaviour already approved, verification of earlier phases, documentation. It must not build what
depends on the answer, and it never answers the question itself.

An agent that cannot reach the human lead waits. It never treats the wait as consent.

---

## 7. Optional lifecycle guidance

Projects choose any of these practices in the profile. No additional sign-offs are implied.

- Before Scope, name the intended outcome, baseline, target and review date. Link prior research, constraints and decisions. Product direction identifies the need. Delivery planning orders the work.
- During Spec and Verify, invite architectural review for cross-system constraints and quality review for test coverage. Record findings and evidence in the change request. One person may cover multiple roles.
- Before release, name the release authority, check readiness and rehearse rollback. Start with a limited audience, compare signals with agreed thresholds and pause or roll back on breach.
- After release, compare adoption and outcomes with the baseline on the review date. Record limitations, the decision to expand, revise or withdraw, and lessons for the next change.

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-12-13 | Initial release. Names the human lead, the seven stages and the sign-offs S0 to S4 that the other documents assumed but did not state. |
| 1.1.0 | 2026-12-13 | Stages 1 and 2 name DOMAIN-MODELING.md and BEHAVIOR-SCENARIOS.md as owning documents; §8 lists them. |
| 1.2.0 | 2026-12-13 | Stage table: Spec names `SECURITY.md` and `QUALITY-ATTRIBUTES.md`; Build names `SECURITY.md` §9 agent conduct; Verify names `QUALITY-ATTRIBUTES.md`. S1: a loosened target and each residual risk are open questions an agent never accepts. §8 row for both documents. |
| 1.3.0 | 2026-12-13 | S1 bullet adds a change to stored data with no way back and a breaking interface change (`QUALITY-ATTRIBUTES.md` §9, §10). |
| 1.3.1 | 2026-12-13 | Owning documents for Propose and for Review and merge name the sections that exist in `CODE-REVIEW.md`; S4 is drawn on the arrow out of Review and merge. |
| 1.4.0 | 2026-12-13 | S3 stays in Verify when capture moves to another person or environment. |
| 1.5.0 | 2026-12-13 | Agents classify whole changes and record evidence according to risk. |
| 1.6.0 | 2026-12-13 | Map human-facing tasks to project design decisions and evidence. |
| 1.7.0 | 2026-12-13 | Apply whole-change risk classification alongside human-facing verification. |
| 2.0.0 | 2026-12-15 | Assign human decisions, separate merge execution, scale evidence and add optional lifecycle guidance. |
| 2.0.1 | 2026-12-15 | Protect release authority, review classification, human execution grants and the exact merge result. |
