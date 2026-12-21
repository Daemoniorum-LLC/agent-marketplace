# Code Review

**Version:** 2.11.3
**Status:** Public Domain
**Authors:** Claude (Sonnet 5) + Human
**Date:** 2026-12-21
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

**Minor changes** (LIFECYCLE.md §1.2). Review the diff and record findings, gaps and the exact reviewed revision in the combined record. Repeat on changes. Separate files, scores and subject digests below apply to Standard and Critical.

Code Review is the practice of self-reviewing a diff — applying the same
lens a second reviewer would — before that diff is pushed anywhere. The
point isn't ceremony: it's catching what a second
reviewer would flag, locally, first, so the round trip of push → reviewer
comment → address → push again happens less often. For Standard and Critical the review is scored
against a ten-category Review Map (§6) whose headline is the worst
category, never an average, and it always ends with what the review could
not verify.

---

## 1. Why This Exists

Work that becomes a change request is often reviewed by a second actor: a
person, an automated reviewer, or both. Every comment that second reviewer
leaves triggers a whole additional round — address, commit, push, wait,
repeat. Some of that is unavoidable (genuine
disagreements, things only a second pair of eyes catches) — but some of it
is exactly the kind of thing a careful self-review would have caught
first. This doc formalizes doing that self-review before the round trip
starts, not after.

This document covers the author's review before a push (§2 to §6) and the change-request
description (§7). The second reviewer's review and the human lead's merge decision (S4) are in
`LIFECYCLE.md` §3.

## 2. What To Run

For Minor, check the affected categories, resolve findings and recheck the final
revision before pushing. Record findings, resolutions and verification gaps in the
combined record. Unresolved defects block the push. No category scores are required.

For Standard and Critical, run the project's **review tool** (a slot in the adoption profile,
`ADOPTING.md` §2): a tool that reviews the staged diff, or a whole branch
against its base, and reports against the Review Map (§6). The best such
tools write the record against the map themselves (ten categories, the
worst as the headline, a Could not verify list) and give each finding a
stable id, so a later round can tell fixed from new. A
team's or company's own review tool is an allowed alternative where that
team's process asks for it.

The tool is one way of applying the Review Map (§6); the map is the lens.
Record what the tool reports against the map's ten categories: each
finding goes under the category it bears on, and a category the tool said
nothing about is marked and scored by hand (§6.2), not left blank.

**Fallback**, if the profile names no review tool or it is not available
in this environment: apply the project's written review conventions, if it
has any; if it has none, review the diff yourself against the same lens —
the Review Map in §6 — rather than skipping the step. Whichever applies,
the record is written against the Review Map (§3, §6).

Fix what the review flags before moving on, and meet the at-push threshold
in §6.3.

## 3. Where It's Recorded

For Standard and Critical keep one `CODE-REVIEW.md` per keyed work item or per keyless phase at the root of its
evidence directory (`ADOPTING.md` §2). Update it in place across pushes alongside
`COMPLIANCE-AUDIT.md` and any `E2E-TEST-RESULTS.md`. For keyless work, start a new record
when the phase changes. Exclude only the current review record under §4.1. Edits to an
earlier phase's records change the subject. Store reusable suites and evidence according to the profile
(`LIVE-E2E-VERIFICATION.md` §3).

Record the level, matched rule and reason from `LIFECYCLE.md` §1.1. For Critical work,
link independent findings and recovery evidence in the change request before S4.

Each review also carries three things:

1. **One line per category** (§6.1). Touched or not touched (§6.2); for a
   touched category, its score and one line of evidence — the finding, the
   test, or what earned the score; for an untouched one, one line saying
   why the diff does not reach it. The Tests row may point to an
   edge-case sub-list below the table (`AGENT-TDD.md` §3.1.1 Edge-Case
   Classes): one line per behaviour, each class tested or N/A with a reason.
2. **The worst category, first** (§6.3), and for anything at 1 or 2, the
   sentence that argues it.
3. **Could not verify** (§6.4). Never omitted.

```markdown
## Review after commit <revision>
**Worst:** Tests 2 — the retry path has no test that fails without it (fixing before push)

| Category    | Touched | Score | Evidence                                              |
|-------------|---------|-------|-------------------------------------------------------|
| Correctness | yes     | 4     | meets Ph2-AC1..AC3; nothing changed outside the work item |
| Security and privacy | no | — | no input, authorisation or data-access path in the diff |
| Tests       | yes     | 2     | `retry_after_timeout` asserts the call count only      |
| …           |         |       |                                                       |

**Edge cases (Tests):**
- retry: Zero / one / many tested; Limit tested (max attempts, and one past); Failure tested; Empty, Ordering, Concurrency N/A — the loop takes no input collection and holds no shared state

**Could not verify:** integration suite not run (needs the staging queue).
No must-fail probe run on the new timeout guard.
```

## 4. When It's Required

Review before any `git push` of this work item's work. For a work item whose `SPEC.md`
breaks the work into multiple phases (`SPEC-FORMATTING.md` §2.4), do this
at the **end of each phase**, alongside updating `COMPLIANCE-AUDIT.md` —
not saved for the very end. A compliance audit for a phase that already
has a code review should cite it as evidence (see `COMPLIANCE-AUDITS.md`
§4.5).

### 4.1 What the review covers

For Minor work compare the exact reviewed revision with the proposed head on each push.
Review again if it changed. For Standard and Critical compare the recorded base commit and subject digest with the proposed
snapshot. Record the algorithm and exact excluded paths. For example, take SHA-256 over
the bytewise path-sorted list of changes from that base. For each path encode the path,
old and new modes and old and new content hashes as length-prefixed byte strings with
an explicit absent marker for additions and deletions. Treat renames as delete plus add.
Use tracked bytes, including binary files and link targets, without following links.

Fix exclusions before review. Exclude only the exact regular review record files for this
work, never a directory, executable, symlink, audit or implementation file. Check excluded
edits separately for accuracy and disclosure on every push. A record-only correction keeps
the subject review current. Missing proof or a changed base, digest or exclusion list requires
a new review. File times cannot establish coverage. An optional push check may enforce
identity, but cannot judge findings. S4 binds to head, base and tested result tree, even for record edits. A change to any of them requires fresh review, checks and S4.

## 5. Diagrams Are Part of the Diff

Review the diagrams alongside the code, because nothing else will. A
structural change — a module added or renamed, a flow's steps reordered, a
gate added, a store or port introduced — leaves the diagrams describing a
system that no longer exists, and that lands silently: the code review passes,
the tests pass, and the diagram is quietly wrong from then on.

If diagrams change only when someone requests a documentation update,
they can stay wrong long after the code ships. Check them during review,
while the diff still shows which components and connections changed.

Two questions, on any diff that changes structure:

1. Which diagram is now wrong? (`DIAGRAMS.md` §3 has the trigger list —
   module, flow, gate, store, port, route — or the project's own table in its
   adoption profile.)
2. If the author added a NEW diagram file, did they say which existing ones
   they checked and why none fit? Extending is the expected answer; a new
   file is an exception that has to be argued. A review that waves through an
   unargued new diagram is how a corpus becomes forty files nobody reads
   (`DIAGRAMS.md` §4).

A change that genuinely needs no diagram update is the common case — say so
and move on. What must not happen is the question going unasked.

## 6. The Review Map

For Standard and Critical, score the diff on ten categories, 1 to 5, following a
ten-category change-request review rubric; the wording below is this kit's own. The
score says **how closely a human has to read that part of the diff: 5,
they can skim it; 1, spend your hours here.** It is a map of where the
next reader's attention should go, drawn by the reviewer who has already
been there.

The map is the lens, whichever tool applies it (§2). Most of its rows
score rules another document owns, and the last column names that owner
instead of restating the rule: the map scores the rule for one diff, and
the owning document still owns it. `ARCHITECTURAL-CONSTRAINTS.md` §7
Relationship To The Rest Of The Kit draws the line between the two
documents — review asks whether this change is correct, that document asks
whether the shape it leaves is workable. The Design, Simplicity, Reuse,
Maintainability and Observability rows are where review applies that
document's rules to a single change. The Security and privacy row applies
`SECURITY.md`, and the Performance and resources row applies
`QUALITY-ATTRIBUTES.md`. Both, and the Observability row, also score the
change against the targets in the spec's quality profile and threat model,
and cite their evidence.

### 6.1 The Ten Categories

Between the two described columns: **4** — no open finding; a reviewer can
skim it after one look. **3** — correct, but a reviewer has to read it to
confirm that, or one minor finding is open. **2** — a finding of the kind
in the right-hand column is open, with a mitigation. **1** — such a finding
with no mitigation, or one on an authorisation or data-access path. The
record at push scores the diff as it stands then, after fixes.

| Category | 5 looks like | 2 or 1 looks like | Where the rule lives |
|---|---|---|---|
| Correctness | The behaviour that changed is the behaviour the work item names, and each edge the change reaches is handled; a failure of a dependency the spec lists is handled as the spec states, and what people use can be reached by keyboard and read by a screen reader | Wrong on an edge the change reaches; a dependency call with no stated failure behaviour; a screen or control people use that a keyboard or screen reader cannot reach; behaviour changed that the work item does not name without an approved scope change (where a project gates changes behind flags: changed outside the flag) | `AGENT-TDD.md` §2.5 A Test Nobody Has Seen Fail, §3.1.1 Edge-Case Classes; `SPEC-DRIVEN-DEVELOPMENT.md` §1.4 Scope changes, §4.3 Pseudocode, Not Binding Code (the spec decides which edges matter); `SPEC-FORMATTING.md` §3.4 Acceptance Criteria Notation; `QUALITY-ATTRIBUTES.md` §9 Data Integrity, §10 Compatibility (a changed interface or stored shape is an edge the change reaches), §6 Reliability and §8 Accessibility (a failure path, or anything people use, is an edge the change reaches) |
| Design and placement | Each piece sits in the layer that owns its concern; state lives exactly as long, and is visible to exactly whom, it should | Logic in the wrong layer; state kept past the request that made it, or visible to callers who should not see it | `ARCHITECTURAL-CONSTRAINTS.md` §3.4 State That Outlives the Request, §3.3 One reason to change |
| Simplicity | The smallest change that does the job; nothing speculative | An abstraction with one caller, an option nobody asked for, a framework where a function would do | `ARCHITECTURAL-CONSTRAINTS.md` §3.5 One Rule, One Place |
| Reuse | Existing code used; each rule written once | A second copy of logic that already exists, so two places now have to be kept in step | `ARCHITECTURAL-CONSTRAINTS.md` §3.5 One Rule, One Place |
| Conventions | Reads like the code around it — naming, error style, layout, the repo's idioms | A new local dialect; a pattern the repo has moved away from; a structural change with its diagram left stale; a spec changed with its companion left at the old version; a name in code, tests or messages that is not the spec glossary's word for that thing | The project's agent instructions file; `DOMAIN-MODELING.md` §2 The Glossary; `DIAGRAMS.md`; `SPEC-FORMATTING.md` §2.6 The Companion for Human Readers; `ARCHITECTURAL-CONSTRAINTS.md` §3.6 Names and Why-Comments; this document §5 Diagrams Are Part of the Diff and §7 The Change-Request Description Is Part of the Diff |
| Tests | Every changed behaviour has a test that goes red when its logic is removed or inverted, and each scenario the change touches has its test, seen failing | The point of the change has no test that can fail; a scenario with no test; tests that check a mock or compare text instead of behaviour | `BEHAVIOR-SCENARIOS.md` §7; `AGENT-TDD.md` §3.1.2 From Scenarios to Specification Tests; `AGENT-TDD.md` §2.4 The Evidential Test, §2.5 A Test Nobody Has Seen Fail, §3.1.1 Edge-Case Classes, §4.1 Coverage Theater, §4.2 Mock Everything, §4.5 Unverified Snapshots |
| Performance and resources | No cost that grows with input the change does not bound; every resource released on every path; within the spec's targets | A query or remote call inside a loop; a list with no limit; a whole dataset loaded to filter it in memory; a connection or handle not released on the error path; an unbounded queue or cache; a paid call with no budget | `QUALITY-ATTRIBUTES.md` §4 Performance and Algorithmic Complexity (§4.2 rules 1 and 2 are this row's former text, unchanged in strength: a call added to a hot path is named in the review record, §3; a Limit-class test, `AGENT-TDD.md` §3.1.1 Edge-Case Classes, is the evidence a bound is enforced), §5 Resources and Cost |
| Security and privacy | Who may call a component is decided and checked where the data lives, bounded at the boundary, scoped to the caller; each mitigation the spec's threat model names is in place and its abuse scenario is tested | A gate that fails open; authorisation only in the UI; a secret or personal data in a log line; a query or command built from untrusted input; a new dependency not confirmed; a security check weakened to pass | `SECURITY.md` §4 Secure Defaults (rules 1 to 6 are scored in this row; rules 1 to 5 are its former text, unchanged in strength), §5 Privacy, §6 Dependencies and Supply Chain, §7 Abuse Scenarios, §9 Agent Conduct. Scored against the spec's threat model and data inventory (`SPEC-FORMATTING.md` §2.7). |
| Observability | A failure the code handles still leaves a trace someone will see; the spec's signal plan is in place | A catch that recovers silently; a fallback nobody can tell was taken; a signal the spec names that is never emitted | `ARCHITECTURAL-CONSTRAINTS.md` §4.2 Rules, rule 7 "A handled failure must still be seen" (and rule 3, "Never swallow"); `QUALITY-ATTRIBUTES.md` §7 Observability |
| Maintainability | Every unit within its ceiling, each with one reason to change | A unit grown past its ceiling with no justification; an over-ceiling unit added to instead of split first | `ARCHITECTURAL-CONSTRAINTS.md` §2 Size Constraints, §3 Decomposition |

### 6.2 Touched and Not Touched

For scored reviews, each category is first marked **touched** or **not touched**, and only a
touched category gets a score. Not touched is never written as a 5. A
ten-line change that reaches two categories would otherwise collect eight
free 5s and read as the best-reviewed change of the week, and nobody
reading the record could tell a 5 that was checked from a 5 that was
assumed.

A not-touched mark carries one line saying why the diff does not reach
that category: "no input, authorisation or data-access path changed". A
bare "not touched" is indistinguishable from "not looked at" — the same
reason `COMPLIANCE-AUDITS.md` §4.6 Diagram Currency as an Audit Item will
not accept an N/A without a reason. The call can be wrong, and is worth a
second look: a diff that adds one log line touches Security and privacy if
that line can carry personal data.

**Security and privacy is always touched** by a diff that changes
authentication, authorisation, permissions, secrets, cryptography, the
parsing of untrusted input, build, CI or deployment configuration, or
dependencies (`SECURITY.md` §3.2). Not touched is not open to it for such
a diff, however small. Classify these changes at least Standard before scoring.

Correctness, Tests, Conventions and Maintainability are touched by every
diff that changes executable code or a script. Not touched is open to them
only for a diff that changes no behaviour — documentation, comments,
formatting — and the line says so.

### 6.3 The Worst Category Is the Headline

For Standard and Critical, the record leads with the lowest-scoring touched category. A change with
nine 5s and a Security and privacy 1 is a Security and privacy 1, and the
record says so first.

**No category sits at 1 or 2 at push** unless the review record argues it
in a sentence a reviewer can disagree with, and the change-request description carries
that sentence once it exists (§7 item 7) — the bar that
`ARCHITECTURAL-CONSTRAINTS.md` §2.2 "Justification, not exemption" sets.
"Low risk" and "will follow up" are not arguments. This sits on top of
fixing what the review flags (§2), not in place of it: a flagged finding in
a category that scored 3 is still fixed.

Check review identity before every push (§4.1). On each re-review, act on any category at 1 or 2, any
fall in the worst category, and any new could-not-verify item. Scores
elsewhere move a little between passes even when the code has not; treat
small movement as noise, not as progress or regression.

### 6.4 Could Not Verify

Every review ends with a **Could not verify** list. It is required, never
omitted, and reads "none" only when that is true. Each entry is specific —
what was not checked and why: "integration suite not run: it needs the
staging queue", not "some tests skipped". A suite not run, a live boundary
only mocked, a migration never applied to real data, a platform never
built: each goes here, so the human reviewer's caveat list starts from the
author's instead of from zero.

Per `MEASUREMENT-INTEGRITY.md` §4 Reporting, item 4, and §2.1 Can it fail?
— the must-fail probe, **a review that ran no must-fail probe on a
behaviour it claims works says so here.**

An empty list on a large diff is itself suspicious. A change that spans
many files and several categories almost always contains something the
reviewer took on trust; "none" there is more likely a list nobody wrote
than a review with no gaps. Treat it as a reason to read more closely, not
less.

### 6.5 Why There Is No Letter Grade

The map produces per-category scores, touched flags and a list. It never
collapses them into one letter or one number, for three reasons:

1. **An average hides a 1.** Nine 5s and a Security and privacy 1 average 4.6, which
   reads as good, while the 1 is the only thing the next reader needed to
   know.
2. **Untouched categories inflate small changes.** Counted as 5s, they
   would grade a small diff above a large careful one for having done less.
3. **Scores are judgments, and the same diff reviewed twice can land a
   point apart.** A letter band narrow enough to mean anything flips on that
   noise, so the grade would change when the code did not.

If a tool reports an average anyway, it is not copied into the record or
the change-request description.

**Human-facing work.** Use `UI-UX-DESIGN.md` §7. Under Reuse require the components
searched and why each fails before adding a variant. Under Correctness check the system
revision, human rulings, task results, accessible recovery, evidence gaps and real S3
where required. Reject pending, expired and out-of-scope exceptions. Under Maintainability
trace consumers, migration and tested rollback. Under Security and privacy inspect only
cleared summaries and check the sharing boundary. For a new kit method document the five
admission decisions for human review. Show distinct need, scope and ownership, absence
of duplication, lifecycle and method connections, and verifiable practices.

## 7. The Change-Request Description Is Part of the Diff

Link the durable review record at the reviewed revision and summarize the findings
in the change request. For Minor work the change request itself can serve as the
combined record. Include the applicable items below and identify any verification gaps.

Already required elsewhere:

1. A unit over its size ceiling, with the justification —
   `ARCHITECTURAL-CONSTRAINTS.md` §2.2 Justification, not exemption.
2. A split that could not be done in this change, with the work item filed
   for it — `ARCHITECTURAL-CONSTRAINTS.md` §2.3 The rule that stops growth.
3. The largest file and function the change produces, not only what it
   removes — `ARCHITECTURAL-CONSTRAINTS.md` §5.5 Carve Out While Fixing.
4. When a new diagram file is added, which existing diagrams were checked
   and why none fit — `SPEC-FORMATTING.md` §5.4 Adding to a Diagram vs.
   Adding a Diagram, and §5 of this document.
5. Link durable evidence by revision, run or accessible attachment. Check the links
   in the description as well as the diff (`LIVE-E2E-VERIFICATION.md` §4.1).
6. New shared state in a long-lived process (a static, cache, lock, timer or
   background task), with who else reads or writes it and what happens
   under concurrent access — `ARCHITECTURAL-CONSTRAINTS.md` §3.4 State That
   Outlives the Request.

New in this document, from the Review Map:

7. For Minor, report findings and resolutions without scores. For Standard and Critical,
   give the worst category, its score and the argument for each 1 or 2 (§6.3).
8. The Could not verify list as it stands at this push (§6.4). The human
   reviewer starts where the author's review stopped, and can only do that
   if the change request says where that was.

New from `SECURITY.md`:

9. Every change to build, deployment, permissions, authentication or
   dependencies, even one line, and for each new dependency its name,
   publisher, pinned version and licence, and whether it was checked for
   known vulnerabilities — `SECURITY.md` §6 Dependencies and Supply Chain,
   §9 Agent Conduct rule 6.

New from `QUALITY-ATTRIBUTES.md`:

10. Each quality target in the spec that the diff can move (a hot path, a
    loop over a collection, a resource it opens, a dependency it calls, a
    screen people use), with its evidence: the measured value with workload
    and environment, growth result, observed invariant or conformance checks,
    including how each was seen failing — or
    "could not verify" and why, which also goes in item 8's list —
    `QUALITY-ATTRIBUTES.md` §3 Stating a Target, §11 How Each Area Is
    Verified. A target the diff cannot move is not listed.

The first push can come before the change request exists; the list applies from the
moment the description is written. After that, the last question on every
push is: **does the description still describe this diff?** Recheck the description even after
a record-only edit. Refresh the subject review when §4.1 requires it.

---

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-07-31 | Initial release. Required a pre-push self-review and a check that the review still covers the current change. |
| 1.1.0 | 2026-09-14 | Added §5 Diagrams Are Part of the Diff. Check affected diagrams during review and require a reason for adding a new one. |
| 1.2.0 | 2026-10-08 | Aligned with a ten-category change-request review rubric. Added §6 The Review Map: ten categories scored 1-5 by how closely a human must read each part, a touched/not-touched flag (untouched is never scored), the worst category as the headline with no 1 or 2 at push unless argued, what separates a 4, 3, 2 and 1, which categories every code change touches, a required Could not verify list including any must-fail probe not run, and why there is no letter grade or average. The Performance and Security rules, which no other canon document owns, live in the §6.1 table. Added §7 The PR Description Is Part of the Diff, gathering description requirements other documents already own plus the worst category and the Could not verify list. §2 now records any review, skill or fallback, against the map, and points to the at-push threshold in §6.3; §3 specifies what each review record carries, including an optional edge-case sub-list for the Tests row. |
| 1.3.0 | 2026-11-05 | §2 named a review plugin written for this canon as the tool to run, which writes its record against the Review Map itself and gives findings stable ids across rounds. A company's own review tool stays an allowed alternative where that company's process asks for it. The fallback chain is unchanged. |
| 2.0.0 | 2026-12-13 | Public edition: names no organization, platform or product as a requirement; tool bindings move to the project's adoption profile (`ADOPTING.md`). §1 explains self-review before any second reviewer; §2 runs the profile's review tool or applies the map by hand; §3 records in the evidence home; §4's check becomes an optional enforcement note; §5 and the Conventions row point to `DIAGRAMS.md`. |
| 2.1.0 | 2026-12-13 | §6.1 Conventions row: a spec changed with its companion left at the old version is a failing example (SPEC-FORMATTING.md §2.6). |
| 2.2.0 | 2026-12-13 | §6.1: the Conventions row checks names against the spec glossary (DOMAIN-MODELING.md); the Tests row checks each touched scenario has its test, seen failing (BEHAVIOR-SCENARIOS.md). |
| 2.3.0 | 2026-12-13 | The Security row becomes Security and privacy and points to its new owner, `SECURITY.md`; its former rules are `SECURITY.md` §4 rules 1 to 5, unchanged in strength. §6.2: Security and privacy is always touched by a diff to authentication, authorisation, permissions, secrets, cryptography, untrusted-input parsing, build or deployment configuration, or dependencies. §7 item 9: such changes and each new dependency are named in the description. |
| 2.4.0 | 2026-12-13 | The Performance row becomes Performance and resources and points to its new owner, `QUALITY-ATTRIBUTES.md`; its former rules are that document's §4.2 rules 1 and 2 and §4.3, unchanged in strength. The Observability row also checks the spec's signal plan. §6 intro: no row carries its own rules any longer; rows also score against the spec's quality profile. |
| 2.5.0 | 2026-12-13 | §7 item 10: each quality target the diff can move, with its evidence (measured value with workload and environment, or a growth test seen failing) or "could not verify" and why (`QUALITY-ATTRIBUTES.md`). |
| 2.6.0 | 2026-12-13 | §6.1 Correctness row points to `QUALITY-ATTRIBUTES.md` §9 Data Integrity and §10 Compatibility. §7 item 10 cites §11, renumbered there. |
| 2.7.0 | 2026-12-13 | Correctness row covers reliability and accessibility; the Security and privacy row scores rules 1 to 6 and restores "who may call a component"; §3 says the review record is a file for each work item, distinct from this document, and that the evidence home also holds the live-run record but not the live suite; a scope note points S4 to `LIFECYCLE.md`; "PR" and "ticket" become "change request" and "work item" and §7 is renamed; the cited LIVE-E2E heading is corrected. |
| 2.8.0 | 2026-12-13 | Bind self-review to base and content, cover keyless work and all target forms. |
| 2.8.1 | 2026-12-13 | Limit keyless review records and their exclusions to the current phase. |
| 2.9.0 | 2026-12-13 | Apply existing categories to design changes and admission. |
| 2.10.0 | 2026-12-13 | Record risk level and Critical evidence alongside design review. |
| 2.10.1 | 2026-12-15 | Use a placeholder for the commit in the sample review. |
| 2.11.0 | 2026-12-15 | Use a combined Minor record and durable evidence links. |
| 2.11.1 | 2026-12-15 | Apply scoring only to Standard and Critical and specify Minor finding resolution. |
| 2.11.2 | 2026-12-15 | Align scope, security review and revision binding with the lifecycle. |
| 2.11.3 | 2026-12-21 | Explain when to request diagram updates without relying on project statistics. Generalised earlier history wording without changing any rule. |
