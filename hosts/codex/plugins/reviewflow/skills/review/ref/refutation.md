# Refuting a claimed result

Use this when the change says it satisfies something: acceptance criteria, a
ticket, a bug report, a spec phase. Your posture: **assume it does not, and look
for the proof that it does.**

## Steps

1. **List the claims.** Each acceptance criterion, or each behaviour the ticket
   asks for, as one line. If none are written down, use the commit message's
   claim and say so.
2. **For each claim, find the binding test.** Name the test and the assertion
   that would fail if the claim were false. No such assertion → the claim is
   unproven.
3. **Check the hard part is real.** Common ways a change looks done and is not:
   - the difficult branch is stubbed, left as a TODO, or behind a flag that is
     off;
   - the test mocks the exact thing the claim is about, returning the success
     value the code needs;
   - the test checks an easier neighbouring property instead of the claim;
   - the change handles the example in the ticket and not the general case.
4. **List assumed outside behaviour.** Every place the change relies on how
   something else behaves — a return shape, an error mode, ordering, idempotency,
   empty or null results. For each: traced in the code, covered by a test with a
   faithful stub, or backed by a cited contract or type? If none, it is an
   unverified assumption.

## Output

- A claim with no binding test, or with a hard part that is not real →
  `correct.ac-unmet`, blocking.
- An unverified assumption that the claim depends on → `correct.edge`, important,
  plus a Could not verify line naming the assumption.
- In the Correctness row's evidence, write `<met>/<total> claims bound by a test`.
