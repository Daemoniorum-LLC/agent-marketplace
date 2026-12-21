# Spec-Driven Development (SDD)

**Version:** 2.4.2
**Status:** Public Domain
**Authors:** Human + Claude
**Date:** 2026-12-21
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

Spec-Driven Development (SDD) keeps expected behavior, implementation and evidence aligned.
For Minor work, use the combined record in `ADOPTING.md` §6 throughout this workflow.

## 1. Philosophy

### 1.1 Core principle

Specify behavior precisely enough to audit each requirement. When evidence contradicts
an assumption, record the gap and pause affected work pending a decision.

### 1.2 Approved baselines

A specification describes expected behavior at a known revision. Preserve that baseline,
including contractual terms and acceptance criteria, when proposing a change.

### 1.3 The cost of discovery

Record a discrepancy when a test, implementation or review exposes it. Estimate the
impact on delivery, cost and compatibility before committing to a remedy.

### 1.4 Scope changes

A new prerequisite can change scope. Link the evidence, compare alternatives and pause
dependent work until the appropriate decision is recorded. Follow §7.2 for commitments.

## 2. Workflow

### 2.1 The SDD Cycle

```
┌─────────────────────────────────────────────────────────┐
│                                                         │
│    ┌─────────┐     ┌─────────┐     ┌─────────┐        │
│    │  SPEC   │────▶│  BUILD  │────▶│  LEARN  │        │
│    └─────────┘     └─────────┘     └─────────┘        │
│         ▲                               │              │
│         │                               │              │
│         │         ┌─────────┐          │              │
│         └─────────│  UPDATE │◀─────────┘              │
│                   │   SPEC  │                         │
│                   └─────────┘                         │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

1. **SPEC**: Document current understanding of requirements and architecture
2. **BUILD**: Implement according to spec
3. **LEARN**: Discovery happens—gap identified between spec and reality
4. **UPDATE SPEC**: Stop building. Formalize the discovery. Update the model.
5. **Return to BUILD**: Continue with corrected foundation

Before the first SPEC, scoping settles the domain's words and boundaries: the glossary and the bounded context ([DOMAIN-MODELING.md](./DOMAIN-MODELING.md) §6). Behaviour the spec promises is written as scenarios ([BEHAVIOR-SCENARIOS.md](./BEHAVIOR-SCENARIOS.md)).

The first BUILD starts only after the human lead approves the spec (sign-off S1 in
[LIFECYCLE.md](./LIFECYCLE.md) §3), and an UPDATE SPEC that changes behaviour already approved
goes back to the human lead for that part ([LIFECYCLE.md](./LIFECYCLE.md) §5).

### 2.2 When to Stop and Update

Stop implementation and update the spec when you discover:

- **Missing prerequisites**: Feature X requires Y, but Y isn't in spec
- **Incorrect assumptions**: Spec assumes X works way A, but it works way B
- **Architecture gaps**: Layers don't connect as specified
- **Dependency issues**: Required capability doesn't exist
- **Scope misunderstanding**: Problem is larger/different than modeled
- **Glossary drift**: A term used in code, tests or conversation is missing from the spec's glossary, or is used with a second meaning ([DOMAIN-MODELING.md](./DOMAIN-MODELING.md) §2)

### 2.3 What "Update Spec" Means

Updating the spec is not bureaucratic overhead. It means:

1. **Document the gap**: What did we discover?
2. **Analyze impact**: What does this affect?
3. **Revise the model**: How does our understanding change?
4. **Update prerequisites**: What must come first now?
5. **Renumber/reorganize**: Keep spec coherent
6. **Version the change**: Track evolution of understanding. Bump the spec version, add a revision-history row, and update the companion to the same version (`SPEC-FORMATTING.md` §2.6)
7. **Update the diagrams**: If the revised model changes the system's shape —
   a module, a flow's sequence, a gate, a store, a boundary — the
   architecture diagrams are part of the model and go stale with it. Extend
   the diagram that already draws the thing; a new file is an exception that
   needs arguing. The rule, with its trigger list, is in
   [DIAGRAMS.md](./DIAGRAMS.md) §3-4.
8. **Get S1 again if approved behaviour changed**: the changed part goes back to the human lead with
   a recommendation; the build of what depends on it waits ([LIFECYCLE.md](./LIFECYCLE.md) §5).

A spec revision that leaves the diagrams behind has only half-updated the
model. §1.1's principle cuts both ways: the spec models reality, and so does
the picture of it.

### 2.4 The Spec as Living Document

A good SDD spec includes:

- **Version history**: Track how understanding evolved
- **Status markers**: What's implemented, what's blocked, what's discovered
- **Prerequisites**: Explicit dependencies between components
- **Gap documentation**: Sections added when gaps discovered (not hidden)

---

## 3. Practical Example

### 3.1 Example: A Client for a Small Device

Suppose a device must send sensor readings over HTTP. Its firmware provides
a smaller set of libraries than the development machine.

**Initial spec (v0.1.0)**

- Open a connection to the configured endpoint.
- Send a batch of readings.
- Retry a failed transmission once.

**During implementation**

The client passes its tests on a workstation. A build for the target device
fails because the firmware lacks the socket interface used by the client.

The team records the missing prerequisite in the spec.
**Response**

1. Pause work on retries.
2. Document which interfaces the target provides.
3. Add a section for platform prerequisites.
4. Require a connection test on the device.
5. Update references to the sections that moved.
6. Revise the spec to v0.2.0.
7. Resume client work when the connection test passes.

**Resulting spec change**

```markdown
## 3. Platform prerequisites

### 3.1 Socket support

The target must open and close a connection to the test endpoint.

| Platform | Connection test | Next step |
|-----------|-----------------|-----------|
| Workstation | Pass | Keep as a control |
| Device | Blocked | Enable socket support |

#### Implementation order

1. Enable socket support in the firmware.
2. Build the connection test for the device.
3. Run it against the test endpoint.
4. Verify the HTTP client and its retry behavior on the device.
```

### 3.2 Time "Lost" vs. Time Saved

**Apparent cost:** ~30 minutes to update spec

**Avoided cost:**
- Building a client that depends on an unavailable library
- Discovering the missing dependency during deployment
- Rewriting the transport layer
- Repeating the client integration tests

---

## 4. Specs as Contracts, Not Constraints

### 4.1 Desired Reality, Not Implementation Mandate

A spec describes the reality we want to create. It does NOT:
- Dictate how to implement
- Constrain creative solutions
- Require specific variable names
- Mandate internal architecture

A spec DOES:
- Define observable behavior
- Establish invariants that must hold
- Specify contracts at boundaries
- Describe properties to verify

### 4.2 Agent Freedom Within Contracts

Agents implementing specs have full freedom to:
- Choose implementation approaches
- Optimize as they see fit
- Restructure internal design
- Use their full cognitive capabilities

Respect the approved behavior, design constraints and agreed delivery obligations.

### 4.3 Pseudocode, Not Binding Code

Specs should use pseudocode for examples:

```
// Spec pseudocode - illustrative, not binding
transfer_layer(idx):
    buffer ← get_transfer_buffer()
    async_copy(ram[idx] → buffer)
    return success
```

This specifies WHAT happens. The agent decides HOW:
- Which library to use
- How to structure the code
- What optimizations to apply
- How to handle the edge cases the spec names

WHICH edge cases matter is not the agent's call. Failure, empty and boundary cases are part of the model, so the spec states them (the template's Constraints & Invariants and Error Conditions sections, [SPEC-FORMATTING.md](./SPEC-FORMATTING.md) §2.2 Sections). The agent picks the mechanism; each named case gets a test that fails without it ([AGENT-TDD.md](./AGENT-TDD.md) §2.5 A Test Nobody Has Seen Fail). An edge case found during implementation is a discovery: it goes into the spec (§2.3 What "Update Spec" Means), not silently into the code.

### 4.4 Compliance, Not Conformance

We audit for compliance (behavioral match), not conformance (structural match):

| Audit Question | Type |
|----------------|------|
| "Does it use cudaMemcpyAsync?" | Conformance (wrong) |
| "Does transfer happen asynchronously?" | Compliance (right) |
| "Is the variable named `transfer_stream`?" | Conformance (wrong) |
| "Can compute overlap with transfer?" | Compliance (right) |

See [COMPLIANCE-AUDITS.md](./COMPLIANCE-AUDITS.md) for audit methodology.

---

## 5. Integration with TDD

SDD and TDD are complementary:

```
┌─────────────────────────────────────────────────────────┐
│                        SDD                              │
│   (What are we building? Is our model correct?)         │
│                                                         │
│    ┌───────────────────────────────────────────────┐   │
│    │                    TDD                         │   │
│    │   (Does the code match the spec?)              │   │
│    │                                                │   │
│    │    RED ──▶ GREEN ──▶ REFACTOR                 │   │
│    │                                                │   │
│    └───────────────────────────────────────────────┘   │
│                                                         │
│    When TDD reveals spec gap → Update spec (SDD)        │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

- **TDD** ensures code matches spec (micro-level correctness)
- **SDD** ensures spec matches reality (macro-level correctness)

The RED phase of TDD often reveals SDD-level gaps:
- "I'm writing a test, but I realize the spec doesn't account for X"
- "This test requires a capability the spec assumes but doesn't verify"

When this happens: stop TDD, update spec, then continue.

---

## 6. Principles Summary

### 6.1 The Five Principles of SDD

1. State the intended outcome in verifiable terms.
2. Link discoveries to evidence.
3. Address costs when discovered. Resolve missing prerequisites before continuing dependent work.
4. Pause work that depends on unresolved assumptions.
5. Keep decisions and revisions traceable.

### 6.2 Common pitfalls

Stop dependent work on a missing prerequisite. Update the spec and resolve the gap before resuming. Assigning an owner or date alone cannot clear the block. When an estimate changes, show the new evidence and update forecasts
without silently changing the approved scope.

## 7. Adopting SDD

### 7.1 Prerequisites

SDD requires:

- **Authority to stop**: Developers must be able to halt and update
- **Living specs**: Specs must be editable, versioned documents
- **Learning culture**: Gaps are discoveries, not failures
- **Long-term thinking**: Optimize for working systems, not velocity metrics

### 7.2 Contractual and financial commitments

Preserve the signed baseline and open a linked change request. Explain the discovery,
options, cost, schedule, delivery obligations and acceptance tests. Obtain the required
contractual authorization and renewed S1 for changed behavior before implementing it.
A technical approval alone cannot amend an agreement. If declined, preserve the baseline
and escalate any infeasible commitment. Give external contributors the approved revision,
decision history and evidence needed to verify delivery.

### 7.3 Organizational Adoption

For organizations:

1. **Start small**: One team, one project
2. **Track outcomes**: Compare defect rates, rework, tech debt
3. **Document discoveries**: Show the gaps SDD caught early
4. **Calculate true costs**: Include downstream costs of ignored gaps

---

## 8. Conclusion

Keep the approved baseline, the evidence that prompted a change and the resulting decision
traceable so the next reader can establish which behavior was authorized.

---

## License

This document is released into the public domain under CC0 1.0 Universal.

You may copy, modify, distribute, and use this work, even for commercial purposes, without asking permission.

https://creativecommons.org/publicdomain/zero/1.0/

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-01-20 | Initial public release. Illustrated how a missing platform prerequisite can change a design. |
| 1.1.0 | 2026-02-07 | Added Section 4: Specs as Contracts, Not Constraints. Clarified that specs model desired reality without binding implementation approaches. Added reference to COMPLIANCE-AUDITS.md. |
| 1.2.0 | 2026-09-14 | Added item 7 to §2.3 What "Update Spec" Means — the architecture diagrams are part of the model and go stale with a revision that leaves them behind. |
| 1.3.0 | 2026-10-08 | §4.3 Pseudocode, Not Binding Code: the agent decides how the spec's named edge cases are handled; which ones matter is stated in the spec and proven by tests. Aligns with the Correctness and Tests categories of the Review Map in CODE-REVIEW.md §6. |
| 2.0.0 | 2026-12-13 | Public edition: names no organization, platform or product as a requirement; tool bindings move to the project's adoption profile (ADOPTING.md). §2.3 item 7 links DIAGRAMS.md instead of a project instructions file; §2.1 names the S1 approval (LIFECYCLE.md); the §3 case study names no language. |
| 2.1.0 | 2026-12-13 | §1.1: a spec is a behavioural contract, not a scope commitment, in the same words as SPEC-FORMATTING.md, ending the apparent clash between the two documents. |
| 2.2.0 | 2026-12-13 | §2.1: scoping settles the glossary and bounded context (DOMAIN-MODELING.md), and behaviour is written as scenarios (BEHAVIOR-SCENARIOS.md). §2.2: glossary drift is a stop-and-update trigger. |
| 2.3.0 | 2026-12-13 | §2.3: versioning the change includes updating the companion, and a new step asks S1 again when approved behaviour changed; the Abstract says specs are not scope commitments but remain behavioural contracts, as §1.1 does. |
| 2.4.0 | 2026-12-15 | Respect contractual baselines and controlled scope changes. |
| 2.4.1 | 2026-12-15 | Restore the prohibition on deferring a prerequisite while continuing dependent work. |
| 2.4.2 | 2026-12-21 | Illustrate a missing platform prerequisite with a client for a small device. Generalised earlier history wording without changing any rule. |
