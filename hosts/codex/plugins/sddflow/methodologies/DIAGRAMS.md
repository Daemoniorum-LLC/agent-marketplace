# Architecture Diagrams

**Version:** 1.0.2
**Status:** Public Domain
**Authors:** Claude + Human
**Date:** 2026-12-21
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

A project's standing architecture diagrams are part of its model of reality, the same model the spec
holds. They go stale with every change that alters the system's shape and does not take the diagram
along. This document is the one place the kit states the diagram rule: where diagrams live, which
changes must update which diagram, when to extend a diagram rather than add one, and what a mechanical
coverage check can and cannot tell you. Other documents link here instead of restating it.

---

## 1. Why Diagrams Are Part of the Model

A diagram is the densest form of memory a project has: a new session reads one picture instead of forty
files. That only holds while the picture is true. A diagram that has rotted is worse than none, because
it is a confident, readable, wrong answer.

Two failure modes cause each other:

- **Nobody maintains them.** If diagram updates wait for separate assignments, a change can
  leave readers following a route that no longer exists.
- **Nobody can see them.** A diagram can be current in source and unreadable in the viewer.
  Open it where collaborators will use it and check that the labels and connections are legible.

Enforcement without visibility produces compliance theatre. Visibility without enforcement produces
decay. A project needs both.

---

## 2. Where Diagrams Live

The **diagram home** is a slot in the project's adoption profile (`ADOPTING.md` §2). If the profile says
`none`, use `docs/diagrams/`.

- **Inside a spec**, use ASCII: it survives being pasted anywhere (`SPEC-FORMATTING.md` §5.1-5.2).
- **In the diagram home**, use a text format a renderer understands (for example mermaid): it renders
  for people and stays checkable by tools in a way box-drawing characters are not.
- A spec that needs to show structure already drawn in the diagram home **links** that diagram rather
  than copying it. A copy is a second thing to keep true, and it will not be kept true.

---

## 3. Which Changes Touch a Diagram

A change that alters the system's shape makes some diagram wrong. The generic triggers:

| The change | The diagram it touches |
|---|---|
| A module or component added, removed or renamed | the module or component map |
| A flow's sequence or participants change | that flow's sequence diagram |
| A gate, check or policy point added or changed | the diagram of gates or checks |
| A data store added, removed or reshaped | the data-store diagram |
| A process, port, service or deployment boundary added or moved | the topology diagram |
| A user-facing route or screen added, removed or moved | the interface-structure diagram |

A project may replace this list with its own table, naming its own diagram files, in the adoption
profile ("Diagram home and triggers"). Agents follow the profile's table where there is one, and this
list where there is not.

A change that genuinely needs no diagram update is the common case. Say so and move on. What must not
happen is the question going unasked.

---

## 4. Extend, Don't Add

When a change touches the system's shape:

1. **Does an existing diagram already draw the thing you touched?** Search the diagram home for its
   name. If one does, extend it.
2. **If none does, is the change a new subsystem or flow, with its own participants and sequence?** Only
   then does it earn a new file, and the change request says which diagrams were checked and why none
   fit.

A corpus of forty near-identical diagrams is worse than a corpus of eighteen maintained ones: each is a
claim about the system that someone now has to keep true, and the ones nobody reads rot first and
silently.

**Splitting** an over-large diagram is legitimate, but it is a deliberate act needing its own
justification: name the two *subjects* the halves are about. If the halves can only be called "part 1"
and "part 2", there is no seam there; extend instead.

---

## 5. The Duty at Each Stage

| Stage (`LIFECYCLE.md`) | Duty | Owning section |
|---|---|---|
| Spec update | A revision that changes the system's shape updates the diagrams too, or the model is only half updated | `SPEC-DRIVEN-DEVELOPMENT.md` §2.3 item 7 |
| Build | Match each structural change against §3; extend per §4 | this document |
| Verify: review | Ask "which diagram is now wrong?" on any diff that changes structure, and whether a new diagram file was argued | `CODE-REVIEW.md` §5 |
| Verify: audit | For each structural change, name the covering diagram and state COMPLIANT, NOT DRAWN or N/A with a reason | `COMPLIANCE-AUDITS.md` §4.6 |
| Throughout | Keep the project's agent instructions file pointing here, so agents receive the duty at all | `PROJECT-COORDINATION.md` §6 |

---

## 6. A Coverage Check, and Its Limits

The cheapest kind of rot (a component drawn by no diagram) can be checked mechanically: a test that
lists every component and fails when one appears in no diagram. Two properties make such a check real
(`AGENT-TDD.md` §3.7, `MEASUREMENT-INTEGRITY.md`):

- **The denominator comes from the world, not from the author.** List the components from the source
  tree, not from an array someone must remember to append to. A coverage check that counts only what it
  can already see always passes.
- **Check the exact Git revision under review.** Read both the source tree and the diagrams
  from that commit. Record its ID so a passing result from an older checkout cannot be
  mistaken for coverage of the proposed change.

**What it does not check** is everything else in §3: whether a flow diagram still draws the right
sequence, or a changed gate is still drawn as it was. That half is a duty on the author and the reviewer.
Citing a green coverage check as though it covered the rest is a checkbox audit
(`COMPLIANCE-AUDITS.md` §5.1).

---

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-12-13 | Initial release. Consolidated diagram guidance in one document with a common list of changes that trigger review. |
| 1.0.1 | 2026-12-15 | Update the project coordination reference. |
| 1.0.2 | 2026-12-21 | Illustrate diagram maintenance, readability and revision checks without project measurements. Generalised earlier history wording without changing any rule. |
