# Compliance Audits

**Version:** 2.9.3
**Status:** Public Domain
**Authors:** Claude (Opus 4.5) + Human
**Date:** 2026-12-21
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

**Minor changes** (LIFECYCLE.md §1.2). Use the combined record as a checklist. Map each criterion to its check, result and gaps. Separate audit and companion checks below apply to Standard and Critical.

Compliance Audits are systematic line-by-line comparisons between specifications and implementations. They document what reality IS versus what the spec says it SHOULD BE. This methodology ensures implementations actually fulfill their specifications rather than merely existing alongside them.

---

## 1. Philosophy

### 1.1 Core Principle

**A compliance audit documents reality, not aspirations.**

The spec describes our desired model of reality. The implementation is what we actually built. A compliance audit is the honest accounting of how these differ.

### 1.2 Why Audits Matter

Without audits, teams fall into "spec-adjacent development":

| Pattern | Description | Outcome |
|---------|-------------|---------|
| Spec-Driven | Implement against spec, verify line-by-line | Working system |
| Spec-Adjacent | Read spec, write "related" code, claim done | Facade |
| Spec-Decorative | Spec exists, ignored during implementation | Documentation theater |

The difference between spec-driven and spec-adjacent is the audit. Without verification, you don't know which pattern you're in.

### 1.3 The Audit as Mirror

An audit forces honesty:
- "I implemented resumable imports" vs "Here is where the importer commits the records and checkpoint together"
- "Tests pass" vs "Here's what each test proves about which spec requirement"
- "Recovery complete" vs "Here is the evidence for each requirement after an interrupted write and restart"

---

## 2. Audit Structure

For Standard and Critical keep one `COMPLIANCE-AUDIT.md` per keyed work item or per keyless phase in the evidence
directory (`ADOPTING.md` §2), beside `CODE-REVIEW.md` and any `E2E-TEST-RESULTS.md`.
Update it in place across pushes. For keyless work, preserve earlier phases and start
a fresh audit in the new phase directory.

### 2.1 Header

```markdown
# [Component] Spec Compliance Report

**Version:** 1.0.0
**Date:** 2026-02-07
**Spec Version:** [SPEC-NAME].md v[X.Y.Z]
**Implementation:** path/to/implementation/files
```

### 2.2 Summary Table

Immediately show overall status:

```markdown
## Summary

| Category | Compliant | Violations | Notes |
|----------|-----------|------------|-------|
| Type Architecture | **YES** | 0 | Exact match |
| API Contract | **PARTIAL** | 2 | Documented deviations |
| Stream Management | **NO** | 3 | Missing implementation |
| Data Integrity | **YES** | 0 | Property tests pass |
| **OVERALL** | **NO** | 5 | Worst row: Stream Management |
```

OVERALL is the worst row's status, never a blend: averaging a NO into a
PARTIAL hides the one row the reader most needs. `CODE-REVIEW.md` §6.5 Why
There Is No Letter Grade makes the same refusal for review scores.

### 2.3 Line-by-Line Comparison

For each spec requirement, show:

````markdown
### 3.1 Import checkpoints

**Spec (lines 72–73)**

Save the imported records and the next read position atomically.
A failed write must leave both unchanged.

**Implementation (importer.rs, lines 80–83)**
```rust
save_position(batch.end)?;
write_records(batch.records)?;
```

**Status** NON-COMPLIANT

**Gap** The position can advance before the records are stored.
If the second call fails, the next import skips those records.

**Fix priority** Critical. Commit both writes in one transaction and
test recovery after an interrupted write.
````

**One row per scenario.** When the spec writes criteria as scenarios
(`BEHAVIOR-SCENARIOS.md`), each scenario is its own requirement here, and each
row of a scenario outline is checked: the scenario's id, the test that checks
it, whether that test was seen failing, and the status. A scenario with no
test is a GAP, whatever the code does.

```markdown
| Scenario | Test | Seen failing | Status |
|----------|------|--------------|--------|
| Ph2-AC3 A week-overdue invoice gets one reminder | spec_ph2_ac3_week_overdue_invoice_gets_one_reminder | yes | COMPLIANT |
| Ph2-AC4 row days=6 | spec_ph2_ac4_grace_period[6] | yes | COMPLIANT |
| Ph2-AC5 No billing contact on file | none | — | GAP |
```

### 2.4 Documented Design Decisions

When implementation intentionally deviates from spec:

```markdown
## Documented Design Decisions

### Vocabulary Uses Dynamic Slice Instead of Fixed Array

**Spec (line 117):**
```
meta: shared fixed-size array of (u32, u16), length V   // size fixed by a const generic
```

**Implementation (vocabulary module, line 28):**
```
meta: shared slice of (u32, u16)                        // length known at run time
```

**Justification:** Required by the implementation. A fixed-size array of
vocabulary size is built on the stack before it moves into the shared
pointer, and
at real vocabulary sizes that overflows a worker thread's stack. A slice is
built on the heap directly. The const generic V is verified at construction
time instead. Runtime behavior is identical; only compile-time size
verification is lost.

**Accepted:** YES - required by the implementation (§2.4).
```

A difference in internal structure that satisfies the spec's behavioural
contracts is compliance, not a deviation (`SPEC-DRIVEN-DEVELOPMENT.md`
§4.4 Compliance, Not Conformance), and needs no necessity argument. A
deviation in behaviour, or in a guarantee the spec states, is accepted
only when the spec or work item asked for it, or the implementation cannot
work without it, and the Justification says which. The example above is a
deviation because it gives up a guarantee the spec states, compile-time
size checking, and it qualifies on the second ground. "Better", "more
flexible" or "might be useful" is not a justification, and neither is
ergonomics unless the alternative is unsafe or cannot be built; calling
unrequested capability a design decision does not make it one (see §2.5).

### 2.5 Non-Violations

Document things that look different but are acceptable. A difference in
internal structure that satisfies the spec's behavioural contracts is
compliance (`SPEC-DRIVEN-DEVELOPMENT.md` §4.4 Compliance, Not
Conformance); list it here so the next reader does not raise it again, and
it needs no necessity argument. A difference in behaviour, or an added
externally visible capability, is a non-violation only when the spec or
work item asked for it, or the implementation cannot work without it, and the
audit states which.

**GOOD - Each addition names its necessity:**

```markdown
## Non-Violations (Required Additions)

1. **VocabBlob enum vs Mmap** - Needed to meet the spec: it requires
   loading a vocabulary from bytes already in memory, which a
   memory-mapped file alone cannot hold.

Each addition is needed to meet the spec, not merely compatible with it.
```

Capability nobody asked for is not a non-violation, even when it breaks no
part of the spec. It is unreviewed scope. The audit does not bless it; it
lists it. Remove unrequested capability or reclassify and obtain approval for the
expanded scope. Scored reviews also cover it under Simplicity in `CODE-REVIEW.md` §6.

**BAD - Unrequested capability filed as a non-violation:**

```markdown
## Non-Violations (Acceptable Enhancements)

1. **AddedToken.content: String** - Useful to store token string
2. **Additional Normalizer variants** - Extended functionality

These add capability without breaking spec contract.
```

"Useful" and "extended functionality" name no requirement and no
necessity. Both items belong in the audit's findings as unrequested
additions, not under Non-Violations.

---

## 3. Audit Process

### 3.1 Preparation

1. **Identify spec version** - Pin to specific version being audited
2. **List implementation files** - Know what you're auditing
3. **Extract spec requirements** - Enumerate every testable claim

### 3.2 Systematic Comparison

For each spec section:

1. Read the spec requirement carefully
2. Find corresponding implementation code
3. Compare line-by-line, not "spiritually"
4. Document match, deviation, or gap
5. Analyze impact of any deviation
6. Assign fix priority

### 3.3 Priority Levels

| Priority | Meaning | Action |
|----------|---------|--------|
| CRITICAL | Core functionality broken | Fix before proceeding |
| HIGH | Important feature missing | Fix in current phase |
| MEDIUM | Deviation with workaround, or unrequested addition (§2.5) | Fix in next phase |
| LOW | Style only | Fix when convenient |
| ACCEPTED | Required by the spec or work item, or by the implementation (§2.4), documented | No fix needed |

**Unbounded work is never LOW.** Unbounded work, as
`QUALITY-ATTRIBUTES.md` §4.2 Rules, rule 1 defines it, is rated at least
HIGH. Bounded performance cost is rated MEDIUM or LOW on its measured
impact.

**Security, privacy and quality findings have fixed floors.** The spec's
threat model and quality profile (`SECURITY.md` §2, `QUALITY-ATTRIBUTES.md`
§2) are requirements like any other, and their findings are rated at least:

| Finding | Kind | Priority |
|---------|------|----------|
| A security or privacy rule broken (`SECURITY.md` §4, §5.2, §9) | DEVIATION | CRITICAL |
| A target with no measurement, and not listed in the spec's section 10 (Could Not Verify) | GAP | HIGH |
| A mitigation with no abuse scenario, or whose test was never seen failing | GAP | HIGH |
| A target measured and missed | DEVIATION | HIGH, until it is met or the human lead rules a new target at S1 |
| Accessibility below the target level (`QUALITY-ATTRIBUTES.md` §8) | DEVIATION | HIGH |
| Unbounded work (above) | DEVIATION | at least HIGH |

A broken security or privacy rule is CRITICAL even where the feature works,
because a feature that also works for someone who should not be able to
use it is not working. A
target listed in the spec's section 10 (Could Not Verify) is not a finding; the audit carries the
list forward so the human lead sees what nobody measured. §4.8 says how these
items are audited.

**An argued finding is recorded, not accepted by default.** A finding the
change request argues under `CODE-REVIEW.md` §6.3 The Worst Category Is the Headline
is recorded with that argument quoted. It is ACCEPTED only if the argument
names a spec, work item or implementation necessity; otherwise it stays open
at its priority. An unrequested addition closes when it is removed or when
the spec or work item is updated to ask for it
(`SPEC-DRIVEN-DEVELOPMENT.md` §2.3 What "Update Spec" Means).

**Deferral applies only to code this phase did not change.** "Next phase"
and "when convenient" are for findings in code the phase left alone. A
confirmed defect in code changed this phase is fixed before the phase
closes or the push, whatever its label; a lower label does not defer it.
This is the third principle in `SPEC-DRIVEN-DEVELOPMENT.md` §6.1 The Five
Principles of SDD. Address costs when discovered and stop work that depends on a gap.

### 3.4 File-by-File Summary

End with implementation file status:

```markdown
## Appendix: File-by-File Analysis

### reader.rs
- **Status:** MOSTLY COMPLIANT
- **Issues:** Missing test for an empty final batch
- **Lines audited:** 1-90

### importer.rs
- **Status:** NON-COMPLIANT
- **Issues:** A failed write can leave the saved position ahead of the data
- **Lines audited:** 72-115
```

---

## 4. Integration with SDD and Agent-TDD

### 4.1 The Triangle

```
           SPEC (Desired Reality)
               /           \
              /             \
             /               \
      AUDIT ◀─────────────────▶ TESTS
   (Reality Check)         (Crystallized Understanding)
```

- **Spec** defines what we want
- **Tests** prove we understand what we want
- **Audit** verifies we built what we want

All three must agree. Discrepancy in any pair indicates a problem.

### 4.2 When to Audit

- After completing a spec phase
- Before claiming a feature is "done"
- When tests pass but something feels wrong
- During code review
- When onboarding to existing codebase

### 4.3 Audit-Driven Discovery

Audits often reveal:
- Spec gaps (requirement unclear or missing)
- Implementation gaps (code doesn't match spec)
- Test gaps (tests don't verify spec requirements)

Each discovery feeds back:
- Spec gaps → Update spec (SDD)
- Implementation gaps → Fix code or document deviation
- Test gaps → Add tests (Agent-TDD)

### 4.4 Evidence for Running-Service Boundaries

Identify the behavior that requires a running service. When live suites are enabled,
cite `E2E-TEST-RESULTS.md` under `LIVE-E2E-VERIFICATION.md` §4. With suites off, cite
the actual check, build and observed result in the audit or combined record. A manual
run can demonstrate a boundary that a mock cannot. A required behavior without proof
is a GAP and blocks progression. S3 always applies to UI changes.

### 4.5 Code Review as Evidence

For Minor work, include review findings and gaps in the same record as the checks.
Otherwise cite the review entry, worst category, open findings and unverified items
(`CODE-REVIEW.md` §6.4). A reference alone cannot show what the reviewer found.

### 4.6 Diagram Currency as an Audit Item

A phase that changed the shape of the system — a new module, a changed flow,
a new gate, a new store, a new port — has not been audited until someone has
asked whether the diagrams still describe it. §1.3 calls the audit a mirror;
a stale diagram is a mirror that shows last week.

Audit it the way §2.3 audits anything else — by correspondence, not by
sentiment. For each structural change in the phase, name the diagram that
covers it and state COMPLIANT / NOT DRAWN / N/A with a reason. "The diagrams
look fine" is §5.2's Spiritual Match.

Two cautions specific to this item:

- **A green coverage check is not the audit.** A coverage check
  (`DIAGRAMS.md` §6) typically tests one row of the trigger table — does each
  source module appear in some diagram at all. It cannot tell whether a flow
  diagram still draws the right sequence. Citing the green as though it
  covered the rest is §5.1's Checkbox Audit.
- **Ask what the phase's changes made WRONG, not just what they left
  undrawn.** A diagram that still draws a deleted module is a worse defect
  than one that never drew it, and only the first kind is invisible to a
  coverage count.

`DIAGRAMS.md` carries the trigger table (§3) and the new-vs-extend test (§4). An audit that finds a gap should send the author
there rather than inviting a new diagram per finding — forty near-identical
diagrams is the failure mode this rule exists to prevent.

### 4.7 Companion Currency as an Audit Item

Every Standard or Critical spec at Review or later has a plain-language companion at the same version
(`SPEC-FORMATTING.md` §2.6). The audit checks it like any other requirement:

| Check | Finding if it fails | Priority |
|-------|---------------------|----------|
| The companion exists beside the spec | GAP | HIGH |
| Its "Companion to" line names the spec's current version | DEVIATION | HIGH |
| Each section ends with a comment naming the spec sections it comes from | DEVIATION | MEDIUM |

```
Given a spec and its companion both at 1.2.0
When the spec moves to 1.3.0 and the companion does not
Then this audit records a DEVIATION at priority HIGH
And the human lead is not asked for S1 or S4 until it is fixed (LIFECYCLE.md §3)
```

A stale companion is HIGH because a person approves what they read: if the companion
describes the last version's behaviour, the approval covers the wrong thing.

### 4.8 The Quality Profile and Threat Model as Audit Items

The spec's quality profile and threat model are audited by correspondence, row
by row, like its behavioural contracts (§2.3). "Performance looks fine" and
"we considered security" are §5.2's Spiritual Match.

**One row per target** in the quality profile (`QUALITY-ATTRIBUTES.md` §2):

| Column | Holds |
|--------|-------|
| Target | The bound, invariant or conformance requirement from the spec |
| Measured | The value with workload and environment, observed behaviour or per-check conformance result (`QUALITY-ATTRIBUTES.md` §3), or "Could not verify" if the spec lists it there |
| Measurement | What ran and against which artifact (`MEASUREMENT-INTEGRITY.md` §4) |
| Seen failing | How the test or measurement was shown able to fail (`MEASUREMENT-INTEGRITY.md` §2.1) |
| Status | COMPLIANT, GAP, DEVIATION, with its priority from §3.3 |

**One row per mitigation** in the threat model (`SECURITY.md` §2.2):

| Column | Holds |
|--------|-------|
| Threat and mitigation | As the spec states them |
| Abuse scenario | Its criterion id (`SECURITY.md` §7) |
| Test | The test named after it, and how it was seen failing (removing the check, not negating the assertion) |
| Status | COMPLIANT, GAP, DEVIATION, with its priority from §3.3 |

Data integrity and compatibility are audited the same way: one row per change
to stored data, with its way back and the test that was seen failing (a
migration test for a reversible step, a restore test for a step that destroys
data, `QUALITY-ATTRIBUTES.md` §9.3), and one row per interface in the spec's interface list, with its contract test
(`QUALITY-ATTRIBUTES.md` §9, §10). A change to stored data with no stated way
back, or a breaking change nobody ruled on at S1, is a GAP at HIGH.

Each residual risk the human lead accepted at S1 gets a line naming the
decision and its date; an accepted risk is ACCEPTED, and one nobody ruled on is
a GAP at HIGH.

```
Given a spec target of at most 2 queries per batch with no measurement recorded
And the target not listed in the spec's section 10 (Could Not Verify)
When the compliance audit runs
Then it records a GAP at priority HIGH
```

```
Given a spec whose threat model says each tenant reads only its own invoices
And the abuse scenario for it has a test that was never seen failing
When the compliance audit runs
Then it records a GAP at priority HIGH
And the phase does not close until the test is seen failing and then passing
```

A target missed by a small margin is still a DEVIATION. The audit does not
decide that the margin is fine; it records the miss, and the human lead either
loosens the target at S1 or the code changes.

**Design evidence.** For human-facing work apply `UI-UX-DESIGN.md` §7. Keep one row per scenario and
one per mitigation. Trace the task through the local rule, component version, reuse
search and applicable human ruling to the test and outcome. Include error recovery,
accessibility, migration and rollback. Mark missing observations as gaps even when
accepted. Use only cleared summaries. A mock-up cannot satisfy S3.

## 5. Anti-Patterns

### 5.1 The Checkbox Audit

```markdown
## Compliance

- [x] Checkpoint implemented
- [x] Resume method exists
- [x] Tests pass
```

This audits existence, not correctness. Useless.

### 5.2 The Spiritual Match

"The implementation captures the spirit of the spec."

If you can't show line-by-line correspondence, you haven't audited.

### 5.3 The Deferred Audit

"We'll audit after we finish implementing."

By then you've built on potentially flawed foundations. Audit incrementally.

### 5.4 The Blame Audit

Using audits to assign fault rather than improve understanding.

Audits reveal gaps. Gaps are discoveries, not failures.

---

## 6. Practical Example

### 6.1 Example: Resuming an Import

A team marked restart support complete after a test counted all records
in an uninterrupted import. The requirement also called for a restart
after a partial write, with no duplicate records.

The audit matched each requirement to a test. No test interrupted a write,
and the importer saved its position before the records reached storage.
A restart could silently skip a batch.

The team added a failing interruption test and made the records and the
saved position part of the same transaction. The test then verified that
each input record appeared exactly once after a restart.

---

## 7. Templates

### 7.1 Quick Audit Template

```markdown
# [Component] Compliance Audit

**Spec:** [SPEC.md] v[X.Y]
**Implementation:** [files]
**Date:** YYYY-MM-DD

## Summary
| Requirement | Status | Notes |
|-------------|--------|-------|
| [Req 1] | ✅/⚠️/❌ | ... |

## Details
### [Requirement 1]
**Spec (line N):** ...
**Implementation (file:line):** ...
**Status:** COMPLIANT / DEVIATION / GAP
**Notes:** ...

## Action Items
1. [Priority] [Item]
```

---

## 8. Conclusion

Compliance audits are the bridge between specification and reality. Without them, specs become decorative documents and implementations become speculation about intent.

The audit asks one question: "Does what we built match what we said we'd build?"

Answering honestly, line by line, is the only way to know.

---

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-02-07 | Initial release. Introduced checks for gaps between specified and implemented behaviour. |
| 1.1.0 | 2026-07-31 | Added §4.4 citing LIVE-E2E-VERIFICATION.md's results doc as evidence for running-service boundaries. |
| 1.2.0 | 2026-07-31 | Added §4.5 citing CODE-REVIEW.md's results doc as evidence for the code-review audit trigger. |
| 1.3.0 | 2026-09-14 | Added §4.6 Diagram Currency as an Audit Item — audited by correspondence per §2.3, with two cautions: a green coverage test is not the audit (§5.1), and a diagram that still draws a deleted module is a worse defect than one that never drew it. |
| 1.4.0 | 2026-10-08 | Aligned with the Review Map in CODE-REVIEW.md §6. §2.2: OVERALL is the worst row, never a blend. §2.4/§2.5: an internal-structure difference that meets the behavioural contracts is compliance and needs no argument; a behavioural deviation or added capability is accepted only when the spec or ticket asked for it or the implementation needs it, and the examples now state that necessity; unrequested capability moves to a BAD example and to the review's Simplicity row. §3.3: LOW is style only, unbounded work is at least HIGH, bounded cost is rated on measured impact, unrequested additions are MEDIUM, a finding argued in the PR is ACCEPTED only on a stated necessity, and deferral covers only code the phase did not change. §4.4: an unproven running-service requirement is a GAP. §4.5: cite the review's worst category, open findings and Could not verify list, not its existence. |
| 2.0.0 | 2026-12-13 | Public edition: names no organization, platform or product as a requirement; tool bindings move to the project's adoption profile (`ADOPTING.md`). §4.6 points to `DIAGRAMS.md` for the trigger table, new-vs-extend test and coverage check; the §2.4 example is neutral pseudocode. |
| 2.1.0 | 2026-12-13 | New §4.7 Companion Currency as an Audit Item: a missing companion is a GAP and a companion at another version is a DEVIATION, both HIGH (SPEC-FORMATTING.md §2.6). |
| 2.2.0 | 2026-12-13 | §2.3: one audit row per scenario (and per outline row), with its test and whether that test was seen failing; a scenario with no test is a GAP (BEHAVIOR-SCENARIOS.md). |
| 2.3.0 | 2026-12-13 | §3.3: unbounded work is defined by `QUALITY-ATTRIBUTES.md` §4.2 rule 1, the rule's new owner; its priority is unchanged. |
| 2.4.0 | 2026-12-13 | §3.3: fixed floors for security, privacy and quality findings: a broken security or privacy rule is CRITICAL; a target with no measurement and not under Could not verify is a GAP at HIGH; a mitigation with no abuse scenario or an unseen-failing test is a GAP at HIGH; a missed target is a DEVIATION at HIGH until met or re-ruled; accessibility below its target is HIGH; unbounded work stays at least HIGH. New §4.8 The Quality Profile and Threat Model as Audit Items: one row per target with its measured value, measurement and seen-failing evidence; one row per mitigation with its abuse scenario and test; accepted residual risks recorded with their ruling. |
| 2.5.0 | 2026-12-13 | §4.8: data integrity and compatibility rows, one per change to stored data and one per interface; a change with no way back, or a breaking change not ruled at S1, is a GAP at HIGH. |
| 2.6.0 | 2026-12-13 | §4.8: a change to stored data is audited with a migration test if the step is reversible and a restore test if it destroys data (`QUALITY-ATTRIBUTES.md` §9.3). §2 says the audit record is a `COMPLIANCE-AUDIT.md` file for each work item in the evidence home and is distinct from this document; "Could not verify" points to the spec's section 10; "ticket" and "PR" become "work item" and "change request". |
| 2.7.0 | 2026-12-13 | Audit all three target forms and use the common evidence path. |
| 2.7.1 | 2026-12-13 | Clarify keyless audit lifetime across phases and pushes. |
| 2.8.0 | 2026-12-13 | Trace design decisions and cleared task evidence. |
| 2.9.0 | 2026-12-15 | Map Minor checks in the combined change record. |
| 2.9.1 | 2026-12-15 | Apply the scope check to unscored Minor records. |
| 2.9.2 | 2026-12-15 | Align the deferral rule with the restored prerequisite principle. |
| 2.9.3 | 2026-12-21 | Use generic audit examples and align the case study with the resumable import. Generalised earlier history wording without changing any rule. |
