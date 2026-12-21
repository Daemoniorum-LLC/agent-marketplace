# The review map

Ten categories. Each score says **how closely the next human has to read that
part of the diff**: 5, they can skim it; 1, they should spend their time here.

## Touched first, then scored

Mark each category touched or not touched before scoring it.

- **Not touched** gets no score, and one line saying why the diff cannot reach
  it ("no input, authorisation or data path changed"). It is never written as 5:
  a small diff would otherwise collect free 5s and look better reviewed than a
  large careful one.
- Correctness, Tests, Conventions and Maintainability are touched by any diff
  that changes executable code or a script. Only a behaviour-free diff (docs,
  comments, formatting) may mark them not touched, and must say so.
- The call can be wrong. One added log line touches Security if it can carry a
  secret or personal data.

## Scores

| Score | Meaning |
|---|---|
| 5 | nothing open; a reader can skim it |
| 4 | nothing open; a reader can confirm it after one look |
| 3 | correct, but a reader must read it to confirm that, or one minor finding is open |
| 2 | a finding of the category's "bad" kind is open, with a mitigation |
| 1 | such a finding with no mitigation, or any finding on an authorisation or data-access path |

The score describes the diff as it stands at the time of the record.

## The categories, in record order

| # | Category | Good | Bad |
|---|---|---|---|
| 1 | Correctness | the behaviour that changed is the behaviour asked for; every edge the change reaches is handled | wrong on an edge the change reaches; behaviour changed that nobody asked for |
| 2 | Design and placement | each piece lives in the layer that owns its concern; state lives as long, and is visible to as many callers, as it should | logic in the wrong layer; state that outlives its request, or that leaks to callers who should not see it |
| 3 | Simplicity | the smallest change that does the job | an abstraction with one caller; an option nobody asked for; a framework where a function would do |
| 4 | Reuse | existing code used; each rule written once | a second copy of logic that already exists, so two places must now be kept in step |
| 5 | Conventions | reads like the code around it; docs and diagrams still describe the code | a new local dialect; a pattern the repo moved away from; a diagram or doc left stale by a structural change |
| 6 | Tests | every changed behaviour has a test that goes red when that behaviour is removed | the point of the change has no test that can fail; tests that check a mock or a string instead of behaviour (see `tests.md`) |
| 7 | Performance | no cost that grows with input the change does not bound | a query or remote call inside a loop over unbounded input; an unlimited list; a whole dataset loaded to filter in memory |
| 8 | Security | checked where the data lives, bounded at the trust boundary, scoped to the caller | a check that fails open; authorisation only in the UI; unbounded input; a secret or personal data in a log |
| 9 | Observability | a failure the code handles still leaves a trace someone will see | a catch that recovers silently; a fallback nobody can tell was taken |
| 10 | Maintainability | every unit within the repo's size ceilings, each with one reason to change | a unit grown past its ceiling without a stated reason; more added to a unit already over it |

Where the repo states its own rule for a category (a size ceiling, a layering
rule, a banned pattern), score against the repo's rule.

## The headline

The record leads with the **lowest-scoring touched category**. Nine 5s and a
Security 1 is a Security 1.

Any category at 1 or 2 needs one sentence arguing why it is acceptable to ship,
written so a reviewer can disagree with it. "Low risk" and "will follow up" are
not arguments. A finding in a category scored 3 is still fixed if it is
blocking.

Never average the scores or turn them into a grade. An average hides the 1 the
next reader needed to see, and scores are judgments that move a point between
two readings of the same diff.

## Could not verify

Required, never omitted. "none" only when true. Each entry names what was not
checked and why: "integration tests not run: they need a live queue", not "some
tests skipped". A suite not run, a boundary only mocked, a migration never run
on real data, a behaviour claimed working with no test ever seen failing — each
goes here.

An empty list on a large diff is a reason to look again, not a clean bill.
