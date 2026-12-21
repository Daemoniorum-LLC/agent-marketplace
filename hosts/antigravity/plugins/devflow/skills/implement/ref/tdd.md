# Test first

## The cycle, per behaviour

1. **Red.** Write the test for one behaviour. Run only that test, with the repo's
   own single-test command. It must fail **on its assertion**, for the reason the
   behaviour is missing. A compile error or missing symbol is not red; fix the
   scaffolding and run it again. Record the command and the failure line.
2. **Green.** Write the least code that makes it pass. Run the same command.
   Record the pass.
3. **Tidy.** Clean up the code and the test with both still green.

A test that passes the first time it runs has proven nothing. Break the
behaviour on purpose (delete the line that implements it, or return the
empty or default value), see the test fail, and restore it. Prefer deletion to
negating a condition: a negated condition also breaks the cases that should
pass, so some other test goes red and proves nothing about this one.

## Bug fixes

The red test **reproduces the reported defect**, at the place the defect lives,
not in a neighbouring unit that was easier to reach. If the proof form from
`../triage/ref/proof.md` is not `automated test`, run that observation instead,
before and after, and record both.

## What a good test looks like

- It asserts an exact expected value, derived independently of the code under test.
- It checks the outcome, not which internal calls were made.
- It doubles only the slow or external edges (network, clock, filesystem when
  needed), and those doubles behave like the real thing in the cases that matter:
  errors, empty results, ordering.
- It covers each edge the change reaches: none, one, many; the limit and one past
  it; bad input; the failure path; concurrent use if state is shared.
- It reads as a description of the behaviour; some repetition is fine.

## Before writing new code

In order: is it needed at all? Does the language's standard library do it? The
framework? A dependency already installed? Code already in this repo? Search
before writing. If something nearly fits, extend or parameterise it rather than
copying it.

## Never

- weaken or delete a test to make the change pass, or skip a test;
- lower a coverage or lint threshold, or add a lint or type suppression;
- report a test result you did not see in this session's own output.
