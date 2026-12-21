# Architectural Constraints

**Version:** 2.1.4
**Status:** Public Domain
**Authors:** Claude (Opus 5) + Human
**Date:** 2026-12-21
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

Architectural Constraints are the limits an agent applies **while building**, so
that a codebase does not have to be rescued later.

Every other document in this kit governs correctness: what to assert, where to
run it, whether the check can fail, whether the implementation matches the spec.
A codebase can satisfy all of them and still become unmaintainable, because
maintainability is not a property of any single change. It is a property of the
**aggregate**, and no individual commit is ever the one that made it bad.

A file can accumulate unrelated features one small change at a time.
Each addition may pass review while the file, its shared state and its
largest function all grow harder to understand. Check their size and
responsibilities as part of each change.

---

## 1. Philosophy

### 1.1 Core Principle

**Locality is the property being defended. Everything here protects it.**

When something breaks, the cost of fixing it is set by how much you must read to
find it. A specific error in a small module can point straight to the
failing operation. A generic exception from a large function leaves the
reader to reconstruct every path that could have raised it.

Oversized units and generic errors are the same defect wearing different clothes.
Both answer the question *where is the bug* with *somewhere*.

### 1.2 Why This Needs To Be Stated For Agents Specifically

People often notice a function becoming hard to navigate as they scroll,
lose context and hesitate before editing it. That friction gives them a
reason to split the function.

**An agent has no such signal.** It reads what it needs, writes what was asked,
and the increment is reasonable in isolation. Add a match arm to a large match:
reasonable. Add a field to a struct that already has many: reasonable. Each step is
defensible and the trajectory is not, and nothing in the process was ever
positioned to object.

So the constraint must be **explicit, numeric, and enforced**, because the
implicit version — taste, discomfort, "you'd know it when you see it" — is the
one thing an agent cannot supply for itself.

### 1.3 "It Works" Is Not The Standard

Consider a long registration routine where the order of two handlers
determines which one runs. Reordering a call can change the selected
handler while every test that checks only for a successful return still
passes. Isolate the selection rule and test which handler runs.

---

## 2. Size Constraints

### 2.1 The numbers

| Unit | Ceiling | Over it |
|---|---|---|
| **File** | **300 lines** | split, or write the justification in the change request |
| **Function / method** | **80 lines** | split, or write the justification in the change request |
| **Function nesting depth** | **4 levels** | flatten (early return, extract), or write the justification in the change request; advisory, see below |
| **Function decision points** | **10** (each branch and each loop) | split, or write the justification in the change request; advisory, see below |

Blank lines and comments count. The ceiling is about how much must be held in
mind at once, and a comment you must read is not free.

These are ceilings, not targets. Most files should be well under.

**Size is not the only way a function becomes hard to hold in mind.** A
40-line function nested eight deep, or with twenty branches, is within the line
ceiling and still cannot be read in one pass. The last two rows bound that
structural complexity. Nesting depth counts the deepest block inside the
function body: `if`, loop, `match` or `switch` arm, `try`, and closures that
contain any of these. Decision points count each branch condition (an `if`, each
`else if`, each `case` or match arm past the first, each `&&` or `||` in a
condition) and each loop. A project may use its tooling's own count, such as
cyclomatic complexity, and says which in its adoption profile ("Complexity count", `ADOPTING.md` §2).

The two structural ceilings are introduced **advisory** (§6): they are reported
and justified like the others, but nothing fails on them yet. They start failing
when the project's baseline lists every function already over them, so that
only a new function over a ceiling, or a listed one that grows, is a finding.
The change that turns them on states that condition and records the baseline.
"Complexity" in this document always means this structural kind. How cost grows
with input is algorithmic complexity, which `QUALITY-ATTRIBUTES.md` §4 owns.

### 2.2 Justification, not exemption

A unit over the ceiling is not forbidden. It is **required to say why**, in the
change request, in a sentence a reviewer can disagree with:

```
dispatch.rs is 340 lines because it is one exhaustive match over the opcode
set; splitting it would separate arms from the enum they must stay exhaustive
against.
```

That is a real reason. These are not:

- "it's cohesive" — assert the seam, do not name the feeling
- "splitting adds indirection" — indirection is the cost being paid for locality
- "it's mostly generated" — then generate it into its own file and exclude it
- silence

A justification that could be pasted onto any oversized file is not a
justification.

### 2.3 The rule that stops growth

**An agent adding to a unit already over the ceiling splits first, and adds
second.**

This is the most important rule in this guide. Check the size of each
affected unit at the moment a change would grow it. A ceiling that
applies only to new code leaves existing oversized units free to grow
with every feature.

If the split cannot be done in the same change — genuinely entangled state, a
hotfix under time pressure — say so explicitly and file the split as a work item
before merging, with the consumer named. A split nobody filed is a split
nobody does.

**This rule is not limited to defect fixes.** A feature that adds to an
over-ceiling unit splits first, exactly as a fix does. From the file's point of
view there is no difference between "I am fixing something here" and "I am adding
something here": both make it larger, and a run of features makes it larger faster
than any single fix ever does.

**A carve's own mechanical cost is not growth.** Splitting a unit has a price
paid IN the parent, and a gate that counts lines will read that price as the very
growth the rule forbids:

- the parent gains a declaration for the new child — in Rust, `mod child;`, because
  the module declaration lives in the parent, not the file it names;
- the moved item gains a visibility qualifier — `fn f(` becomes `pub(super) fn f(`,
  because a private item called across the new boundary must be reachable.

Neither changes behaviour. Usually the parent still ends net smaller and nobody
notices. It only surfaces when the carve splits a SIBLING: the parent gains the
declaration and loses nothing, so it grows by one line while over the ceiling and
trips this rule for obeying it.

**The discriminating test is that the growth IS the declaration.** Every line the
over-ceiling parent gained must be a declaration naming a module whose file is new
in the same change. If the parent gained anything else, it is growth and stays red.

**Why a combined line count can mislead.** Extracting code from a parent
into a child can add imports and a file header. The combined size can rise
even when the parent shrinks. If the code moves from a sibling, the parent
may gain only the declaration and lose no lines at all. In both cases,
inspect what the parent gained. A rule requiring the combined size to stay
flat would reject legitimate extractions.

### 2.4 When to question the ceiling itself

The numbers in 2.1 are a judgement, not a law, and they may one day be wrong. But
"the ceiling feels strict" is a feeling, and this section exists so that changing
it requires evidence rather than a bad afternoon.

**Raise the ceiling only when one of these has actually happened:**

1. **A carve is genuinely impossible or disproportionate, and the blocker is not a
   tool defect.** The qualifier is the whole criterion. If the build
   cannot load an extracted module, reproduce the problem with a minimal
   example. Check module resolution and tooling before treating the
   failure as a permanent limit on the design.
2. **Ratchet bookkeeping fails repeatedly, not once.** A shrink owes its baseline
   edit as much as a growth does, and forgetting one turns a repo red. Three such
   misses in a fortnight is a signal about the mechanism. One is the gate working.
3. **A specific file where splitting at the ceiling demonstrably makes the code
   worse** — named, with the before and after available to read. Not a category of
   file; a file.

**These do not count:**

- the baseline has many entries. A large baseline is a measurement of the codebase,
  not a complaint about the ceiling.
- a session found the rule inconvenient in the moment.
- nobody has objected, so presumably it is fine — silence is not evidence either way.

**And know the price before paying it.** The ceiling and the ratchet do different
jobs: the ceiling governs new units, the ratchet freezes existing ones so they can
only shrink. Raising the ceiling releases every file between the old number and the
new one from the ratchet — they become free to grow again up to the new limit.
Before changing the limit, count the files that would leave the baseline.
If the higher ceiling is intended only for new work, retain the recorded
limit for each existing entry.

Feature work can enlarge an oversized dispatcher and its handlers even
while every defect fix follows §5.5. Apply the growth check to all changes.
Verify that a feature adding code to an oversized unit actually fails the
gate (§6).

---

## 3. Decomposition

### 3.1 State decomposes before text

Splitting a file whose methods all need the same object moves the problem without
reducing it. If every extracted method still takes `&mut self` over sixty fields,
the files are smaller and the coupling is identical — the reader still needs the
whole object to understand any part.

**So the order is: decompose the state, then split the files.** Cluster the
fields by which methods actually touch them, derive the clusters from the code
rather than from what the names suggest, promote each cluster to its own type,
and narrow the receivers. A method that needs one cluster takes that cluster.

Splitting first and decomposing second means moving the same code twice.

### 3.2 The god-object trigger

**A type carrying more than ~10 fields is a design question that must be
answered**, not a threshold that fails a build. Ask what the clusters are. If the
answer is "these ten things are genuinely one thing," say so and move on. If the
answer is a list of six unrelated responsibilities, that is six types.

The failure mode this catches is not the type that starts with 60 fields. It is
the type that reaches 60 one field at a time, where no single addition was worth
objecting to.

### 3.3 One reason to change

The unit of a file is a **responsibility**, not a size budget. Three 100-line
files that must be read together to understand one behaviour are worse than one
300-line file. Split along the seams that already exist — the places where one
part could change without the others needing to know.

When no seam exists, that is a finding. Report it rather than inventing one:
extracting arbitrary chunks to satisfy a line count produces files that are
smaller and less comprehensible, which is the opposite of the goal.

### 3.4 State That Outlives the Request

**New shared state in a long-lived process is a decision, not an implementation
detail.** A static map, an in-memory cache, a lock, a timer, a background task:
each is invisible in the diff's line count and visible in every incident
afterwards. The change request names it and answers two questions: who else reads or writes
it, and what happens when two requests, or two processes, touch it at once?

For example, if a database service shares a transaction across requests,
one caller's rollback can undo another caller's writes. See
`LIVE-E2E-VERIFICATION.md` §6.2 for the concurrency constraint and §6.3
for the lock each caller must take when using that design.

In a multi-tenant service the first question becomes *whose data is in it*, and
a cache that is not keyed by tenant is a cross-tenant leak waiting for a
request.

### 3.5 One Rule, One Place

**Look before you write it.** A helper re-invented beside the existing one is
two answers to one question, and they will disagree the first time either
changes. The same holds for a business rule pasted into two handlers: both
copies are right on the day they merge and only one is right after the next
fix. `SPEC-FORMATTING.md` §5.3 Mermaid for Repo Architecture Diagrams makes
this argument for diagrams — a copy is a second thing to keep true — and it
holds for code without amendment. Where the rule's one place should be is
§3.3's question: the unit whose responsibility it is.

An abstraction, a configuration option, an extension point: each needs a
caller in this diff. One written for a caller that might exist later is weight
the next reader carries for nothing.

### 3.6 Names and Why-Comments

**A unit's name says what it does.** A name that implies a different subject
from the one the body acts on is a defect, because the reader trusts the name
before reading the body.

A comment that says *why* — the constraint, the measured failure, the reason
the obvious version is wrong — is the one kind of comment worth its lines
under §2.1. A comment that restates what the code does is the kind to cut.

---

## 4. Failure Design

### 4.1 Core principle

**An error is a report. Its job is to name what failed, specifically enough that
the reader knows where to look.**

Generic errors destroy locality exactly as oversized units do. `throw new
Error("failed")`, `catch (e)`, `Result<T, String>`, a bare `except:` — each
converts a specific, known failure into an unspecific one, at the one moment the
program knew the most about what went wrong.

### 4.2 Rules

1. **One variant per distinct failure mode.** If two failures need different
   responses from the caller, they are different types. If the caller can only
   log it, that is a sign the error is being raised at the wrong level.
2. **Name what was expected and what was seen.** "Parse error" is a category.
   "expected `Gt`, found `Lt` at line 812" is a location.
3. **Never swallow.** An empty catch, a discarded `Result`, an `unwrap_or_default`
   over a real failure — these convert a loud failure into a silent wrong answer,
   which a priority rule that ranks correctness first treats as strictly worse.
4. **Preserve the cause.** Wrapping is fine; stringifying and re-throwing is not,
   because it discards the chain that says where it started.
5. **Never report success for work not done.** A function that returns 0 or `Ok`
   while enforcing nothing is the worst failure in this catalogue — it is
   hard to detect from the return value alone. Verify that an operation
   which should be blocked actually fails after a restriction is enabled.
6. **A downgrade is a decision, not a default.** Turning a missing dependency
   into a warning and continuing is sometimes right and must be deliberate.
   For example, a build may continue after an optional dependency is
   missing. If the dependency is required, stop before emitting a package
   with unresolved imports.
7. **A handled failure must still be seen.** Skipping, retrying or falling back
   is rule 6's decision, and the decision is only half made until it is
   visible. Log each instance once, with the identifiers that locate it
   (request, entity, and data scope where one exists), and keep a count that
   someone reads: a metric or alert in a service, a line in the summary output
   or a non-zero exit code in a CLI or compiler. A skip that is logged with
   nothing counting the skips is seen only by someone who goes looking.
   For the build in rule 6, include the number of skipped dependencies
   in the build summary so a recurring warning stays visible.

### 4.3 The worked example

A command-line tool can distinguish causes that need different remedies.

    0  completed
    1  input could not be read
    2  input failed validation
    3  retry limit reached
    4  repeated operation without progress

A caller can correct the input path, fix an invalid record or investigate
a loop. Raising a retry limit might help a temporary failure. It cannot
fix an operation that keeps repeating without making progress.

---

## 5. Applying This While Building

Before writing:

- **Where does this go?** If the answer is a file already over the ceiling, §2.3
  applies — split first.
- **What is the failure mode?** Name the errors before writing the happy path.

While writing:

- A function crossing 80 lines is a prompt to ask what the sub-steps are, not a
  cue to keep going.
- A new field on a large type is a prompt to ask which cluster it belongs to.
- A new static, cache, lock, timer or background task is a prompt to answer
  §3.4 in the change-request description.

Before opening the change request:

- Every unit over a ceiling has a written justification (§2.2).
- No error was made less specific than the information available where it was
  raised.
- If a seam was looked for and not found, that is reported, not hidden.

---

## 5.5 Carve Out While Fixing

**When a defect is diagnosed inside an oversized unit, extract that unit and fix it in the
same change.** Do not file the extraction as separate later work.

**And when a change would add lines to an oversized unit, extract first and add second**
(§2.3). Those are the two triggers. Together they mean an over-ceiling unit only ever gets
smaller, whatever brought you to it. Neither is a licence to restructure a file you are
merely passing through.

This is the default way to restructure. It is cheaper than a dedicated decomposition
pass and it produces something a pure move cannot.

### Why

**The understanding is already loaded.** Diagnosing a defect means reading the region until
you know where the boundary is. That is the cheapest moment to draw it, and a separate
extraction later pays to reload the same understanding.

**It makes the fix testable.** A branch buried in a large function may
be reachable only through a long sequence of setup steps. Extracting the
decision lets a unit test supply its inputs directly.

**It reaches paths the existing suite misses.** For example, a parser's
sample files may all contain valid records. Extract the record handler
and give it a truncated record to exercise the error path. Keep the
end-to-end checks for the paths they already cover.

**It avoids touching a high-churn file twice**, which is where conflicts come from.

### The discipline: two commits, not one

    commit 1   the extraction — byte-identical, no behaviour change
    commit 2   the fix — with its test

The change request then has both properties. The move is verifiable by `diff`; the fix is
isolated and carries a real oracle. If the fix is wrong it reverts without losing the
extraction. If the extraction is wrong it bisects to one commit.

### Why the byte-identical rule is not being weakened

A move needs an **oracle**. Byte-identical is the oracle you use when you have nothing
better — it is what a pure decomposition pass has, because "behaviour is unchanged" is its
entire claim and `diff` is the only way to check it.

A defect fix has a **better** oracle: a test that proves the new behaviour, plus a suite that
stays green. Combining the two does not lower the standard; separating the commits keeps the
weaker oracle available for the half that still needs it.

### Two conditions

**The extraction must be diagnosis-driven — which constrains WHICH unit you carve, not
WHETHER you carve.** The unit you extract is the unit the defect lives in, discovered by
reading, rather than whichever oversized thing you happened to scroll past. If the defect is
a one-line error in a well-sized function, there is nothing to carve and this section does
not apply. Opportunistic extraction while you happen to be in a file is scope creep.

**This condition has been read as an exemption, and it is not one.** §2.3 is unconditional
and older: anything that ADDS to an over-ceiling unit splits first, feature or fix. This
section governs the narrower case where a defect is diagnosed inside such a unit, and what it
adds is the requirement that the carve and the fix land *together*. Between the two sections
there is no change that may grow an over-ceiling unit — only changes that must carve for
different reasons.

**State the largest file and function the change produces.** A smaller
replacement can still exceed the ceiling. Report its size and apply the
same rule to it before declaring the split complete.

### When it collapses into one commit

Sometimes the structure **is** the defect — a guard-and-return chain where "fall through" has
no value, a function whose control flow cannot be reasoned about because of its shape. There
the extraction and the fix are the same act and no byte-identical commit exists.

That is legitimate. **Say so explicitly in the change**, because the test then carries the
entire weight of the claim and a reader must know that.

---

## 6. Enforcement

A document nobody is stopped by is an aspiration. These constraints are carried
by four mechanisms, deliberately overlapping, because each catches what the
others miss:

| Mechanism | Catches | Timing |
|---|---|---|
| This document, distributed to every repo | the principle, and the reasoning | when a session reads the repo's docs |
| The agent instructions file in each repo | the numbers, in the thing read first | at the start of every task |
| A pre-commit check | a staged change crossing or growing past a ceiling | before the commit exists |
| A CI ratchet against a per-repo baseline | the over-ceiling SET, and each member's size | in CI |

> **Enforcement (optional).** Which agent instructions file, pre-commit check and CI
> gate a project uses is named in its adoption profile ([ADOPTING.md](./ADOPTING.md)).

The gate is **advisory before it is failing**. A gate that is red from its first
day on defects nobody can fix that day teaches everyone to ignore it, and a
disregarded gate is worse than none. Introduce it reporting, fix the tree to the
point where the ceiling is reachable, then make it fail.

Per MEASUREMENT-INTEGRITY §2.1, each mechanism must be **shown to fail** before
it is trusted: commit an oversized file deliberately and confirm it is stopped.

### When two checks leave a gap

Suppose a project permits an existing file above its 300-line ceiling
to stay at its current size. The next change grows `src/report.rs` from
340 to 360 lines.

- **CI compares only paths.** The file was already on the list, so CI passes.
- **The local hook compares sizes.** It reports the extra 20 lines but
  permits the commit.

Both checks run, yet neither enforces the growth rule in §2.3.

**The remedy is that the gate carries the ratchet itself.** A baseline entry becomes a
path *and* its line count, and a listed file exceeding its recorded count is a finding —
as is a listed file that has shrunk without its count being ratcheted down, because a
baseline that overstates a file is a ceiling that has quietly risen. The gate is the
only mechanism a session cannot bypass, cannot fail to install, and cannot run against
its own working tree. The hook stays as the fast local warning, which is what a hook is
good at and all it should ever have been trusted for.

**"Advisory before failing" is a sequence, not a resting state.** A mechanism left
advisory after the tree is reachable is not a gate; it is a log. When a mechanism is
introduced advisory, the change that introduces it names the condition under which it
starts failing, and that condition is a work item.

---

## 7. Relationship To The Rest Of The Kit

| Document | Its question |
|---|---|
| `SPEC-DRIVEN-DEVELOPMENT.md` | what are we building? |
| `AGENT-TDD.md` | what should it assert? |
| `LIVE-E2E-VERIFICATION.md` | where does it run? |
| `MEASUREMENT-INTEGRITY.md` | can the check fail? |
| `CODE-REVIEW.md` | is this diff correct, on every category of its Review Map? |
| `SECURITY.md` | what can go wrong on purpose, and what stops it? |
| `QUALITY-ATTRIBUTES.md` | which bounds, invariants and standards must hold? |
| **Architectural Constraints** | **will this still be workable in a year?** |

`CODE-REVIEW.md` is the closest neighbour and the distinction matters: review
asks whether **this change** is correct. This document asks whether the shape the
change leaves behind is one the next person can work in. A diff can be correct
in every behaviour and still add 400 lines to a file that should have been
split first.

The two meet in `CODE-REVIEW.md` §6 The Review Map, which is why that diff does
not pass it. Its Maintainability row scores §2, §3.1–§3.3 and §3.6 here for one
diff, its Design and placement row §3.3 and §3.4, its Simplicity and Reuse rows
§3.5, and its Observability row §4.2. This document owns the rules; the map
scores how one change measured up to them, and does not restate them.

---

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-09-17 | Adopted into the canonical set. |
| 1.0.0 | 2026-09-18 – 2026-09-19 | Amended without a version bump. Added §5.5 on extraction during fixes. Clarified how §2.3 distinguishes extraction costs from growth and when §2.4 allows reconsidering a ceiling. |
| 1.1.0 | 2026-10-08 | Aligned with the Review Map in CODE-REVIEW.md §6: §3.4 State That Outlives the Request, §3.5 One Rule, One Place, §3.6 Names and Why-Comments, §4.2 rule 7 A handled failure must still be seen, and the §7 paragraph on how the map scores this document's rules. |
| 1.1.1 | 2026-10-08 | Added the License and Revision History sections, backfilled from git history, and the missing separator before §6. |
| 2.0.0 | 2026-12-13 | Public edition: names no organization, platform or product as a requirement; tool bindings move to the project's adoption profile (ADOPTING.md). Incidents name no repository or script; §6 names each mechanism by what it catches. |
| 2.1.0 | 2026-12-13 | §2.1: two structural ceilings per function, nesting depth 4 and 10 decision points, introduced advisory, with the condition for them to start failing; "complexity" here means structural complexity, and algorithmic complexity belongs to `QUALITY-ATTRIBUTES.md` §4. §7 rows for `SECURITY.md` and `QUALITY-ATTRIBUTES.md`. |
| 2.1.1 | 2026-12-13 | The Complexity count slot is named; "PR", "pull request" and "ticket" become "change request" and "work item"; "this canon" and the §7 heading say "kit". |
| 2.1.2 | 2026-12-13 | Align the quality cross-reference with the three forms of target. |
| 2.1.3 | 2026-12-15 | Labelled the changes in §2.3 without exposing commit identifiers. |
| 2.1.4 | 2026-12-21 | Generalise growth, extraction and error handling examples. Keep the split-first rule and the fortnightly threshold for missed baseline edits. Generalised earlier history wording without changing any rule. |
