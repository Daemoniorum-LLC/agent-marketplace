# Findings

A finding is one defect at one place, backed by what you read. Lenses, the
main reviewer and any helper agent all emit the same shape, so merging is
mechanical.

## Shape

```
FINDING <id>
  severity: blocking | important | minor
  category: <review-map category>
  where: <path>:<line>[-<line>]
  what: <one sentence: what is wrong>
  why: <one sentence: what breaks, for whom>
  evidence: <what you read: path:line refs, a command and its output, a test name>
  fix: <one sentence, or "none obvious">
```

## Severity

| Severity | Use for |
|---|---|
| blocking | must be fixed before merge: wrong behaviour, data loss, a security hole, a silent failure, an acceptance criterion not met, a test that cannot fail guarding the change's main point, a rule the repo itself states as mandatory |
| important | real risk, not a merge blocker: a perf or reliability gap, missing observability, duplicated logic worth consolidating |
| minor | polish: naming, small idiom |

A finding with empty `evidence` is an inference. Mark it `(inference)` in `what`
and list it under Could not verify; it cannot be blocking.

## Stable ids

`id = <rule-key>@<path>:<first-line>`

Example: `tests.vacuous@src/retry.test.ts:41`.

Pick `rule-key` from the catalogue below. The same defect at the same place
gets the same id on every run, which is what lets a fix loop tell "new
problem" from "same problem". If no key fits, use `<category-slug>.other` and
say so; do not invent a key per run.

The line in the id is the **anchor line**, chosen by this table, never by
where your reading started:

| Defect is in… | Anchor line |
|---|---|
| a catch / except / error handler | the line with the `catch` / `except` / handler keyword |
| a test | the line that declares the test (`test(`, `it(`, `def test_`) |
| an assertion inside a test (`tests.weak-assert`) | the assertion line |
| a missing test (`tests.missing`) | the first line of the untested function or branch in the source file |
| a function as a whole (size, design, duplicate) | the line that declares the function |
| a condition or guard | the line holding the condition |
| anything else | the first changed line of the defect's span |

`where` may give a wider span; the id always uses the anchor.

Take the anchor's number from a numbered read of the file at HEAD (`grep -n`,
`nl -ba`, or a file read that shows line numbers). Never count lines from a
diff hunk: hunk offsets are easy to miscount by one, and an off-by-one id is a
different id.

## Rule-key catalogue

| Key | Defect |
|---|---|
| `correct.edge` | an edge case the change reaches is wrong or unhandled |
| `correct.unasked` | behaviour changed that the task did not ask for |
| `correct.ac-unmet` | an acceptance criterion is not actually satisfied |
| `design.layer` | logic in a layer that does not own the concern |
| `design.state` | state outlives its request or leaks to the wrong callers |
| `simple.speculative` | an abstraction, option or extension point nobody needs yet |
| `reuse.duplicate` | logic copied from, or equivalent to, existing code |
| `conv.dialect` | departs from the surrounding code's idiom or a repo rule |
| `conv.stale-doc` | a doc or diagram now describes something that is no longer true |
| `tests.missing` | a changed behaviour has no test |
| `tests.vacuous` | a test that would still pass if the behaviour were removed |
| `tests.tautology` | a test that asserts what it just set up |
| `tests.mock-only` | a test that checks a double was called, not an outcome |
| `tests.swallow` | a test that catches the failure it should surface |
| `tests.weak-assert` | an assertion too loose to catch the bug (existence, `<=`, truthiness) |
| `tests.fake-stub` | a stub that behaves unlike the real dependency in the way that matters |
| `perf.unbounded` | work grows with input nothing bounds |
| `perf.loop-io` | a query or remote call inside a loop |
| `sec.fail-open` | a check that passes when it cannot decide |
| `sec.authz` | missing or misplaced authorisation |
| `sec.input` | input not bounded or validated at the trust boundary |
| `sec.leak` | a secret or personal data reaches a log, error or response |
| `sec.inject` | untrusted text reaches a shell, query, eval or markup unescaped |
| `obs.swallowed` | a failure is caught and dropped, and execution simply continues; nothing is substituted |
| `obs.silent-fallback` | a failure is caught and a substitute value or path is used instead (a default, a cached copy, `true`/`false`), with nothing recording that it was |
| `maint.size` | a unit past the repo's size ceiling with no stated reason |
| `maint.grew` | more added to a unit already over its ceiling |

When two test keys fit one test, the more fundamental one wins and the other
is not filed separately:

- The test cannot fail on the behaviour it names, for any reason (wrong input,
  wrong path, an assertion anything satisfies) → `tests.vacuous`, anchored at
  the test declaration. Mention the weak assertion in `why`.
- `tests.weak-assert` is only for a test that does reach the behaviour, but
  whose assertion is too loose to catch one specific wrong value.

## Merging (pure: no edits, no posts)

1. Group by `id`. One finding per id.
2. Keep the highest severity. Union the evidence. Keep the clearest `what`.
3. A rule the repo states outranks a convention you inferred from neighbours:
   drop an inferred-convention finding that a stated rule contradicts.
4. Two different ids that describe the same root cause at different places
   stay separate, but name each other in `why`.
