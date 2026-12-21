# Methodologies

A free, stand-alone kit of methods for building software with AI agents. It assumes no particular
agent tool, code host, tracker or coordination service, and every document is released into the public
domain (CC0 1.0 Universal).

The kit is for teams and individuals who let AI agents write specs, tests and code, and want the
result to be something a person can trust: the spec leads and stays current, tests are written as
specification and seen to fail, measurements are shown to be able to fail, and named humans decide at a
few named points.

## Start here

[Methods](#the-documents-in-reading-order) · [Examples](#examples) · [Practice](#practice)

- **[Adopting the Kit](ADOPTING.md)**: five steps, the adoption profile where your project names its
  own tools and people, and a short note for your agents.
- **[Lifecycle and Sign-offs](LIFECYCLE.md)**: the stages a piece of work passes through, which document
  owns each, and the decisions only the human lead makes.

Agents choose Minor, Standard or Critical using [Lifecycle §1.1](LIFECYCLE.md#11-choosing-the-level-of-review).
[Adopting §5](ADOPTING.md#5-worked-example-of-searching-a-seed-catalogue) follows a fictional change through all seven stages.

## The lifecycle at a glance

```
  S0 -> SCOPE -> SPEC -S1-> BUILD -> VERIFY -> PROPOSE -> REVIEW + MERGE -S4-> AFTER MERGE
                  ^         S2 per    S3 for
                  |         choice    interfaces
                  +---- update the spec when the build finds a gap
```

S0 to S4 are the sign-offs: named humans authorize work (S0), approve intent (S1), resolve open
visible choices (S2), approve real interface evidence (S3) and approve the exact revision
for merge (S4). Approval covers the head, base and tested result tree. A separately
authorized non-agent service may execute the merge. A human must authorize release separately.

For a small reversible correction see the [Minor record](ADOPTING.md#6-minor-change-record-and-worked-example).
For a permission change see the [Critical example](ADOPTING.md#7-critical-worked-example).
[Optional guidance](LIFECYCLE.md#7-optional-lifecycle-guidance) covers goals, release and outcomes.

## The documents, in reading order

| Document | What it is for |
|---|---|
| [Adopting the Kit](ADOPTING.md) | how a project adopts the kit; the adoption profile |
| [Lifecycle and Sign-offs](LIFECYCLE.md) | the stages, their owning documents, and the human lead's sign-offs |
| [Spec-Driven Development](SPEC-DRIVEN-DEVELOPMENT.md) | the spec models reality; discovery updates it |
| [Spec Formatting](SPEC-FORMATTING.md) | how a spec is written: phases, acceptance criteria, preconditions |
| [Domain-Driven Design](DOMAIN-MODELING.md) | the spec's shared words, their boundary, and the domain model |
| [Behavior-Driven Development](BEHAVIOR-SCENARIOS.md) | acceptance criteria as scenarios that can fail |
| [Security and Privacy](SECURITY.md) | risk screening and threat models, secure defaults, personal data, and rules for agents |
| [Quality Attributes](QUALITY-ATTRIBUTES.md) | testable targets for speed, resources, reliability, observability, accessibility, data integrity and compatibility |
| [UI/UX Design](UI-UX-DESIGN.md) | project design systems, task research, an optional starter and evidence from real use |
| [Agent-TDD](AGENT-TDD.md) | tests as executable specification |
| [Architectural Constraints](ARCHITECTURAL-CONSTRAINTS.md) | the limits applied while building: size, decomposition, failure design |
| [Architecture Diagrams](DIAGRAMS.md) | where diagrams live, when they change, and extending over adding |
| [Live E2E Verification](LIVE-E2E-VERIFICATION.md) | proving it works against things actually running |
| [Compliance Audits](COMPLIANCE-AUDITS.md) | spec against implementation, line by line |
| [Code Review](CODE-REVIEW.md) | self-review before the diff leaves the machine |
| [Measurement Integrity](MEASUREMENT-INTEGRITY.md) | establishing that a check examined something, and can fail |
| [Agent Documentation](AGENT-DOCUMENTATION.md) | documentation written for agents to consume |
| [Project Coordination](PROJECT-COORDINATION.md) | shared work, handoffs and lessons learned |

## Adding a method

Require human review of five points in the change request. Name the distinct problem,
define scope and ownership, explain why existing methods cannot cover the task
without duplicating rules, connect the work to lifecycle stages and related methods,
and demonstrate practices with verifiable outcomes. Extend an existing method when it
already owns the task. There is no numerical cap. Keep this table, method filenames
and site navigation in agreement. A matching inventory cannot establish admission.

## Why a repository carries its own copy

Spec-Driven Development requires a repository to carry the methodology it follows, so that an agent
working in it reads the method from the same place as the code. Copy the kit whole into each
repository that follows it, and keep your project's own settings in the adoption profile, outside the
kit folder, so that a newer kit can replace the old one without touching them.

## Examples

### How much documentation do I need?

Start with the highest risk in the whole change. Use the [review rules](LIFECYCLE.md#11-choosing-the-level-of-review)
again if scope grows. These three independent stories use the seed catalogue from
[Adopting](ADOPTING.md#5-worked-example-of-searching-a-seed-catalogue).
All people, decisions, revisions and results in the catalogue stories are fictional.
The named specs and companions below are teaching excerpts. They omit the complete numbered
sections 0–11, full integration and threat analysis, history, companion sections and source
comments. Use [the full format](SPEC-FORMATTING.md) for a project. The examples and starters
are available in the site index and offline guide. Method-only synchronization omits this index.

| Change | Why this level | What to keep |
|---|---|---|
| [Correct a label](#minor-label-correction) | Minor. Only the spelling changes. | One record from intent through merge. |
| [Find seeds](#standard-catalogue-search) | Standard. Readers gain a new way to narrow a public list. | Spec, [companion](#search-companion), scoped risks, quality targets, audit and review. |
| [Delete an account](#critical-account-deletion) | Critical. Private data and irreversible writes are involved. | Standard records plus complete risk and data coverage, independent review and rehearsed recovery. |

If the label changes what a person consents to, stop. Reassess the boundary even if the diff is one word.
For a real example, read the [guide search case study](#case-study-offline-search).
To start writing, go to [Practice](#practice).

### Minor label correction

**SEED-7 · Intent v1 · 12 December 2026.** Mira asks for “Sun exposure” in place of “Sun exposre”.
Keep the filter values and the adjacent “Soil” label. Mira confirms Minor under rule 2 and approves
this intent at S1 and the spelling at S2. One reversible string edit. No change to inputs, data,
dependencies, trust, contracts or delivery. Undo by reverting the string.

**Results · 13 December.** The accessible-name test failed on R7 and passed on R8.
The Soil label and filter results stayed identical. Keyboard focus stayed visible at 200% zoom.
Mira accepted the rendered screen and focus capture in SEED-7/view at S3. Mira reviewed R7 to R8,
found only the intended edit and no gaps. Mira approved tested tree T8 at R8 against R7 at S4.
Mira checked the base, fast-forwarded to R8 and verified the integrated label. Closed.

### Standard catalogue search

**FIND-SPEC.md · v1.0.0 · Draft · 13 December 2026 · SEED-8 · Read at R8.**
Companion [FIND-SPEC-human.md](#search-companion). Standard under rule 3. This extends a public
list without changing its contract. One phase. First draft. S1 and visible choices pending.

**Mira at S0.** “I want to find a mint I can plant in shade without losing my place in the catalogue.”

**Model and contract.** A card has an immutable ID, display name and boolean shade flag.
The loaded snapshot holds at most 100 cards with names up to 80 characters. A match contains
the trimmed query in its name, ignoring ASCII case. Other characters compare literally.
An empty query matches every name. Apply the shade condition as an intersection. Keep source
order and duplicate names. Never fetch another page. Unlike the shade-only example, this
request includes text search.

**Proposed interface.** Ask separately about “Find seeds”, “Shade only”, the unchecked default,
“Clear” and the empty message “No seeds match”. Apply immediately so a second submit action
is unnecessary. Keep focus in the edited control. Clear resets both fields and focuses search.
Ask separately about “Catalogue unavailable”, “Use 64 characters or fewer” and the
count pattern “1 seed” or “N seeds”. Announce the count politely. On invalid card data, show “Catalogue unavailable” instead of a partial list.

**Data and threats.** The browser reads public cards from the existing loader. Treat names and
queries as untrusted text. Use literal comparison and text nodes. Keep the query and flag only
in page memory until reset or close. No analytics, URL changes, storage or requests.
Reject queries above 64 characters with a visible explanation and retain the last valid list.

**Phase 1 acceptance and quality.** Start with Mint (sun), Apple mint (shade) and Fern (shade).
Run each check against the unfiltered baseline first. Keep the failing observations.

Each row is a separate scenario. Given the sample cards unless specified, perform one action.

| Criterion | Given | When | Then |
|---|---|---|---|
| Ph1-AC1 | All cards | Enter “ MINT ” | Both mints appear in source order |
| Ph1-AC2 | Both mints | Select shade | Only Apple mint remains |
| Ph1-AC3 | Filtered list | Clear | Original IDs and order return unchanged and search has focus |
| Ph1-AC4 | All cards | Enter “rose” | Zero and “No seeds match” appear |
| Ph1-AC5 | Empty snapshot | Load | Count is zero |
| Ph1-AC6 | Missing shade field | Load | Only the unavailable error appears |
| Ph1-AC7 | All cards | Enter 64 letters | Query runs without length error |
| Ph1-AC8 | Valid list | Enter 65 letters | Length message appears and prior list remains |
| Ph1-AC9 | Length error | Shorten to “mint” | Error clears and both mints return |
| Ph1-AC10 | 100 cards | Edit one query | At most 100 visits and no requests |
| Ph1-AC11 | Markup-like name | Search for literal markup | Text remains inert |
| Ph1-AC12 | Synthetic query | Clear | No query copies in storage, history or logs |
| Ph1-AC13 | Keyboard and speech enabled | Select shade | Focus stays and the new count is spoken |

#### Search quality profile

| Area | Target and verification |
|---|---|
| Security | Inert names and queries, AC11 |
| Privacy | Zero persisted copies, AC12 |
| Performance | Single pass over 100 cards, AC10 |
| Resources | No network calls, AC10 |
| Reliability | Recover on the next valid edit, AC8–9 |
| Observability | Visible count and distinct failure states, AC4–6 |
| Accessibility | WCAG 2.2 AA, AC3 and AC13 with a silent negative control |
| Integrity | Compare original card bytes and order, AC1–3 |
| Compatibility | Repeat AC1–13 in each agreed desktop browser at 320 CSS pixels and full width |

The count and error state expose outcomes. No server monitoring changes apply to this local operation.
No migrations or external interface changes. Verify the loader bounds before build. Resolve the wording
and supported browser list with Mira. Run the full regression suite and capture S3 evidence.
No execution evidence yet. Record each result in the [audit](#audit-starter) and bind the
[review](#review-starter) to the tested revision.

### Search companion

**FIND-SPEC-human.md · v1.0.0 · Draft · 13 December 2026 · SEED-8.**
[Technical agreement](#standard-catalogue-search)

Type “mint” to see both mints on this page. Choose shade to keep only Apple mint.
Clear brings the whole page back. Use up to 64 characters. A longer search leaves your last results in place.
Other pages stay outside the search. Your words stay on
this page and disappear when you leave. A damaged list should tell you it cannot load.

Mira needs to confirm the labels, starting state and browsers. Before accepting the screen,
try it without a mouse and listen for the new count. We still need to show this works.

### Critical account deletion

**ERASE-SPEC.md · v0.1.0 · Draft · 14 December 2026 · SEED-9 · Read at A20.**
Companion [ERASE-SPEC-human.md](#deletion-companion). Critical under rule 1 for private
data, permissions and irreversible writes. First draft. S1 pending. One phase.

**Mira at S0.** “I want to leave the catalogue and know when my saved list is gone.”
This variant has accounts. Public cards remain. Only the signed-in owner can remove their account.
Scope assumes one catalogue database and an independent append-only deletion journal (the restore ledger).
No exports, mail or third-party processors. Confirm the inventory and retention policy before S1.

**Contract.** Propose a confirmation showing the loss and backup period, with Cancel initially
focused. Ask for S2 on each choice. Authenticate the owner from the session. Lock the owner,
then durably append a deletion order before erasing any rows. The journal assigns a sequence,
records actor, action and time and immediately denies access and saves for that owner.
Every access path must consult it and fail closed if unavailable. Remove account, sessions
and list in one local transaction. Retry pending orders idempotently after interruption.
Confirm completion only after the transaction commits. Lost responses require support to
check state before claiming success. Cancel is available only before submitting the order.

#### Deletion inventory

| Data | Kind and purpose | Store and readers | Retention and disposal | Forbidden destinations |
|---|---|---|---|---|
| Session, authentication proof and single-use token | Secret, verify owner | Protected request to account service | Discard proof and token after use, revoke sessions on deletion | Logs and cache |
| ID, email, verifier and saved IDs | Private account and list | Catalogue database, scoped service credential | Remove on deletion | Logs and exports |
| Encrypted snapshot | Private recovery copy | Backup vault, dedicated restore identity | Destroy by day 30 | Production before reconciliation |
| Keyed actor and owner IDs, delete action, time and sequence | Restricted audit and restore record | Independent journal, service appends, restore worker and auditors read with distinct credentials | Purge on day 31 after completion if snapshot disposal is verified. Otherwise purge immediately upon verification. | General logs and clients |
| Outcome counts | Aggregate monitoring | Operations metrics, operators | Delete after seven days | Individual profiles |

**Recovery.** Disable writes and isolate the restored snapshot. Obtain the authoritative
high-water mark through the failure point from the independent journal service after fencing
writers. Verify complete authenticated coverage from the snapshot checkpoint to that mark.
Apply every deletion including pending orders. Verify the second owner is intact. Never use
a restored local sequence as proof of freshness. Keep the service closed on missing, stale,
expired or unverifiable coverage. Roll back application code only with these guards intact.

**Phase 1 scenarios.** Given two synthetic owners with 100 entries each and a shared public
card, vary one condition at a time. Retain sanitized counts and outcomes.

- Ph1-AC1. Given authentication older than five minutes, when deletion is requested, then reject with no writes.
- Ph1-AC2. Given a forged request token, when deletion is requested, then reject with no writes.
- Ph1-AC3. Given a consumed token, when replayed, then reject without another order.
- Ph1-AC4. Given a supplied owner ID, when submitted, then reject with no writes.
- Ph1-AC5. Given the confirmation, when cancelled, then all data stays intact.
- Ph1-AC6. Given a valid order, when committed, then only that owner disappears and all their sessions fail.
- Ph1-AC7. Given a pending order, when an old client saves, then deny the write.
- Ph1-AC8. Given a journal outage, when deletion is requested, then fail closed without erasure.
- Ph1-AC9. Given a durable order, when a local write fails, then roll back local rows and keep access blocked.
- Ph1-AC10. Given interrupted cleanup, when retried, then finish exactly once with one audit order.
- Ph1-AC11. Given a committed deletion, when the response is lost, then support sees completion.
- Ph1-AC12. Given total catalogue loss and an older backup, when restored with current coverage, then the deleted owner stays absent and the other owner matches.
- Ph1-AC13. Given total loss and a present but stale journal copy, when restored, then reopening is blocked.
- Ph1-AC14. Given no authoritative checkpoint, when restored, then reopening is blocked.
- Ph1-AC15. Given a gap below the checkpoint, when restored, then reopening is blocked.
- Ph1-AC16. Given a keyboard user, when confirmation opens, then Cancel has focus and consequences are announced.
- Ph1-AC17. Given a completed deletion, when logs are inspected, then only restricted audit data identifies the actor.
- Ph1-AC18. Given an expired snapshot, when retention runs, then the snapshot is destroyed before its covering journal records.
- Ph1-AC19. Given ten concurrent owners, when each confirms once, then each finishes within two seconds in staging.
- Ph1-AC20. Given a rolled-back write, when five minutes elapse, then operations has an alert.

#### Deletion quality profile

| Area | Target and verification |
|---|---|
| Security | No unauthorized orders, AC1–4 |
| Privacy | No credentials or raw IDs in logs, AC17–18 |
| Performance | Two seconds per owner, AC19 |
| Resources | One cleanup transaction per successful first attempt, trace AC19 |
| Reliability | No duplicate orders or premature reopening, AC8–15 |
| Observability | One outcome per attempt and alert within five minutes, AC20 |
| Accessibility | WCAG 2.2 AA and understood consequences, AC16 and representative user observation |
| Integrity | Compare both owners and public cards, AC5–6 and AC12 |
| Compatibility | Reject stale saves from older clients, AC7 |

**Residual decisions for Mira.** Can encrypted copies remain for 30 days after erasure?
Recommend the shortest tested retention and disclosure before confirmation.
May pseudonymous audit records outlive the backup? Recommend one additional day with restricted
access and expiry checks. Can an unavailable journal keep the service closed? Recommend yes
until coverage is proven. All decisions remain pending.

**Stop conditions.** Require full regression, UI evidence, independent final review with
findings and resolutions, and a total-loss rehearsal before S4. All are outstanding.
Observe representative users explaining the irreversible step before release. Require separate
named human release authorization for the exact artifact even after merge.

### Deletion companion

**ERASE-SPEC-human.md · v0.1.0 · Draft · 14 December 2026 · SEED-9.**
[Technical agreement](#critical-account-deletion)

Cancel keeps your account. Confirming after signing in again removes your account and saved
seeds and signs you out everywhere. Public seed descriptions stay. We cannot undo this.
Private copies can remain in protected backups for up to 30 days. A separate record keeps a coded reference to who requested deletion and when.
Recovery stays offline until every deletion is accounted for. The record stays at least
31 days after completion and until the older backups are gone.

If the confirmation never arrives, contact support to check whether removal finished.
Before launch, Mira must confirm what we keep and for how long. A second reviewer must check
the final change. We must also show that recovering the service keeps deleted accounts out.

### Case study offline search

**Paraphrased requirement.** No readers participated. A listener must be able to distinguish
identical headings by document, reach the chosen section and return to the same result.
If your copy lacks the offline guide, use the following checks on a local search prototype.

**Technical reconstruction.** This teaching summary follows the guide’s historical search
walkthrough. It covers one behavior. The early combined document reused a heading identifier.
A correct-looking link could open the wrong method. The lead chose a document name on each
link and required checking the destination through its opening sentence.

1. Name. Listen to each link alone. Removing the document name should fail this check even
   when both links still work.
2. Destination. Choose Quality Attributes. Its first rule bounds work. Architectural Constraints
   starts with distinct failure modes. Swapping targets should fail only the destination check
   when names and return points are intact.
3. Return. Use Back, Forward and Back again. The chosen result should regain focus.
   Review exposed lost focus on repeated visits. Retaining the return point addressed it.

The historical browser and speech checks measured different things. Neither established reader
preference. In the offline guide, open “How we built this search” and compare the seven
observations with these criteria. Try the same journey yourself before reading the results.

## Practice

Copy one block into a durable record. Replace every bracketed prompt. Keep missing evidence
explicit. A template grants no approval. Use the [spec structure](SPEC-FORMATTING.md),
[security guidance](SECURITY.md) and [quality profile](QUALITY-ATTRIBUTES.md) as you fill it in.

### Minor starter

```text
[Stable ID, date, requester, S0 words, intent version]
Minor rule 2 because [scope, exclusions checked, unchanged contract, undo]
Criteria [change and nearest unaffected case]. Risk, data and quality [checks]
S1 [name, version, decision, date]. S2 per choice [decision or basis]
Before and after [failed test, results by criterion, regression, gaps]
S3 [rendered evidence and signer if UI]. Review [base, head, findings]
S4 [named signer, exact revision, tested tree, base, decision, time]
Integration [authorized executor, result, verified match, follow-up]
```

### Standard starter

```text
[NAME]-SPEC.md [version, status, date, parent, work item, read at, companion]
Standard rule 3 [reason, exclusions checked, recheck each phase]
S0 [person and exact request]. S1 [signer, version and decision]
Terms [examples]. Scope [included and excluded]. Preconditions [proof]
Inputs and states [bounds]. Contract [rule, invariant, failure, recovery]
Integration [dependencies and compatibility]. Data [where, why, lifetime]
Threats [path, control, negative check]. Quality [area, target, workload,
measurement, criterion or justified exclusion]. UI [alternatives and S2]
Phase [outcome]. Ph1-AC1 [given, when, then, failing control, evidence]
Verification [full regression, live checks, S3]. Open issues [owner]
Could not verify [impact and follow-up]. History [version, date, change]
```

### Companion starter

```text
[NAME]-SPEC-human.md [same version, status, date and link to spec]
Who needs this and why [ordinary words]
What changes [before, after, example]. What stays the same [limits]
What can go wrong [consequences, recovery and help]
How to tell it works [observable checks]. Decisions needed [who and when]
What remains unproven [risk and next step]
```

### Critical starter

Copy the [Standard starter](#standard-starter) and companion. Replace the classification
and expand the risk sections with this block. Keep the other Standard requirements.

```text
Critical rule 1 [trigger and affected boundary]
Full inventory [each field, source, readers, writers, stores, transit,
logs, backups, retention, deletion, restore and verification]
Full threat model [asset, actor, boundary, abuse, mitigation, test, risk owner]
For each of security, privacy, performance, resources, reliability,
observability, accessibility, integrity and compatibility [target and proof]
Recovery [stop trigger, owner, steps, rehearsal result, evidence, limits]
Independent review [reviewer, final revision, findings and resolutions]
Block S4 until [required proof and named residual-risk decisions]
Release [separate human authorization, artifact digest, scope and time]
```

### Audit starter

Use the [audit method](COMPLIANCE-AUDITS.md). Repeat the criterion row until every
requirement, mitigation and quality target is accounted for.

```text
[Spec version, phase, revision, author, date and environment]
[Criterion] [expected] [observed] [evidence] [pass, fail or unverified]
Coverage [examined, missing, unexpected]. Regression [scope and results]
Gaps [impact, action, owner, retest]. Risk decision [named human and scope]
```

### Review starter

Use the [review method](CODE-REVIEW.md). Recheck the digest after any edit.

```text
[Author, reviewer, date, level, rule, reason, spec and audit links]
[Base, exact head, tested tree, digest algorithm, digest and covered files]
Checks [tests, controls, gaps, scores and evidence]. Findings [severity,
location, impact, fix, owner, retest and status]
Critical [independent reviewer and recovery evidence]
S3 [UI evidence and decision if applicable]. S4 [signer, exact scope, time]
Merge [authorized executor, branch, permitted actions, expiry, unchanged inputs, result verification]
```

## License

Every document in this kit is released into the public domain under CC0 1.0 Universal.
