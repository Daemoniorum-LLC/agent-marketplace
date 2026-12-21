# Quality Attributes

**Version:** 1.5.2
**Status:** Public Domain
**Authors:** Claude + Human
**Date:** 2026-12-15
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

**Minor changes** (LIFECYCLE.md §1.2). Record only affected areas and checks in the combined record. Standard documents applicable targets and explains exclusions, which can be grouped. Critical assesses all nine areas individually.

A quality nobody stated is a quality nobody tested. Each Standard or Critical spec carries a **quality
profile**: one row for each quality area, each with a testable target or a reason it does not
apply. This document owns that profile and how a target is stated, and the rules for seven areas:
performance and algorithmic complexity, resources and cost, reliability, observability,
accessibility, data integrity, and compatibility. Security and privacy are owned by
`SECURITY.md`; Security never "does not apply", and Privacy does only with a one-line reason, such as a spec that handles no personal data. Each target is checked by a test that has been seen to fail, or is listed as not
verified.

---

## 1. Philosophy

### 1.1 Testable Targets

"Fast", "scalable", "robust" and "accessible" are wishes. A test cannot fail against a wish, so a
spec that says only these words has said nothing a build must meet. A numerical target names what is measured,
the bound, the workload it holds at, and where it is measured (§3). Where the right number is not
known, the agent recommends one and asks the human lead, rather than leaving the row empty.

### 1.2 Why Agents Need This Stated

An agent builds and tests on small fixtures, where every algorithm is fast, every call succeeds, every
resource is released before anyone notices, and every screen is used with a mouse by someone who can
see it. Its default is the most direct code that satisfies the tests it was given. Nothing in that
loop surfaces a query inside a loop, a connection never returned, a call with no timeout, a failure
nobody can see, or a button with no name. The cost of each shows up later, at a size or in a situation
the fixture never reached. Stating the target in the spec puts that size and that situation in a
test.

### 1.3 Bounded in the Spec, Not Discovered in Production

The kit already asks for an upper bound on every input (`SPEC-FORMATTING.md` §2.2, section 4) and for
what happens one past it (section 5). This document extends the same idea from input to cost: how much
time, memory, work and money an operation may take, and what it does when a dependency it relies on
does not answer.

---

## 2. The Quality Profile

### 2.1 Format

A required part of each Standard or Critical spec, in section 4 Constraints & Invariants (`SPEC-FORMATTING.md` §2.7).

```
QualityProfile:
    rows: [QualityRow], one per quality area in the project's list
QualityRow:
    area
    applies: yes | not_applicable(reason)        // Security: never not_applicable (SECURITY.md §2)
    scope: the operations, hot paths, screens or data the row covers
    targets: [Target]                             // §3
    verified_by: [criterion id] | could_not_verify(reason)
```

Written as a table:

```markdown
| Area | Applies | Scope | Target | Verified by |
|---|---|---|---|---|
| Security | yes | reminder run; billing-contact address | reject unauthorized runs and altered recipient addresses before sending (§6 of the spec) | Ph1-AC5..AC7 |
| Privacy | yes | billing contact's name and address | neither field appears in logs on success or failure | Ph1-AC8 |
| Performance and complexity | yes | daily run | at most 2 queries per invoice batch, any batch size; 10,000 invoices in under 60 s on the reference environment | Ph1-AC9, Ph1-AC10 |
| Resources and cost | yes | mail sends | at most 1 send per invoice per run; mail quota 5,000 a day, run stops at 90% | Ph1-AC11 |
| Reliability | yes | mail service | 10 s timeout; 3 retries with backoff on transient failure; a retried send is not sent twice | Ph1-AC12 |
| Observability | yes | daily run | one summary line per run with sent, skipped and failed counts; alert when failed > 0 | Ph1-AC13 |
| Accessibility | yes | reminder email | WCAG 2.2 AA, all applicable criteria including reading order and descriptive links, checked with keyboard and screen reader | Ph1-AC15 |
| Data integrity | yes | invoices table | add nullable `last_reminded_at` with no backfill, reverse before writes and compare original rows and checksums | Ph1-AC14 |
| Compatibility | not applicable | — | no interface another system depends on changes | — |
```

**Fictional audit of the plan above.** These are illustrative results for one build on a
two-core, 4 GiB test host using synthetic invoices and a test mailbox. No product was tested.

| Area and criterion | Failing control | Observation after correction |
|---|---|---|
| Security Ph1-AC5–7 | Bypass each guard and a send occurs | Anonymous, unprivileged and redirected requests each produced zero sends |
| Privacy Ph1-AC8 | Raw logging exposed the synthetic address | Neither name nor address appeared in success or error logs |
| Performance Ph1-AC9–10 | Per-item lookup exceeded two queries and a delay pushed runtime past 60 s | 100 and 1,000 invoices each took two queries per batch. Processing 10,000 with 500 due took 42 s |
| Resources Ph1-AC11 | Removing deduplication repeated a send and removing the cap allowed send 4,501 | One send per invoice at most, stopped at 4,500 |
| Reliability Ph1-AC12 | Dropping the timeout stalled a run and losing the retry key duplicated mail | Timed out at 10 s, retried three times with 1, 2 and 4 s waits, one delivery |
| Observability Ph1-AC13 | Suppressing the summary and alert hid one failure | One summary per run. Sent/skipped/failed 2/1/0 gave no alert and 2/0/1 gave one |
| Accessibility Ph1-AC15 | An unnamed link failed the keyboard and screen-reader walkthrough. Reordering content announced the amount before its invoice | Tab reached the link, announced as “View invoice 42”. Reading order was invoice, amount, action. Remaining applicable AA checks are **not verified** pending a full client audit. Record this in spec §10, no conformance claim |
| Data integrity Ph1-AC14 | A dropped row changed the count and checksum | No backfill. Forward, reverse before writes and reapply preserved 100 original rows and their checksums |

Compatibility is excluded because no dependent interface changes. Sample sizes alone cannot
prove the query bound for all sizes. Inspect the batch query plan as well.

### 2.2 The Areas

The kit's default list: **Security**, **Privacy** (`SECURITY.md`), **Performance and complexity**
(§4), **Resources and cost** (§5), **Reliability** (§6), **Observability** (§7), **Accessibility**
(§8), **Data integrity** (§9), **Compatibility** (§10). A project may add areas in its adoption profile (`ADOPTING.md` §2); it does not remove any.

### 2.3 Rules

1. **A row is never blank.** "Not applicable" carries one line saying why the spec does not reach the
   area, as a review's "not touched" does (`CODE-REVIEW.md` §6.2). A bare "N/A" cannot be told apart
   from "not considered".
2. **Choose a falsifiable target** (§3). Where the right number is unknown, the agent recommends one and asks
   it as an open question in section 7.
3. **Defaults come from the project.** The project keeps default targets in its adoption profile. A
   spec inherits them, and may **tighten** one with a reason. **Loosening** one is an open question
   the human lead rules at S1 (`LIFECYCLE.md`); an agent never loosens a target, and never by
   silence.
4. **Every target is verified or listed.** Each target names the acceptance criterion that checks it,
   seen failing, or appears in the spec's section 10 Could Not Verify with the reason.
5. **A missed target is a spec event.** When the build cannot meet a target, stop, record the measured
   value in the spec, and ask (`SPEC-DRIVEN-DEVELOPMENT.md` §2.2 When to Stop and Update). The target
   does not quietly become the number the code reached.

## 3. Stating a Target

```
Target = Bound(measure, number with unit, workload, reference environment or relative)
       | Invariant(condition, observable result)
       | Conformance(standard, version, level, applicable checks)
Source = spec ruling | project default | tightened (reason) | loosened (S1 ruling and date)
```

Record a source per target. Use numbers for measurable budgets. For an invariant, exercise
the condition and compare actual and required results. For conformance, record a verdict and
evidence per applicable check and justify exclusions. A missing check leaves a gap.
Show each test can fail, for example with a synthetic log leak or an unnamed link.

- **Latency is a percentile**, such as the 95th or 99th, never an average alone. An average hides the
  slow tail the way a blended audit status hides its worst row (`COMPLIANCE-AUDITS.md` §2.2).
- **Prefer a count to a time where a count captures the cost.** Queries per request, calls per item,
  allocations per record and bytes read do not change from run to run; times do.
- **Name the workload.** "Under 200 ms" at ten rows and at ten million rows are different targets.
- **Name the environment.** An absolute target is measured on a **reference environment** the project
  names in its adoption profile: a machine, a container size, a staging service. Where the project has
  none, write a relative target (a growth test, §4.3) and list the absolute one under Could Not Verify.
- **Report a measured result with its conditions**: the four items of `MEASUREMENT-INTEGRITY.md` §4,
  plus the workload and environment.

## 4. Performance and Algorithmic Complexity

### 4.1 Hot Paths

The spec names each **hot path**: an operation run often, or on input that can grow large. For each it
states a growth bound in terms of a named input size ("linear in the number of invoices") and a count
of its costly operations ("at most 2 queries per batch, whatever its size").

### 4.2 Rules

1. **No work grows without a bound.** No query or remote call inside a loop over input of unbounded
   size, no list returned without a limit, no whole dataset loaded into memory to be filtered.
2. **A call added to a hot path is named** in the review record (`CODE-REVIEW.md` §3).
3. **Work that can be done once is not done per item**: lookups, compilation, connections, parsing.
4. **Large input is streamed or paged**, with the page size stated.
5. **A cache has a bound, an owner, and a rule for when it is stale.** Shared state in a long-lived
   process stays governed by `ARCHITECTURAL-CONSTRAINTS.md` §3.4 State That Outlives the Request.
6. **Choose the algorithm for the bound, not the fixture.** A nested loop over two inputs is quadratic
   whether or not today's inputs are small.

Rules 1 and 2 are the Performance rules the Review Map carried before this document existed,
unchanged in strength.

### 4.3 Tests

- A **growth test** runs the operation at a size *n* and at *k·n* and checks the counted operations
  against the stated growth: for "at most 2 queries per batch", both sizes count 2. It needs no
  reference environment. It is seen failing by adding the costly operation inside the loop.
- A **budget test** measures an absolute target on the reference environment, at the stated workload,
  and reports as §3 says. It is seen failing by tightening the bound below the measured value once.
- A **Limit** test (`AGENT-TDD.md` §3.1.1 Edge-Case Classes) is the evidence that a bound on input is
  enforced.
- The **Growth** class (`AGENT-TDD.md` §3.1.1) is where each behaviour on a hot path or over a
  collection gets its growth test, so none is left out.

Algorithmic complexity is how cost grows with input. How hard code is to follow is structural
complexity, which `ARCHITECTURAL-CONSTRAINTS.md` owns.

## 5. Resources and Cost

### 5.1 Lifetimes

The spec lists each **resource** the component acquires: memory, file handles, connections, threads,
locks, temporary files, timers, quota, money. For each: who owns it, its bound, and its release **on
every path**: success, error, cancellation and timeout.

### 5.2 Rules

1. **Every pool, queue, buffer and cache is bounded**, and the spec says what happens when it is full:
   wait (with a timeout), refuse with a reason, or evict (by a stated rule).
2. **Release is structural**: use the language's scoped-release form, so release happens on every
   path without being remembered.
3. **Money and quota are resources.** Paid calls, AI model tokens and cloud capacity carry a budget
   per operation and per period. The operation stops, visibly (§7), before passing it.
4. **Background work has an owner and an end**: a task started is awaited, cancelled or supervised,
   never left running.

### 5.3 Tests

- A **leak test** repeats the operation many times and checks each resource count returns to its
  starting value. It is seen failing by removing the release once.
- A **full test** fills each bounded pool or queue to its bound and one past it, and checks the stated
  behaviour.
- A **cancellation test** cancels part-way and checks release.
- A **budget-stop test** drives spend to the per-period budget and checks the operation stops and is
  seen.

## 6. Reliability

### 6.1 The Dependency Table

For each system the component calls, the spec's section 6 states:

```markdown
| Dependency | Timeout | Retries (which failures, how many, backoff) | Retried write idempotent? | When unavailable | New? Why needed |
|---|---|---|---|---|---|
| Mail service | 10 s | transient only, 3, exponential with jitter | yes, by send key | run continues, invoice marked "retry tomorrow", failure counted | no |
```

A new dependency is a cost in complexity and in supply chain: the last column argues it, and
`SECURITY.md` §6 governs adding a library.

### 6.2 Rules

1. **Every call to another system has a timeout.** No default of "wait forever".
2. **Retry only what is safe to retry**, with a limit and backoff with jitter. A retry of a failure the
   caller caused is a second failure.
3. **A write that may be retried is idempotent**: a key, a check, or a conditional write makes the
   second attempt a no-op.
4. **A failure part-way leaves the data consistent.** The spec says what is durable when, and what a
   restart does.
5. **A degraded mode is a decision** (`ARCHITECTURAL-CONSTRAINTS.md` §4.2 Rules, rule 6) **and is
   seen** (rule 7).
6. **Availability targets apply only where the project states them** for the service. A command-line
   tool has no uptime target; a payment endpoint may.

Failure design while building (error types, never swallow, preserve the cause) stays with
`ARCHITECTURAL-CONSTRAINTS.md` §4. This section owns what the spec states before the build.

### 6.3 Tests

- The **Failure** class (`AGENT-TDD.md` §3.1.1): each dependency failing, slow past its timeout, or
  answering twice, one at a time.
- A **retry test** answers a write twice and checks one effect.
- A **crash test** stops the operation part-way, restarts it, and checks the data is consistent.

## 7. Observability

### 7.1 The Signal Plan

For each operation the spec names, its section 6 states what makes it visible:

| Signal | States |
|---|---|
| Log events | Which events, with the identifiers that locate them (request, entity, data scope); never a secret or personal data (`SECURITY.md` §4 rule 4) |
| Counts | What is counted, for example rate, errors and duration, and where the counts are read |
| Alerts | What raises one, and who reads it |
| Correlation | An identifier that follows one request across systems |
| Audit records | Those `SECURITY.md` §4 rule 11 requires |

A signal nobody reads is not a signal; each row names its reader. In a command-line tool or a
compiler, the summary line and the exit code are the counts and the alert.

### 7.2 Rules and Tests

`ARCHITECTURAL-CONSTRAINTS.md` §4.2 rule 7, "A handled failure must still be seen", keeps owning that
rule; this section owns the plan that says where it is seen. Each signal on a failure path has a test
that asserts it is emitted, seen failing by removing the emission.

## 8. Accessibility

### 8.1 The Target

Anything people use is in scope: screens, documents, generated mail and messages, command-line output.
The project names the standard and level its interfaces meet in its adoption profile. Where it names
none, the target is **WCAG 2.2 level AA**, the most widely used public standard; it is an example, not
a requirement of the kit.

### 8.2 What the Spec States

For each new screen, dialog or state:

- the keyboard path through it, and the focus order;
- the accessible name of each control and image;
- how changes are announced to a screen reader (errors, loading, results);
- contrast, and that no meaning is carried by colour alone;
- how motion and animation can be reduced;
- for command-line output: no colour-only meaning, a plain-text mode, errors that say what to do.

For labels, messages and announcements, cite the approved spec or profile-listed approved design rule or convention
that settles the choice within its scope. Ask each unresolved choice at S2 (`LIFECYCLE.md`).

### 8.3 Scenarios and Evidence

Keyboard-only and screen-reader use are written as scenarios (`BEHAVIOR-SCENARIOS.md`):

```
Ph2-AC5: A keyboard user can resend a reminder
  Given the invoice page, reached using only the keyboard
  When the user tabs to "Resend reminder" and presses Enter
  Then focus stays on the button
  And a screen reader announces "Reminder sent to the billing contact"
```

An automated checker finds only part of the problems. The evidence adds a keyboard walk-through and a
reading of the accessibility tree, which an agent can do without a screen. S3 evidence includes
keyboard focus on the states the criteria name, which a person checks (`LIFECYCLE.md`).

## 9. Data Integrity

Lost or corrupted data is the one failure that rolling back the code does not repair. An agent's
migration usually passes on an empty test database; the question is what it does to a real one.

### 9.1 What the Spec States

- For each kind of stored record the change touches: the constraints that keep it valid, and which of
  them the store enforces (not null, unique, foreign key, check) and which only code checks, and why.
- For each change to stored data (a migration, a backfill, a format change): the forward step; the
  way back; how long it takes at production size; and whether the system keeps serving while it runs.

### 9.2 Rules

1. **The store enforces what it can.** A rule the data store can hold is not left to code alone,
   where a second writer can skip it.
2. **Every change to stored data has a way back, stated before it runs.** A step that only changes
   structure may use a reverse migration. A step that destroys data (a drop, a delete, a column
   narrowed) needs a backup whose restore has been tested, because a reverse migration restores the
   structure and not the data. A change with no way back is an open question at S1.
3. **Expand, then contract.** Renaming or removing a field first adds the new shape, then moves data
   and callers, and removes the old shape in a later release, so the release before can still run
   against the data (§10).
4. **Test on realistic data.** A backfill or migration is run on a copy with production's size and
   shape, with personal data handled as `SECURITY.md` §5 says, not only on an empty database.
5. **Bulk changes are batched and can be resumed.** A backfill stopped part-way can run again without
   applying anything twice (§6.2).
6. **Destructive operations are named.** A delete, truncate or drop of stored data names the data, the
   expected count and the way back in the change request. An agent never runs one against shared or
   production data (`SECURITY.md` §9 rule 2).

### 9.3 Tests

- A **migration test** for a reversible step runs forward, back and forward again on representative
  data, and compares row counts and checksums each time. A step that destroys data cannot pass that
  round trip, so its test is a **restore test**: take the backup, run the step, restore it, and check
  that the counts and checksums match the data from before the step.
- A **constraint test** checks the store refuses an invalid record. It is seen failing by removing the
  constraint.
- A **resume test** stops a backfill part-way, runs it again, and checks every record changed once.

## 10. Compatibility

An agent renames and reshapes freely and updates the tests in the same change, so a break stays
invisible until a caller fails. This section makes the break visible before it ships.

### 10.1 The Interface List

The spec lists each interface the change touches that something outside the change depends on: a
public or internal API, an event or message format, a file format, stored data read by another
release, a setting, a command-line flag, output that scripts read, an error code. For each: who
depends on it, and its compatibility promise (semantic versioning, for example, or the project's own).

### 10.2 What Counts as Breaking

| Breaking | Usually not breaking |
|---|---|
| Removing or renaming a field, endpoint, flag, setting or error code | Adding an optional input |
| Changing a type, a unit, a default or a meaning | Adding an output field, where the promise says callers ignore unknown fields |
| Making an optional input required, or accepting fewer values | Accepting more values |
| Changing an order, a format or a message that callers parse | Rewording a message that nothing parses |

### 10.3 Rules

1. **A breaking change is an open question at S1**, with the callers named, the version change and how
   callers move. An agent never makes one silently.
2. **Deprecate before removing.** The old form keeps working, warns, and is listed with the release
   that removes it.
3. **A contract test is not rewritten to pass.** Weakening or removing what a contract test pins, in
   the same change that alters the interface, is a breaking change and goes to S1
   (`ARCHITECTURAL-CONSTRAINTS.md` §4.2 rule 5 applied to interfaces). Adding a case, or a test for an
   additive change that §10.2 lists as not breaking, is not.
4. **The version follows the promise.** A breaking change raises the version the promise names.

### 10.4 Tests

- A **contract test** per interface in the list, written from the caller's side with examples kept from
  the release before (recorded requests, old files, old output). It is seen failing by making the
  breaking change on purpose.
- Where two releases share stored data during a rollout, a test has the older release read data the
  newer one wrote.

## 11. How Each Area Is Verified

| Area | Test, seen failing | Audit | Review row (`CODE-REVIEW.md` §6.1) |
|---|---|---|---|
| Security, Privacy | Abuse scenarios (`SECURITY.md` §7) | One row per mitigation | Security and privacy |
| Performance and complexity | Growth class and test; budget test; Limit class (§4.3) | One row per target, with the measured value | Performance and resources |
| Resources and cost | Leak, full, cancellation and budget-stop tests (§5.3) | One row per target | Performance and resources |
| Reliability | Failure class; retry test; crash test (§6.3) | One row per target | Correctness |
| Observability | A test per failure-path signal (§7.2) | One row per target | Observability |
| Accessibility | Keyboard and screen-reader scenarios; tree reading (§8.3) | One row per target | Correctness, for a change to anything people use |
| Data integrity | Migration or restore, constraint and resume tests (§9.3) | One row per change to stored data | Correctness |
| Compatibility | Contract tests from the caller's side (§10.4) | One row per interface in the list (§10.1) | Correctness |

Audit rows follow `COMPLIANCE-AUDITS.md` §4.8: one row per target, one per mitigation, one per
change to stored data and one per interface. A target with no measurement is a GAP at HIGH, unless
the spec lists it under Could Not Verify; a target missed is a DEVIATION at HIGH until it is met or the
human lead rules a new one (`COMPLIANCE-AUDITS.md` §3.3).

---

## 12. Relationship to Other Methodologies

| Document | Connection |
|----------|-----------|
| `SPEC-FORMATTING.md` | §2.7 places the quality profile in section 4 and the dependency table and signal plan in section 6 |
| `SECURITY.md` | Owns the Security and Privacy rows; dependencies and supply chain |
| `ARCHITECTURAL-CONSTRAINTS.md` | Shared state (§3.4); failure design while building (§4); structural complexity |
| `AGENT-TDD.md` | Limit and Failure classes; every test seen failing |
| `MEASUREMENT-INTEGRITY.md` | A budget result is a measurement: it can fail and names what it ran against |
| `BEHAVIOR-SCENARIOS.md` | Accessibility and degraded modes as scenarios |
| `COMPLIANCE-AUDITS.md` | Targets as audit rows, with measured values |
| `CODE-REVIEW.md` | The Performance and resources and Observability rows score one diff against this document |
| `LIFECYCLE.md` | Loosened targets, changes to stored data with no way back and breaking changes are ruled by the human lead at S1; labels at S2; interface evidence at S3 |

---

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-12-13 | Initial release. The quality profile and how to state a target; performance and algorithmic complexity, with §4.2 rules 1 and 2 moved unchanged in strength from the Performance row of `CODE-REVIEW.md` §6.1; resources and cost; reliability and the dependency table; the observability signal plan; accessibility. |
| 1.1.0 | 2026-12-13 | §4.3 and §6.3 name the Growth class and the widened Failure class (`AGENT-TDD.md` §3.1.1). §9: audit rows follow `COMPLIANCE-AUDITS.md` §4.8, with an unmeasured target a GAP at HIGH and a missed one a DEVIATION at HIGH. |
| 1.2.0 | 2026-12-13 | New §9 Data Integrity and §10 Compatibility, in the same shape as the other areas (what the spec states, rules, tests); the default list has nine areas; the example profile gains both rows. Former §9 and §10 become §11 and §12; §11 gains a row for each new area. |
| 1.3.0 | 2026-12-13 | §9: a step that destroys data needs a tested restore, and the forward, back and forward test applies only to a reversible step; §10.3: only weakening or removing what a contract test pins is breaking; §11 audit units match `COMPLIANCE-AUDITS.md` §4.8 and the Data integrity row names the restore test; the abstract says Privacy may not apply with a reason. |
| 1.4.0 | 2026-12-13 | Bounds, invariants and conformance with accessible reminder email and observable security outcomes. |
| 1.4.1 | 2026-12-13 | Demonstrate reminder audit observations, failing controls and an explicit accessibility gap. |
| 1.5.0 | 2026-12-15 | Scale targets and exclusions to review level. |
| 1.5.1 | 2026-12-15 | Apply S2 to unresolved wording only. |
| 1.5.2 | 2026-12-15 | Limit reusable S2 decisions to approved sources in scope. |
