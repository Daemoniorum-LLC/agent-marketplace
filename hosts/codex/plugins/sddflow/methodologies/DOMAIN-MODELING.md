# Domain-Driven Design for Specs

**Version:** 1.2.0
**Status:** Public Domain
**Authors:** Claude + Human
**Date:** 2026-12-15
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

**Minor changes** (LIFECYCLE.md §1.2). Explain any relevant terms directly in the combined record. A separate glossary is unnecessary.

Agents write code in the words they are given. When a spec uses "account" for two different
things, or calls the same thing "customer" in one section and "client" in another, the code
inherits the confusion, and so does every test, message and conversation about it. This document
brings the parts of Domain-Driven Design (DDD) that make a spec unambiguous into the kit: a shared
vocabulary, a stated boundary for that vocabulary, the relationships with other parts of the
system, and, when the domain has rules about state, a model of that state. It enters at **Scope**
and shapes the **Spec** (`LIFECYCLE.md` §2).

---

## 1. Philosophy

### 1.1 The Words Are the Model

A spec's words are not decoration around the pseudocode. They are what the human lead meant,
what the agent will name things, and what a reader will search for. A word with two meanings is a
model with two meanings, and an agent will pick one without saying so.

So the first output of domain modeling is a **ubiquitous language**: one list of terms, each with
one meaning, used the same way in the spec, its companion, the scenarios, the code, the tests and
the error messages.

### 1.2 Meaning Has a Boundary

The same word can rightly mean different things in different parts of a system. "Order" in
fulfilment is a set of parcels; "order" in billing is a set of charges. DDD calls the region inside
which every term has exactly one meaning a **bounded context**. A spec states which context it
lives in, so a reader knows where its glossary stops applying.

### 1.3 Scale the Practice to the Spec

A small spec needs only the glossary and the context statement (§2, §3). The context map (§4) is
for specs with integration points. The tactical model (§5) is for domains with rules about state.
None of it is a required layout for every component.

---

## 2. The Glossary (Always)

Every spec has a glossary in its §1 Conceptual Foundation (`SPEC-FORMATTING.md` §2.2):

```markdown
| Term | Means here | Not to be confused with |
|------|------------|-------------------------|
| Invoice | A request for payment with one due date | A quote, which has no due date |
| Overdue | Past the due date, in the customer's time zone | Unpaid, which includes not-yet-due |
| Billing contact | The person an invoice's reminders go to | The account holder, who may differ |
```

Rules:

1. **One meaning per term.** A term that needs two meanings is two terms, or the spec spans two
   contexts (§3).
2. **Every term in the spec comes from the glossary.** That includes scenarios
   (`BEHAVIOR-SCENARIOS.md`), behavioural contracts, error conditions and the companion
   (`SPEC-FORMATTING.md` §2.6).
3. **Code, tests and messages use the same words.** A type, test or log line that calls an
   invoice a "bill" is a naming defect; the code review's Conventions row checks it
   (`CODE-REVIEW.md` §6.1).
4. **"Not to be confused with" is not optional when a near neighbour exists.** It is where the
   costly misreadings are caught.
5. **Glossary drift stops the build.** A term used in code or conversation that is missing from the
   glossary, or used with a second meaning, is a spec gap: stop and update the spec
   (`SPEC-DRIVEN-DEVELOPMENT.md` §2.2).

---

## 3. The Bounded Context (Always)

The spec's §1 also states, in two or three sentences:

- the context the spec lives in (for example, "billing");
- its edges: which neighbouring contexts exist, and which glossary terms change meaning in them.

```markdown
**Context:** Billing. Reminders are part of billing; delivery of the email is not (it belongs to
the notification context, which treats "contact" as any address on file, not the billing contact).
```

A spec that cannot name one context is usually two specs, or a spec whose open questions include
"where does this end?". Put that question in §7 Open Questions rather than choosing.

---

## 4. The Context Map (When the Spec Has Integration Points)

When the spec's §6 Integration Points names another part of the system, state each relationship
and who owns the translation between the two vocabularies. The common shapes:

| Relationship | Means | What the spec states |
|--------------|-------|----------------------|
| Customer and supplier | One side is upstream and supplies; the downstream side's needs feed the upstream side's planning | Which side is upstream; what the downstream side may rely on; how its needs reach the upstream plan |
| Conformist | The downstream side has no say and adapts to what the upstream side publishes | Which side adapts, and that the upstream side does not plan for it |
| Translation layer (anti-corruption layer) | A layer keeps a foreign model's words out of this context | Where the layer sits; which foreign terms it maps to which glossary terms |
| Shared kernel | Two contexts share a small part of the model and change it together | Exactly what is shared; who must agree to change it |
| Published language | A documented exchange format both sides use | The format and its version |

```markdown
**Context map:** Billing is downstream of Accounts (customer identity) and upstream of
Notifications (it sends "send reminder" requests). A translation layer in Billing maps
Accounts' "primary contact" to our "billing contact" only when the account has none set. An
account with neither has no contact at all.
```

---

## 5. The Tactical Model (When the Domain Has Rules About State)

When the domain holds state with rules ("an invoice can be paid once", "a reminder is sent at most
once per invoice"), the spec's §2 Type Architecture expresses the model with these elements:

| Element | Is | Use it when |
|---------|----|-------------|
| **Entity** | A thing with an identity that persists while its values change | You must tell two things with equal values apart (two invoices for the same amount) |
| **Value object** | A thing defined only by its values, and never changed after it is made | Equality by value is the right rule (an amount with its currency, a date range) |
| **Aggregate** | A cluster of entities and values with one root, forming the consistency boundary | Some rules must hold after every change; the aggregate is what keeps them |
| **Command** | A request to change an aggregate, named as an imperative | A caller asks for a change that may be refused ("Record payment") |
| **Domain event** | Something that happened, named in the past tense | Other parts of the system react to the change ("Payment recorded") |

Rules:

1. **Each aggregate's rules are the spec's invariants.** They go in §4 Constraints & Invariants
   as P1, P2, ... and hold after every command. Agent-TDD makes them property tests
   (`AGENT-TDD.md` §3.2 Property Tests).
2. **A command either succeeds whole or is refused.** Each refusal is an error condition in §5,
   with its reason in glossary terms.
3. **Events are facts.** An event is never "undone"; a later event records the correction.
4. **Every element's name is a glossary term.**

```
aggregate Invoice (root: Invoice)
    identity: invoice_id
    values: amount: Money, paid_amount: Money, due_date: Date, reminder_sent_on: Date?
    commands:
        RecordPayment(payment)      refused if paid_amount + payment > amount
        SendReminder(today)         refused if reminder_sent_on is set
    events:
        PaymentRecorded, ReminderSent
    invariants:
        P1: at most one reminder per invoice
        P2: paid_amount ≤ amount
```

The notation is the kit's pseudocode (`SPEC-FORMATTING.md` §3); it says what holds, not how to
store it.

---

## 6. Procedure for Agents

At **Scope**, before writing the spec:

1. **Read what exists.** The current glossary, if the project keeps one, and the names in the code
   the work will touch. Existing names win unless the human lead says otherwise.
2. **List the human lead's nouns and verbs**, from their words as quoted in spec §0.
3. **Propose terms.** One glossary row per noun that the spec will use; a command or event per verb
   that changes state.
4. **Mark conflicts.** Where the human lead's word and the code's word differ, or one word is used
   two ways, write an Open Question with your recommendation. Do not choose silently.
5. **State the context**, and the context map if there are integration points.
6. **Add the tactical model** only if the domain has rules about state.
7. **Check the companion's "Words we use"** section uses the same terms, in plain definitions.

During **Build**, a name you need that the glossary does not have is a spec gap, not a naming
choice (§2 rule 5).

---

## 7. What This Document Does Not Require

- **No tool or workshop.** Event storming, domain storytelling and similar workshops are good ways
  for a team of people to find the same things together. The kit does not require them, and an
  agent working from the human lead's words can follow §6 alone.
- **No layered architecture.** DDD's tactical patterns are a way to state the model in the spec.
  How the code is organized stays the implementer's choice (`SPEC-FORMATTING.md` §1.3).
- **No glossary file.** The glossary lives in the spec. A project may also keep a shared one; if it
  does, the profile says where ("Shared glossary", `ADOPTING.md` §2).

---

## 8. Relationship to Other Methodologies

| Document | Connection |
|----------|-----------|
| `SPEC-FORMATTING.md` | Glossary and context in §1, tactical model in §2, invariants in §4, context map in §6 |
| `BEHAVIOR-SCENARIOS.md` | Scenarios are written only in glossary terms |
| `SPEC-DRIVEN-DEVELOPMENT.md` | Glossary drift is a stop-and-update trigger (§2.2) |
| `AGENT-TDD.md` | Aggregate invariants become property tests |
| `CODE-REVIEW.md` | The Conventions row checks names against the glossary |

---

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-12-13 | Initial release: glossary, bounded context, context map, tactical model, scaling rule and an agent procedure. |
| 1.1.0 | 2026-12-13 | Context map: Customer and supplier is separated from Conformist; the invoice example declares `paid_amount` and allows partial payment; the billing-contact fallback notes an account can have no contact; the Shared glossary slot is named. |
| 1.2.0 | 2026-12-15 | Allow inline terms for Minor changes. |
