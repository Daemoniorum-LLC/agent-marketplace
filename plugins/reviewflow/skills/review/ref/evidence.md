# What counts as evidence

A finding stands or falls on code you read. Everything else only tells you
where to look.

## Pointers, not proof

These can send you to a file or a line. They can never decide a finding, lower
its severity, or close it:

- a commit message, a PR/MR description, a code comment;
- an author's reply ("fixed in abc123", "all 455 tests pass");
- another reviewer's or tool's earlier finding;
- a summary, README or registry that describes code instead of being it.

The more confident and specific the claim, the more it pulls; read the code
first, then the claim. If the code does not show it, the finding stays open,
and you say what you could not confirm.

## Before a finding stays

Check each one. Drop it if any check fails.

1. **New.** The diff added the line, or made an old line reachable in a new way.
   The same pattern already in the untouched code is an Observation, not a
   finding — unless the repo states a rule it breaks.
2. **Read, not assumed.** Before "this can be null", find where the value comes
   from. Before "this is unhandled", read the callee: it may handle it. Before
   "nothing tests this", search the tests by name and by behaviour.
3. **Different from its neighbours.** Code that follows the surrounding pattern
   is not a finding for following it. Code that departs from it is.
4. **Across a boundary, checked on the other side.** A claim about another
   module, repo or service ("the caller already validates", "the server returns
   404 here") is verified by reading that side at its current version, not by
   trusting this side's description of it.
5. **Worth fixing.** A careful senior reviewer would want it changed. A
   preference is not a finding.
6. **Severity matches.** Blocking only for the cases `finding.md` lists.

## Static reading has limits

Some defects cannot be confirmed by reading code, including your own reading
of your own code: races and ordering bugs, resource leaks and teardown order,
state-machine transitions across reconnect or failover. For these a finding
may be reported from reading, but "looks correct" is never a pass: put "needs a
runtime test" under Could not verify unless a test that exercises the ordering
exists and was seen failing.

## Subagent output

A finding returned by a lens or helper agent is a lead. Re-read its location
yourself before it goes in the record. If you cannot re-read it, it goes under
Could not verify as "(from <agent>, not re-checked)".
