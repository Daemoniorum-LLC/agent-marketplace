# Specification Formatting Standards

**Version:** 2.10.1
**Status:** Public Domain
**Authors:** Claude (Opus 4.5) + Human
**Date:** 2026-12-21
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

**Minor changes** (LIFECYCLE.md §1.2). Use the plain-language combined record instead of the full template and companion. Preserve approved intent, revisions and decisions. The full format below applies to Standard and Critical.

This document defines formatting standards for specifications in projects that adopt this kit. Specs define testable behavior within applicable commitments. They state the desired model of reality precisely enough to check. They should use the kit's pseudocode notation, with pseudocode only for examples, preserving agent freedom while establishing clear requirements.

---

## 1. Philosophy

### 1.1 Specs Model Desired Reality

A specification is not:
- A tutorial
- Implementation documentation
- A constraint on creativity

A specification IS:
- A precise description of desired behavior
- A behavioural contract between spec author and implementer: what the system must do, stated precisely enough to audit. Observe change control for approved commitments (`SPEC-DRIVEN-DEVELOPMENT.md` §7.2).
- A model of reality we want to create

### 1.2 Pseudocode, Not Implementation

Specs should use pseudocode for examples, not language-specific implementation:

````markdown
**BAD - Binds to implementation:**
```rust
pub fn read_batch(
    input: &mut impl std::io::BufRead,
    limit: usize,
) -> std::io::Result<Vec<String>> {
    use std::io::BufRead;
    input
        .lines()
        .take(limit)
        .collect()
}

```

**GOOD - Specifies behavior:**
```
read_batch(input, limit):
    read at most limit records in input order
    report an error if a record cannot be read
    return the records
```
````

The pseudocode specifies WHAT happens. The implementer decides HOW.

### 1.3 Agent Freedom

Specs should not:
- Dictate variable names
- Require specific library choices
- Mandate internal structure
- Constrain optimization approaches

Specs should:
- Define observable behavior
- Specify invariants that must hold
- Establish contracts at boundaries
- Describe properties, not implementations

---

## 2. Document Structure

### 2.1 Header

```markdown
# [Component] Specification

**Version:** X.Y.Z
**Status:** Draft | Review | Approved (YYYY-MM-DD, by <human lead>) | Stable
**Date:** YYYY-MM-DD
**Parent Spec:** [Optional reference to parent spec]
**Work item:** <key, or "none">
**Review level:** <level, matched rule and reason per LIFECYCLE.md §1.1>
**Read at:** <commit the spec's claims about the code were checked against>
**Companion for human readers:** <spec file name>-human.md, same version (§2.6)

---
```

**Status values.** A spec moves through four values, in order:

| Status | Means | Who sets it |
|--------|-------|-------------|
| Draft | Being written; may be wrong anywhere | The agent |
| Review | Complete enough to approve; quality profile and threat model written (§2.7); open questions, including each residual risk, listed with recommendations; companion written | The agent |
| Approved | The human lead approved it and ruled every open question (sign-off S1 in `LIFECYCLE.md`); the date and the human lead's name go on the line | **Only the human lead** |
| Stable | Built, verified against the spec by audit, and the last phase merged (S4) | The agent, after the last phase's merge |

An agent never sets Approved, and never carries Approved over to a new version whose
behaviour changed: that version goes back to Review until the human lead approves the
changed part (`LIFECYCLE.md` §5).

### 2.2 Sections

```markdown
## 0. The Human Lead's Words

The human lead's request, quoted verbatim, and each later ruling with its date.
Everything else in the spec answers to this section.

## 1. Conceptual Foundation

Explain the mental model. Why does this component exist?
What problem does it solve? What are the key abstractions?
What are the goals and the non-goals?
Which words does this spec use, and what does each mean here
(the glossary)? Where does this part of the system end (the
bounded context)? See DOMAIN-MODELING.md §2-3.

## 2. Type Architecture

Define the types and their relationships. Use pseudocode
or the kit's pseudocode notation, not implementation language.
Where the domain has rules about state, this is the domain model
(DOMAIN-MODELING.md §5).

## 3. Behavioral Contracts

Specify what operations exist and what invariants they maintain.
Focus on observable behavior, not internal mechanics.
Name the commands and events where the domain is modelled that way.

## 4. Constraints & Invariants

List properties that must always hold, numbered P1, P2, ... These become
property tests in Agent-TDD. What is the upper bound on each input size or count?
The quality profile: a testable target for each quality area, or why it
does not apply (§2.7, QUALITY-ATTRIBUTES.md §2).

## 5. Error Conditions

Specify what can go wrong and how it should be signaled.
What happens one past the bound stated under Constraints & Invariants,
one past each budget, and when each dependency fails or is slow?

## 6. Integration Points

How does this component interact with others?
What are the trust boundaries — who may call this, and where is that checked?
Which other contexts does it talk to, and who translates between their
words and ours (the context map, DOMAIN-MODELING.md §4)?
Who could misuse this, and how? The threat model, and the data the
component handles (§2.7, SECURITY.md §2, §5). For each system it calls:
timeout, retries, idempotency, behaviour when unavailable, and why it is
needed (QUALITY-ATTRIBUTES.md §6.1). What makes each operation visible
(the signal plan, QUALITY-ATTRIBUTES.md §7.1)?

## 7. Open Questions

Acknowledge uncertainty. What isn't decided yet? Give each question
your recommendation; the human lead rules on each at S1.

## 8. Phases

Each phase as PhN, with its acceptance criteria PhN-ACm (§2.4, §3.4).
Behaviour a user or caller can observe is written as scenarios
(BEHAVIOR-SCENARIOS.md). Each mitigation in the threat model has an
abuse scenario (SECURITY.md §7), and each target in the quality profile
an acceptance criterion.

## 9. Preconditions

Name every fact this spec's phases DEPEND ON, and whether
each has been verified, including the reference environment absolute
targets are measured on. See §2.5.

## 10. Could Not Verify

What the author could not check, and who can, including any mitigation
not yet tested and any target not measured.

## 11. Revision History

One row per version (§9).
```

A section with nothing to say keeps its heading and says so in one line, so a reader
can tell "nothing here" from "forgotten".

**Existing specs keep their numbering** until their next major version. Nobody renumbers
a spec only to match this template; a spec adopts it the next time it changes in a way
that breaks its readers anyway.

For human-facing work include the brief from `UI-UX-DESIGN.md` §1.1 before S1.
Link the system version, affected components, flow states and measurable scenarios.
Separate hypotheses from observations. Include user impact, recovery and unresolved
questions in the companion. Keep research records outside both documents.

### 2.3 Status Markers

Use consistent markers throughout:

| Marker | Meaning |
|--------|---------|
| ✅ | Implemented and verified |
| ⚠️ | Partial or has known issues |
| ❌ | Not implemented |
| 🔮 | Future / planned |
| ❓ | Open question |

### 2.4 Phased Specs

Not every spec needs phases — a small, single-shot component doesn't. When a
spec IS broken into an implementation roadmap (see SPEC-DRIVEN-DEVELOPMENT.md
§3.1 for a worked example), give each phase a stable `PhN` id and a short list
of Acceptance Criteria (§3.4) — that phase's own definition of done, distinct
from the spec-wide Invariants in §4, which don't change from phase to phase.

### 2.5 Preconditions

**Every fact a phase depends on is listed, and marked VERIFIED or UNVERIFIED.**
`VERIFIED` states how it was checked. `UNVERIFIED` names who checks it and when.
An UNVERIFIED precondition blocks the phase that needs it — not the whole spec.

This is the **fixture-viability rule one level up**. That rule already asks "name
the state you must demonstrate, then confirm the fixture can produce it." A
precondition asks the same question about capability rather than data: does the
key exist, does the endpoint answer, is the field writable, is the tool installed?

Write a precondition for anything a phase cannot proceed without and did not
author itself. Typical shapes:

| Kind | Example | How to verify |
|---|---|---|
| A setting or env var exists | "a subagent-concurrency knob exists" | find the name in the binary, then **set it and confirm it is read** |
| An API answers | "the tracker's API is reachable" | one live request, record the status and the scale |
| A field is writable | "a record's field can be set" | check the write path AND the allowlist |
| A tool behaves as assumed | "`TMUX_TMPDIR` isolates" | run it, do not infer from the docs |

**Finding the name is not proving it is read.** A key that exists but is ignored
produces a control that silently does nothing — the same class of defect as a
setting wired to nothing.

**Why this is a required section.** Check assumptions while the design can
still change. A gate might match its own filename or reject the very fixture
needed to prove it catches a forbidden string. A required field may have no
supported write path. Try the gate on its own inputs and on a deliberately
invalid fixture. Trace the field from the documented setting to the endpoint
that receives it. Record the setting, endpoint and observed result.
Give the implementer enough detail to reproduce the check before
committing to a design.

A precondition that turns out false is a **finding**, not a failure — it belongs
in the spec as recorded evidence, so the next reader does not re-derive it.

### 2.6 The Companion for Human Readers

A spec is written for agents. The people who approve it, and the coworkers who need to know
what is coming, need something else: a plain-language version they can read in a few minutes
without the repository. That is the **companion**. It is the one document in this kit written
for people first (`AGENT-DOCUMENTATION.md` §1.2 says why the rest are not).

**When.** The agent that writes or updates a spec writes or updates its companion in the same
change:

- when the spec first moves to Review, so the human lead can read it before approving; and
- on every later version change of the spec, of any size. If a change has no effect a reader
  would notice, the companion's text may stay as it is, but its version line still moves, so a
  stale companion can never look current.

A spec in Draft needs no companion.

**Where, and what it is called.** Beside the spec, named `<spec file name>-human.md`: the
companion to `INVOICE-REMINDERS-SPEC.md` is `INVOICE-REMINDERS-SPEC-human.md`.

**Header.**

```markdown
# <Plain title>
**Companion to:** <spec file name>, version X.Y.Z (same version as this file)
**Status:** <the spec's status in words, e.g. "Approved by <human lead> on 2026-12-20">
**Date:** YYYY-MM-DD
```

**Sections, in order.** A section with nothing to say is left out.

1. **In short.** Three to five sentences: the problem, what will change, why now.
2. **What changes for people.** The behaviour in plain words, using the spec's scenarios
   rewritten as short examples.
3. **What is not included.** The spec's non-goals.
4. **Words we use.** The glossary terms a reader needs, in plain definitions.
5. **How we'll get there.** One line per phase: what it delivers that someone could notice.
6. **Decisions and open questions.** What was decided and by whom; what is still open and who
   decides.
7. **Risks and what we couldn't check.** From the spec's Could Not Verify and Preconditions,
   and each residual risk in plain words (§2.7). Leave out any detail that would help someone use a
   weakness that is not yet fixed: the spec holds that detail, and the companion may be shared.
8. **What changed in this version.** One to three lines.

**It leaves out** pseudocode, type definitions, invariant notation, acceptance-criterion ids in
the visible text, file paths, internal tool names, test names, instructions to agents, secrets,
and internal identifiers the human lead has not cleared for sharing.

**Style.** Plain language and whole sentences, readable by a coworker with no access to the
repository, at most 900 words. No links to files a reader cannot open.

**Fidelity.** The companion says nothing the spec does not. Each section ends with an HTML
comment naming the spec sections it comes from (`<!-- from §1, §8 Ph1 -->`), invisible when
rendered, so a reviewer can check every sentence against its source. A writer who needs to say
something the spec does not say has found a gap in the spec: update the spec first, then the
companion.

**Sharing.** The agent produces the companion; the human lead decides who receives it.

**How a stale companion is caught.**

```
Given a spec and its companion both at 1.2.0
When the spec moves to 1.3.0 and the companion does not
Then the compliance audit records a DEVIATION at priority HIGH (COMPLIANCE-AUDITS.md §4.7)
And the code review's Conventions row flags it (CODE-REVIEW.md §6.1)
And the human lead is not asked for S1 or S4 until it is fixed (LIFECYCLE.md)
```

#### 2.6.1 Companion Template

```markdown
# <Plain title>
**Companion to:** <SPEC FILE>.md, version X.Y.Z (same version as this file)
**Status:** <in words>
**Date:** YYYY-MM-DD

## In short
<Three to five sentences.>
<!-- from §0, §1 -->

## What changes for people
<Each scenario as a short example.>
<!-- from §3, §8 -->

## What is not included
<The non-goals.>
<!-- from §1 -->

## Words we use
- **<term>:** <plain definition>
<!-- from §1 -->

## How we'll get there
1. <Phase 1: what someone could notice.>
<!-- from §8 -->

## Decisions and open questions
<Decided, by whom; still open, who decides.>
<!-- from §0, §7 -->

## Risks and what we couldn't check
<From Could Not Verify and Preconditions.>
<!-- from §9, §10 -->

## What changed in this version
<One to three lines.>
<!-- from §11 -->
```

#### 2.6.2 A Short Worked Example

```markdown
# Reminders for overdue invoices
**Companion to:** INVOICE-REMINDERS-SPEC.md, version 1.1.0 (same version as this file)
**Status:** Approved by the human lead on 2026-12-20
**Date:** 2026-12-20

## In short
Customers sometimes forget to pay, and today nobody notices until month end. This change sends
one polite reminder when an invoice is a week overdue, so most late payments are sorted out
without anyone chasing them.
<!-- from §0, §1 -->

## What changes for people
- If an invoice is a week overdue, one reminder goes to the customer's billing contact.
- If the customer pays before the week is up, no reminder goes out.
- If there is no billing contact on file, nothing is sent and the invoice shows "no contact".
<!-- from §3, §8 Ph1 -->

## What is not included
Second reminders, late fees and phone calls.
<!-- from §1 -->

## Words we use
- **Overdue:** past the due date printed on the invoice, by the customer's own time zone.
<!-- from §1 -->

## How we'll get there
1. Reminders are sent for overdue invoices.
2. The invoice list shows when each reminder went out.
<!-- from §8 -->

## Decisions and open questions
The human lead chose seven days rather than three. Still open: whether reminders go out at
weekends; the human lead decides before phase 2.
<!-- from §0, §7 Q2 -->

## Risks and what we couldn't check
We could not test with the real mail service; the first live reminders will be watched.
<!-- from §10 -->

## What changed in this version
The "no contact" case was added after review.
<!-- from §11 -->
```

### 2.7 Quality Profile, Threat Model and Data

Each Standard or Critical spec carries a quality profile in its section 4 Constraints & Invariants, and a threat model in
its section 6 Integration Points. `QUALITY-ATTRIBUTES.md` and `SECURITY.md` own the rules; this section
says where they go in a spec.

- **Every full spec** has a quality profile: one row per quality area in the project's list, each with a
  bound, invariant or conformance target or one line on why it does not apply (`QUALITY-ATTRIBUTES.md` §2). Defaults come
  from the project; an agent may tighten one with a reason, and only the human lead loosens one.
- **Each target** becomes an acceptance criterion in section 8, or is listed in section 10.
- **A spec that calls other systems** has a dependency table in section 6 (`QUALITY-ATTRIBUTES.md`
  §6.1), and **a spec with operations** a signal plan there (`QUALITY-ATTRIBUTES.md` §7.1).

- **Every full spec** answers the three questions in `SECURITY.md` §2.1: what untrusted input crosses in,
  including what the agent building it will read; what the component and its agent can read, write,
  call or spend, and whether each is the least needed; which secrets and personal data it touches and
  where they could end up. Security is never "not applicable".
- **A spec that crosses a line** named in `SECURITY.md` §2.2 (untrusted callers, authentication, secrets
  or personal data, code or queries built from input, an AI model that can act, a new dependency, a
  change to permissions or the build) carries the full model: assets, actors, entry points, threats,
  mitigations, residual risks.
- **A spec that handles data that is not public** lists it in a data inventory (`SECURITY.md` §5.1).
- **Each mitigation** becomes an acceptance criterion written as an abuse scenario in section 8
  (`SECURITY.md` §7).
- **Each residual risk** is an open question in section 7, with a recommendation; only the human lead
  accepts one (`SECURITY.md` §8).
- **The companion** names residual risks in plain words and leaves out exploitable detail (§2.6).

A spec without its quality profile or its threat model is not complete enough for Review (§2.1).

---

## 3. Pseudocode Style

### 3.1 The Kit's Pseudocode Notation

Borrow notation for clarity, without requiring knowledge of any particular language:

````markdown
## Type Definitions

```
TokenId<V>:
    raw: u32
    invariant: raw < V

Vocabulary<V>:
    phf: PerfectHashFunction
    meta: [(offset: u32, len: u16)] of size V
    blob: memory-mapped bytes
```

## Operations

```
Vocabulary.get(token: string) → Option<TokenId<V>>:
    h1 ← phf.hash1(token)
    d ← phf.displacements[h1 mod len(displacements)]
    h2 ← phf.hash2(token, d)
    idx ← h2 mod V

    if phf.hashes[idx] = phf.hash_verify(token):
        return Some(TokenId(idx))
    else:
        return None
```
````

### 3.2 Notation Conventions

| Symbol | Meaning |
|--------|---------|
| `←` | Assignment |
| `→` | Returns / produces |
| `∈` | Element of |
| `∀` | For all |
| `∃` | There exists |
| `⟹` | Implies |
| `≈` | Approximately equal |
| `◊` | Uncertain/stochastic |
| `!` | Verified/certain |
| `~` | Reported/external |

### 3.3 Invariant Notation

````markdown
## Invariants

```
P1: ∀ record ∈ batch:
    accepted(record) ⊕ rejected(record)
    // Every record gets exactly one outcome

P2: ∀ t:
    compute_buffer.state = Computing ⟹ transfer_buffer.state ∈ {Transferring, Ready}
    // Compute and transfer can overlap

P3: buffer_a.batch ≠ buffer_b.batch ∨ (buffer_a.batch = None ∧ buffer_b.batch = None)
    // Two nonempty buffers never hold the same batch
```
````

### 3.4 Acceptance Criteria Notation

Acceptance Criteria are **not** Invariants (§3.3). An Invariant is a property
that holds always, for the whole component, no matter which phase is being
built. An Acceptance Criterion is a completion condition for ONE phase of an
implementation roadmap (§2.4) — the thing that must be true before that phase
is done and the next one starts. A phased spec needs both: Invariants describe
the system; Acceptance Criteria describe "are we there yet" for one slice of
it.

Each phase gets a stable id (`PhN`), and each of its criteria a stable id
(`PhN-ACm`) — never reuse `P` for phase numbers, that prefix already means
Invariant (§3.3). Stable ids let an audit — human or automated — reference
exactly which criterion it's checking, and stop a later phase from quietly
absorbing an earlier phase's unmet criterion:

```markdown
## Phase 2: Streaming Ingest

**Acceptance Criteria:**
- `Ph2-AC1`: A 10GB file ingests in under 60s on the reference machine.
- `Ph2-AC2`: A malformed record is skipped, logged with its byte offset, and counted in the ingest summary; a run with skips does not report itself clean.
- `Ph2-AC3`: Re-running ingest on the same file is a no-op (idempotent).
```

`Ph2-AC2` says where a skip is seen and that a run with skips cannot pass as
clean. "Skipped and logged" alone would let a run that dropped half its input
report success — the failure ARCHITECTURAL-CONSTRAINTS.md §4.2 Rules forbids
in rule 7 ("A handled failure must still be seen": log each instance and keep
a count someone reads) and rule 5 ("Never report success for work not done").
The criterion restates those rules for this phase; it adds none.

**Behaviour is written as a scenario.** A criterion that states behaviour a
user or caller can observe takes the Given/When/Then form under its id, using
only glossary terms; a size limit, time budget or structural rule may stay a
plain claim, like `Ph2-AC1` above. The form, its style rules and outlines are
in BEHAVIOR-SCENARIOS.md:

```
Ph2-AC2: A malformed record is skipped and counted
  Given a file whose third record is malformed
  When ingest runs
  Then records 1, 2 and 4 onward are stored
  And the ingest summary reports 1 skipped record with its byte offset
  And the run reports itself as having skips, not clean
```

Write each criterion as a **testable, falsifiable claim**, not a task —
"implement the retry logic" is a task; "a transient network error retries 3x
with backoff, then surfaces to the caller" is a criterion. If you can't
imagine the test that would fail when a criterion isn't met, it isn't one yet
— the same discipline as Agent-TDD's Evidential Test (AGENT-TDD.md §2.4).
Write criteria for the edge cases, not only the main path: AGENT-TDD.md
§3.1.1 Edge-Case Classes lists the classes to walk through.

A criterion that names a *state* to demonstrate (a screen after a refusal, an
error banner, one specific outcome of a branching decision) is only checkable
if some fixture can actually reach that state. Before it's reviewed — ideally
before the phase is even implemented — confirm the chosen fixture (ticket,
repo, dataset) can produce the state the criterion needs, not just a
plausible-looking one. A fixture that structurally cannot reach the state
(all of its real branches take a naming pattern the code path under review
never selects, say) makes every screenshot of it invalid no matter how
convincing it looks — and that discovery, made only after a review round is
spent on it, is a wasted round, not a caught bug.

---

## 4. Examples vs Specifications

### 4.1 Specification (Required Behavior)

````markdown
## 4.2 Buffer State Transitions

The buffer state machine has four states:

```
Empty → Transferring → Ready → Computing → Ready
           ↑                        |
           └────────────────────────┘
```

**Transitions:**
- `begin_transfer()`: Empty → Transferring, or Ready → Transferring
- `wait_transfer()`: Transferring → Ready
- `begin_compute()`: Ready → Computing
- `end_compute()`: Computing → Ready

**Invariant:** A buffer in Computing state cannot begin transfer.
````

### 4.2 Example (Illustrative, Non-Binding)

````markdown
## Example: Reading a File in Batches

One buffer holds the batch being processed while the other receives data.

```
begin_transfer(current_buffer)
loop:
    wait_transfer(current_buffer)
    if current_buffer is empty:
        break
    begin_transfer(next_buffer)
    begin_compute(current_buffer)
    parse_records(current_buffer)
    end_compute(current_buffer)
    swap(current_buffer, next_buffer)
```

Implementers may structure this differently as long as invariants hold.
````

### 4.3 Example Code That A Tool Checks

§1.2 says a spec's examples are pseudocode, and that stays true: a block fenced with no
word, or with any word not listed below, is prose. Nobody compiles it.

A spec about a programming language, or about code in one, may also hold real examples in
that language. Such a block is a claim about the language, and a claim can be checked.
A block labelled as a complete program may contain only a fragment or use keywords
from a different language. Readers also need to know which result to expect.
Use the word after the fence to declare the block's **kind** so a checker can
apply the right acceptance rule. State the expected output or error when it matters.
Below, `<lang>` is the project's fence word for the language, such as `python` or `rust`.

| Fence | The block is | A checker requires |
|-------|--------------|--------------------|
| `<lang>` | a whole file | the compiler or interpreter accepts it, with no warning |
| `<lang>-fragment` | statements | the same, with the statements placed inside a function body |
| `<lang>-wrong` | what NOT to write, a whole file | the compiler or interpreter refuses it, or warns |
| `<lang>-wrong-fragment` | the same, for statements | the same |
| `<lang>-open` | an example whose meaning awaits a ruling | nothing is compiled; a dated Status note follows it |
| `<lang>-notation` | syntax shown with metavariables, not statements | nothing is compiled |
| any other word, or none | not this language | nothing: it is prose |

A block may also state what it does, in comments on lines of their own, written in the
language's own comment syntax (`//` below). `Output:` is the form
`AGENT-DOCUMENTATION.md` §4.4 Code Examples already uses; `Error:` is spelled to match it:

- `// Output: <line>`, one per line of output, in a `<lang>` or `<lang>-fragment` block.
  The checker then RUNS the program: it must print exactly those lines and exit 0.
- `// Error: <CODE>` in a wrong block: that diagnostic code must be among those reported.
  A wrong block with no code stated passes on any refusal, which proves less.

Three rules keep the kinds honest:

1. **A warning counts against an example.** A compiler that accepts another language's
   spelling with a warning and exit 0 has not accepted the example a spec holds up.
2. **`<lang>-open` is not a place to put a red out of sight.** It is for a block that cannot
   be made green without choosing a meaning nobody has ruled on yet, and marking it wrong
   would be choosing too. It must be followed directly by a line starting
   `> **Status note (YYYY-MM-DD):` that names the open question. A checker reports how many
   open and notation blocks each run saw, so relabelling is visible.
3. **A block you touch has to be right.** The reds a spec starts with are listed by the
   checker itself, never by hand, and the list only shrinks: a red block that is edited and
   still red is a new red.

The kit names no checker. A project that uses these kinds names its fence word and its
checker in its adoption profile ("Spec example checker", `ADOPTING.md` §2); a project whose specs hold only pseudocode
needs neither.

---

## 5. Diagrams

### 5.1 ASCII Art for Portability

````markdown
## Memory Layout

```
+----------------------------------+
|         Import workspace         |
+----------------+-----------------+
| Current buffer | Next buffer     |
| 64 KB          | 64 KB           |
+----------------+-----------------+
```
````

### 5.2 Timeline Diagrams

````markdown
## Pipeline Execution

```
Time ────────────────────────────────────────────────────────────────>

Reader:
    [read A]──[read B]──[read C]
           ↓         ↓         ↓
Processor:
           [parse A]─[parse B]─[parse C]
```
````

### 5.3 Mermaid for Repo Architecture Diagrams

§5.1 and §5.2 are about diagrams INSIDE a spec, where ASCII wins because it
survives being pasted anywhere. A project's standing architecture diagrams
are a different artifact with a different reader. They live in the project's
diagram home ([DIAGRAMS.md](./DIAGRAMS.md) §2) in a text format a viewer can
render, such as mermaid, and are machine-checkable in a way ASCII is not (a
coverage check can ask whether every module is named, [DIAGRAMS.md](./DIAGRAMS.md)
§6; it could not ask that of a box-drawing character).

Use mermaid there, ASCII here. A spec that needs to show the same structure
should link the diagram rather than copy it — a copy is a second thing to
keep true, and it will not be kept true.

### 5.4 Adding to a Diagram vs. Adding a Diagram

When a spec's work changes the system's shape, the diagrams change with it.
Extend the diagram that already draws the thing you touched; a new diagram,
or a split, needs its own justification. The rule, with its triggers and the
splitting test, is in [DIAGRAMS.md](./DIAGRAMS.md) §3-4, the one place the
kit states it.

---

## 6. Tables for Structured Data

### 6.1 Requirement Tables

```markdown
## Requirements

| ID | Requirement | Priority | Status |
|----|-------------|----------|--------|
| R1 | Buffer swap must be O(1) | MUST | ✅ |
| R2 | Transfer must be async | MUST | ⚠️ |
| R3 | Support batch sizes 1-64 | SHOULD | ❌ |
```

### 6.2 Constraint Tables

```markdown
## Constraints

| Constraint | Value | Rationale |
|------------|-------|-----------|
| Max batch size | 64 records | Bound memory use |
| Min read size | 1 KB | Reduce small reads |
| Max record length | 4096 bytes | Bound parsing time |
```

---

## 7. Linking and References

### 7.1 Internal References

```markdown
See [Section 4.2: Buffer State Transitions](#42-buffer-state-transitions)
for state machine details.

This builds on [SPEC-DRIVEN-DEVELOPMENT.md](./SPEC-DRIVEN-DEVELOPMENT.md).
```

### 7.2 External References

```markdown
## References

- RFC 4180, section 2, for quoted fields in CSV records
- Unicode Standard, chapter 3, for text encoding requirements
- Parent spec: `../import-format.md` v2.1.0
```

---

## 8. Open Questions Section

Every spec should acknowledge uncertainty:

```markdown
## Open Questions

1. **Queue order:** Should small imports run first?
   - They would finish sooner.
   - Large imports could wait indefinitely.

2. **Buffer ownership:** Should workers share a pool?
   - Sharing saves space but introduces contention.

3. **Batch size:** Should it vary with the input rate?
   - A fixed size is simpler to test.
```

---

## 9. Version History

Track evolution of understanding:

```markdown
## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 0.1.0 | 2026-01-15 | Initial draft |
| 0.2.0 | 2026-01-20 | Added stream architecture after discovering context issues |
| 0.3.0 | 2026-02-01 | Revised hot/cold boundary calculation |
| 1.0.0 | 2026-02-07 | Stable release after implementation validation |
```

---

## 10. Summary

Good specs:
- Model desired reality, don't constrain implementation
- Use pseudocode for examples, not binding code
- Specify behaviors and invariants
- Acknowledge uncertainty in open questions
- Track evolution in version history
- Enable compliance auditing through precise requirements

Write a verifiable behavioral contract. Preserve approved baselines and authorize scope changes before implementing them.

---

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-02-07 | Initial release |
| 1.1.0 | 2026-07-28 | Added §2.4 Phased Specs and §3.4 Acceptance Criteria Notation — per-phase completion conditions (`PhN-ACm`), distinct from spec-wide Invariants |
| 1.2.0 | 2026-09-14 | Added §5.3 Mermaid for Repo Architecture Diagrams (ASCII inside a spec, mermaid for the standing corpus; link rather than copy) and §5.4 Adding to a Diagram vs. Adding a Diagram — extending is the default, splitting needs two nameable subjects. |
| 1.3.0 | 2026-10-08 | Aligned with a ten-category MR review rubric. The §3.4 example `Ph2-AC2` now says where a skipped record is seen and that a run with skips does not report clean, as an example of ARCHITECTURAL-CONSTRAINTS.md §4.2 rules 5 and 7 (no new rule). §3.4 points edge-case criteria at AGENT-TDD.md §3.1.1 Edge-Case Classes. §2.2 template prompts now ask for the upper bound on each input size or count (template section 4 Constraints & Invariants), what happens one past it (template section 5 Error Conditions), and who may call the component and where that is checked (template section 6 Integration Points). |
| 1.4.0 | 2026-10-10 | Proposed §4.3 Example Code That A Tool Checks, approved in 2.1.0. Fence labels distinguish full programs, fragments, negative examples, open questions and notation. Examples can specify expected output or errors. Unlabelled blocks remain pseudocode. |
| 2.0.0 | 2026-12-13 | Public edition: names no organization, platform or product as a requirement; tool bindings move to the project's adoption profile (ADOPTING.md). §3.1 is the kit's pseudocode notation; precondition examples are neutral; §4.3 names the checker through the profile; §5.3-5.4 link DIAGRAMS.md. |
| 2.1.0 | 2026-12-13 | §2.1: the header adds Work item, Read at and the companion line; status values are Draft, Review, Approved, Stable, and only the human lead sets Approved. §2.2: the template has sections 0-11 (the human lead's words, phases and Could Not Verify added; Preconditions moves to 9); existing specs keep their numbering until their next major version. New §2.6 The Companion for Human Readers, with a template and a worked example. §4.3 approved in a general form for any language, with the checker named in the profile. Abstract, §1.1 and §10: a spec is a behavioural contract, not a scope commitment, matching SPEC-DRIVEN-DEVELOPMENT.md §1.1. |
| 2.2.0 | 2026-12-13 | Template prompts point to DOMAIN-MODELING.md (glossary and bounded context in §1, domain model in §2, context map in §6) and BEHAVIOR-SCENARIOS.md (scenarios in §8). §3.4: a criterion that states observable behaviour is written as a scenario. |
| 2.3.0 | 2026-12-13 | New §2.7 Threat Model and Data, pointing to SECURITY.md: every spec answers three security questions in section 6, and one that crosses a trust boundary carries the full threat model and a data inventory; mitigations become abuse scenarios in section 8; residual risks are open questions in section 7. §2.1: Review needs the threat model. §2.2 prompts for sections 6, 8 and 10 updated. §2.6: the companion's risks section names residual risks without exploitable detail. |
| 2.4.0 | 2026-12-13 | §2.7 becomes Quality Profile, Threat Model and Data, pointing to QUALITY-ATTRIBUTES.md: every spec has a quality profile in section 4, a dependency table and signal plan in section 6, and each target becomes a criterion. §2.1: Review needs the quality profile. §2.2 prompts for sections 4, 5, 6, 8, 9 and 10 updated. |
| 2.5.0 | 2026-12-13 | Stable is set after the last phase's merge, as `LIFECYCLE.md` has it; the bare "(§7.1)" names `QUALITY-ATTRIBUTES.md`; the fence word and checker slot is named. |
| 2.6.0 | 2026-12-13 | Accept all testable quality target forms. |
| 2.7.0 | 2026-12-13 | Record review classification in the spec header. |
| 2.8.0 | 2026-12-13 | Add the design brief before approval and protect nested sample fences. |
| 2.9.0 | 2026-12-13 | Include review classification in the header alongside design brief guidance. |
| 2.10.0 | 2026-12-15 | Define the Minor alternative and preserve delivery commitments. |
| 2.10.1 | 2026-12-21 | Generalise specification, precondition and checked code examples. Generalised earlier history wording without changing any rule. |
