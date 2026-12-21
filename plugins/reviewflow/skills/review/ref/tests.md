# Reviewing tests

A test earns its place by being able to fail. The question for every test in
the diff, and for every behaviour the diff changes:

> If the behaviour this test is named for were deleted, would this test go red?

If you cannot answer yes from the code, the test does not cover that behaviour,
whatever its name says.

## The deletion probe

Use it to decide, not to guess.

1. Find the line or branch that implements the behaviour.
2. Imagine deleting it, or returning the empty/default value instead. Prefer
   deletion to negating a condition: a negated condition also breaks the happy
   path, so some other test goes red and proves nothing about this one.
3. Trace whether the named test's assertion would now fail.

If you can run the suite cheaply and the user allows it, run the probe for real
on the blocking cases: delete, run the one test, restore, run again. Report the
command and both results. If you only traced it, say "traced, not run" in the
finding's evidence.

## What to flag (rule keys from `finding.md`)

| Key | Looks like |
|---|---|
| `tests.missing` | a new branch, guard or error path with no test reaching it; a bug fix with no test that reproduces the bug |
| `tests.vacuous` | the test passes with the behaviour removed — wrong input, a path that never reaches the code, an assertion on something unrelated |
| `tests.tautology` | the expected value is computed by the code under test, or is the value the test itself just stored |
| `tests.mock-only` | the only assertion is that a double was called (with some arguments); nothing checks the outcome |
| `tests.swallow` | a try/catch, `.catch`, or "expect not to throw" wrapper that turns the failure into a pass |
| `tests.weak-assert` | `toBeDefined`, `not null`, truthiness, `length > 0`, `<= N` where the bug produces a value that also satisfies it (zero satisfies `<= 1`) |
| `tests.fake-stub` | a stub returns exactly the happy value the code needs, or differs from the real dependency in the error, ordering or empty case the change depends on |

Also check the test sits at the right place: a regression test must exercise
the path where the bug actually lived, not a neighbouring unit that was easier
to reach.

## What counts as covered

- An assertion on a concrete expected value, derived independently of the code.
- Each edge the change reaches: zero, one, many; the limit and one past it;
  empty and malformed input; the failure path; ordering where order matters;
  concurrent access where state is shared. Mark each tested, or not applicable
  with a reason.
- A test that would fail on the deletion probe.

A green suite is not evidence by itself. If no test in the diff was ever seen
failing, put that under Could not verify.
