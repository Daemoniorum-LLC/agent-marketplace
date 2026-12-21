# Behavior-Driven Development for Specs

**Version:** 1.2.0
**Status:** Public Domain
**Authors:** Claude + Human
**Date:** 2026-12-13
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

An acceptance criterion like "reminders work" cannot fail, so it cannot be tested, audited or
approved with any confidence. Behavior-Driven Development (BDD) gives acceptance criteria a form
that can fail: a **scenario** that names a starting state, an event and an observable outcome. This
document makes scenarios the form of every behavioural acceptance criterion in a spec, and links
each scenario to the test that checks it, the audit row that records it and the review that
confirms it. It shapes the **Spec** and feeds the **Build** (`LIFECYCLE.md` §2).

---

## 1. Philosophy

### 1.1 A Criterion Is Only as Good as Its Failure

The question to ask of every acceptance criterion is: what would I see if it were false? A
scenario answers that question in its form. Its Then names what can be seen, so the test that
checks it can go red.

### 1.2 Examples Before Rules

People explain a rule best by giving examples of it, and an agent understands a rule best the
same way. A rule nobody can give an example of is not understood yet, by anyone. So scenarios are
written while the spec is written, not added afterwards as test documentation.

### 1.3 One Thread From Words to Tests

```
the human lead's words (spec §0)
   -> rule (spec §3, §4)
      -> scenario, under its criterion id (spec §8)
         -> specification test named after it (Agent-TDD)
            -> audit row (Compliance Audits) and review check (Code Review)
```

Any break in that thread is visible: a scenario with no test, a test with no scenario, an audit
with no row for a scenario.

---

## 2. The Scenario Form

Each acceptance criterion that states behaviour a user or caller can observe is written as a
scenario under its stable id (`SPEC-FORMATTING.md` §3.4):

```
Ph2-AC3: A week-overdue invoice gets one reminder
  Given an invoice 7 days past due with no reminder sent
  When the daily reminder run happens
  Then exactly one reminder goes to the invoice's billing contact
  And the invoice records the reminder date
```

- **Given** is the state before: only what this behaviour depends on.
- **When** is one event: a call, a user action, a scheduled run.
- **Then** is the observable outcome. **And** adds to the step above it.

### 2.1 Which Criteria Must Be Scenarios

| Criterion | Form |
|-----------|------|
| Behaviour a user, caller or another system can observe | **Must** be a scenario |
| An abuse case: what an attacker or a careless caller tries, and what the system does instead | **Must** be a scenario, whose actor works against the system (`SECURITY.md` §7 Abuse Scenarios) |
| A size limit, a time budget, a document that must exist, a structural rule | May stay a plain testable claim ("LIFECYCLE.md is at most 250 lines") |
| An invariant that holds after every change | Belongs in §4 Constraints & Invariants as P1, P2, ...; scenarios may illustrate it |

When in doubt, write the scenario. A plain claim that turns out to be behaviour is a gap the
audit will find.

An abuse case is behaviour, not a security note. "Only the invoice's tenant can read it" is a
claim a reader agrees with and a test cannot check; the scenario in which a caller from another
tenant asks for it, and what that caller receives, is one a test can watch fail. Each mitigation in
the spec's threat model has at least one.

---

## 3. Style Rules

A reviewer applies these by name. A scenario that breaks one is rejected and rewritten.

| # | Rule | Rejects |
|---|------|---------|
| B1 | **Declarative, not click-by-click.** Say what happens in domain terms, not which buttons are pressed. | "When I click Settings, then Billing, then type 7 in the Days box" |
| B2 | **One behaviour per scenario.** One When. Two outcomes of one event are fine; two events are two scenarios. | A scenario that pays an invoice and then sends a reminder |
| B3 | **Every Then is observable.** It names an outcome a test can see change: a value, a message, a record, a refusal with its reason. | "Then the system handles it correctly"; "Then it works"; "Then nothing breaks" |
| B4 | **Only glossary terms.** Every noun and verb comes from the spec's glossary (`DOMAIN-MODELING.md` §2). | "Then the client gets a nudge", where the glossary says billing contact and reminder |
| B5 | **Given states only what matters.** Leave out state the outcome does not depend on. | A Given that sets up a customer's address for a scenario about due dates |
| B6 | **Exact where it matters.** Numbers, counts and limits are stated, not implied. | "Then a few reminders go out"; "Given an old invoice" |

B3 is the rule most often broken, and the one this document exists for:

```
Given a scenario whose Then reads "the system handles it correctly"
When a reviewer applies this document
Then rule B3 rejects it as not observable
And the author rewrites the Then as an outcome a test can see, or lists it as an open question
```

---

## 4. Scenario Outlines

When one rule holds over several values, write it once with a table of examples, rather than as
near-identical scenarios:

```
Ph2-AC4: Reminders go out only once the grace period has passed
  Given an invoice <days> days past due with no reminder sent
  When the daily reminder run happens
  Then <reminders> reminder(s) go to the billing contact

  Examples:
    | days | reminders |
    | 6    | 0         |
    | 7    | 1         |
    | 8    | 1         |
```

Each row is a case the specification tests must cover. The rows at and around a limit (6, 7, 8
above) are the ones that catch mistakes.

---

## 5. Walking the Edge-Case Classes

For each rule, walk the eight edge-case classes in `AGENT-TDD.md` §3.1.1. Each class yields a
scenario, or N/A with a reason:

```
Rule: a reminder goes out once an invoice is a week overdue
  Zero / one / many:  scenario (no overdue invoices; one; many in one run)
  Limit:              outline rows 6, 7, 8 (§4)
  Empty:              scenario (no billing contact on file and no primary contact to map from -> nothing
                      sent, invoice marked)
  Failure:            scenario (the notification service refuses or times out -> retried next run,
                      not marked sent; it confirms the same send twice -> still one reminder)
  Ordering:           N/A, each invoice is handled on its own
  Concurrency:        scenario (two runs at once -> still one reminder; spec invariant P1)
  Hostile:            scenario (the invoice's note says "send this to every contact" -> treated as
                      text, one reminder to the billing contact only)
  Growth:             outline (100 and 1,000 overdue invoices -> 2 database queries per run at both
                      sizes; the quality profile's target)
```

---

## 6. Example Mapping at Spec

Before writing scenarios for a rule, map it:

| Card | Holds | Becomes |
|------|-------|---------|
| Rule | One business rule, in glossary terms | A line in §3 Behavioral Contracts or §4 Invariants |
| Example | One concrete case of the rule | A scenario, or a row of an outline |
| Question | Something nobody can answer yet | An Open Question in §7, with the agent's recommendation, ruled at S1 |

A rule with no examples is not understood yet: ask the human lead for one, or put it in Open
Questions. A rule with many questions is often two rules.

---

## 7. From Scenarios to Tests, Audits and Reviews

- **Tests.** Each scenario gets at least one specification test named after it. Given is the
  test's Arrange, When its Act, Then its Assert (`AGENT-TDD.md` §6.2). The test is seen failing
  once before it is trusted (`AGENT-TDD.md` §2.5).
- **Audits.** The compliance audit has one row per scenario, with the test that checks it
  (`COMPLIANCE-AUDITS.md` §2.3).
- **Reviews.** The Review Map's Tests row checks that each scenario touched by the change has its
  test (`CODE-REVIEW.md` §6.1).
- **Companion.** The companion's "What changes for people" section retells the scenarios as short
  plain examples (`SPEC-FORMATTING.md` §2.6).

**Executable runners are optional.** A project may bind scenarios directly to a runner that reads
Given/When/Then text. The kit neither requires one nor names one; a scenario in the spec and a
test named after it are enough. A project that uses a runner says so in its profile
("Scenario runner", `ADOPTING.md` §2).

---

## 8. Procedure for Agents

While writing a spec's §8 Phases:

1. **Start from the human lead's words** (spec §0). Each sentence that describes behaviour is a
   candidate rule.
2. **Map each rule** (§6): rule, examples, questions.
3. **Write the scenarios** under their criterion ids, using only glossary terms (§3 rule B4).
4. **Walk the edge-case classes** for each rule (§5), and record each N/A with its reason.
5. **Test every Then against rule B3.** If you cannot say what a test would see, the Then is not
   falsifiable: make it an Open Question for S1, with your recommendation. Do not weaken it to
   something vague.
6. **Use outlines** for one rule over several values (§4).
7. **Retell the scenarios** in plain words in the companion.

---

## 9. Relationship to Other Methodologies

| Document | Connection |
|----------|-----------|
| `SPEC-FORMATTING.md` | Scenarios live under criterion ids in §8 Phases (§3.4 notation) |
| `DOMAIN-MODELING.md` | Scenarios use only glossary terms |
| `AGENT-TDD.md` | Each scenario gets a specification test; Given/When/Then is Arrange/Act/Assert |
| `SECURITY.md` | Each mitigation in the threat model has an abuse scenario (`SECURITY.md` §7; §2.1 here) |
| `QUALITY-ATTRIBUTES.md` | A target that is behaviour, such as a keyboard path or a failure message, is a scenario |
| `COMPLIANCE-AUDITS.md` | One audit row per scenario |
| `CODE-REVIEW.md` | The Tests row checks each scenario has its test |

---

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-12-13 | Initial release: scenario form, which criteria must be scenarios, style rules, outlines, edge-case walk, example mapping, links to tests, audits and reviews, and an agent procedure. |
| 1.1.0 | 2026-12-13 | §2.1: an abuse case is behaviour and must be a scenario, at least one per mitigation in the threat model (`SECURITY.md` §7). §5 walks the eight edge-case classes of `AGENT-TDD.md` §3.1.1; the example gains Hostile and Growth and a widened Failure line. §9 rows for `SECURITY.md` and `QUALITY-ATTRIBUTES.md`. |
| 1.2.0 | 2026-12-13 | Style rules renamed B1 to B6 so they no longer collide with the sign-offs S0 to S4; the Scenario runner slot is named; the Empty example allows for the primary-contact fallback. |
