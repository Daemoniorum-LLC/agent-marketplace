# Live E2E Verification

**Version:** 2.3.2
**Status:** Public Domain
**Authors:** Claude (Sonnet 5) + Human
**Date:** 2026-12-21
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

Live E2E Verification is the practice of proving an implementation works
against services that are actually running — a real dev server, a real
database, a real external dependency — not a CI-safe substitute. It
answers a question orthogonal to Agent-TDD's test categories (AGENT-TDD.md
§3.1-3.5): not "what should this test assert," but "where does it run, and
how is the proof of running it preserved." A test suite can be exhaustive
by Agent-TDD's standard and still never have touched a real running
system.

---

## 1. Philosophy

### 1.1 Core Principle

**Green tests prove the code is internally consistent. They don't prove
it works.**

In the “Resumable import” example in `PROJECT-COORDINATION.md` §3.3,
the tests ran an uninterrupted import. To verify recovery, interrupt a
write, restart the importer and check that every input record appears
exactly once in storage. Sign-off S3 in `LIFECYCLE.md` — before a phase
that changes a user interface is done, the human lead approves evidence
from the real, running interface — is the same principle already in force
for one specific case (the UI): green tests do not mean the screen renders.
This doc generalizes it: any change whose real behavior depends on a
running service deserves the same treatment, not just UI work.

### 1.2 Why This Isn't Covered by Integration Tests

Integration tests can use doubles at service boundaries. Live checks exercise
the real implementation behind that boundary. An isolated CI environment qualifies
when it runs the real dependencies with safe test data. Select the environment
based on what the test must demonstrate.

**Whether it applies.** Live verification is an optional practice a project
switches on in its adoption profile (`ADOPTING.md` §2, "Optional
practices"). Once it is on, the rules below are requirements, not
suggestions. With suites off, apply LIFECYCLE.md §1.3 including S3 for UI changes.

---

## 2. What Qualifies

A live e2e test exercises the actual implementation against services that
are running locally, in a shared test environment or in an isolated CI job.
Use the actual services and record their configuration. If
the test would still pass with the real service turned off, it isn't one.

Common shapes: hitting a real locally-running API server with real HTTP
requests; driving a real browser against a real locally-served UI;
querying a real (not in-memory) database with real, running-system state;
exercising a real integration with an external provider using real
credentials.

## 3. Reusable suites

Safe reusable suites may be version-controlled. Review scripts and fixtures for
private data, use synthetic inputs and resolve credentials from a secret store at
runtime. Otherwise use a restricted shared store or work-item attachment with
access for authorized reviewers. A solo project may keep a local copy. Record
any reproducibility gap if another reviewer cannot access it.

## 4. Evidence home

Link the suite revision, build revision, environment, dependencies, setup, reset
procedure and rerun command in the evidence home (`ADOPTING.md` §2, "Evidence
home"). Keep one set of evidence records per keyed work item or per keyless phase,
wherever stored. Update in place across pushes and leave earlier keyless phases intact.

**Prepare safe evidence first** (`SECURITY.md` §9). Use synthetic identities and data.
Suppress credentials and personal data at capture, including authorization headers, cookies,
query parameters, nested bodies, error messages and screenshots. Keep raw artifacts in a
restricted temporary directory outside version control. Never attach or commit them.
Build a sanitized copy from allowed fields only. Inspect samples, reports, attachments,
images and recordings before sharing. Preserve suite and case identifiers, counts,
nested verdicts and run identity. Use opaque case IDs that disclose no private values.
If safe filtering loses proof, rerun safely or record the gap. Report exposure immediately.

For example, omit the cookie and nested contact field, retain case A's response status
and failed assertion, and recapture the screen with fictional data. A cropped screenshot
that hides the required state cannot prove it.

Two parts, kept separate:

- **A runnable suite.** Store it as described in §3. Run it against the actual services.
  For example, with secret capture disabled, write the runner's output privately first.

  ```
  bru run -r --env <env> --format json --output <private-temp>/RUN-REPORT.json
  ```

  Put only the reviewed, sanitized run report in the evidence home.

  Use §5.1 to validate the report.
- **The evidence record, in the evidence home.** Its centre is a results
  doc at the evidence home's root, named `E2E-TEST-RESULTS.md`.
  Record what was run, against what real endpoint/port, and the actual
  per-case outcome with evidence — sanitized samples of the actual request and response,
  not just "✅ passed." Root placement is deliberate: it's the one artifact
  that must stay visible to any tool that lists the evidence home without
  descending into subdirectories, regardless of where the runnable suite
  itself lives.

### 4.1 Durable citations

Cite a repository path at a revision, a stable run link or an accessible attachment
with its work-item key. A bare local filename gives another reviewer no way to
retrieve the record. Verify access without sharing credentials. If evidence is
unavailable, disclose the gap and obtain any required proof before proceeding.

## 5. When It's Required

When the practice is enabled and the phase touches running services, verify before treating the phase as done — the same trigger point
`COMPLIANCE-AUDITS.md` already uses for its own audit — and before any
`git push` of that work. A compliance audit for a phase that touches a
running-service boundary should cite the work item's `E2E-TEST-RESULTS.md`
as part of its evidence (see COMPLIANCE-AUDITS.md §4.4).

> **Enforcement (optional).** A project can make this checked, not just
> requested: a push check that blocks `git push` until `E2E-TEST-RESULTS.md`
> (or a matching name) exists in the work item's evidence home, alongside a
> push check that blocks until the human lead has answered an open question.
> Like a merge check for acceptance-criteria coverage, this checks
> *coverage* — that the evidence exists — not correctness. It cannot verify
> the suite's claims are true, only that verification wasn't silently
> skipped. The requirement holds without the check.

### 5.1 A Runnable Suite Needs More Than Coverage

A reviewer should be able to run the suite. A directory check cannot
detect invalid syntax, an undefined variable or a request sent to the
wrong endpoint. Run the suite before sharing it.

The author must run the collection in the intended environment and
supply a report. Verify the report without executing the collection.
**Never have the server re-run the collection.** Replaying a request
that changes state can duplicate an action or fail because the earlier
run already applied it. The server may also lack the credentials or
local services the suite needs. Keep secrets out of the collection and
report. Record any limits on repeating the run.

For every live run used as evidence, record the suite revision or digest and the safe
run report (§4). All checks below apply equally to version-controlled, attached, externally stored and
local-only suites. Apply them before relying on a run, even if nothing is ever attached.
Verify the report belongs to that exact suite and run. Check freshness against every
suite file. Independently enumerate planned case IDs, including parameter rows, before
running. Record expected, discovered, executed, skipped and failed counts with their IDs.

A pass requires a nonempty plan, identical planned, discovered and executed IDs exactly
once each, zero skipped and zero failed. Reject duplicate or unexpected IDs, missing
results, malformed reports and failed runner exits. An explained skip remains unverified.
For a plan A and B, zero executed, A alone, A twice, A plus C or a skipped B cannot pass.
For a local-only run that discovers both but executes only A, report expected 2,
discovered 2, executed 1, skipped 0 and failed 0 if B vanished without a skip.
Reject it because B is missing. A and B each passing once with all nested checks
successful can pass. Still record the re-run limitation under §4.

Inspect the individual requests, assertions and tests. A request can
report `status: "pass"` because it completed even when a nested assertion
reports `status: "fail"`. Require success at every level. Include a failing
assertion in a control run to prove the report checker catches it
(`MEASUREMENT-INTEGRITY.md` §2.1).

> **Enforcement (optional).** A project can check the run report before
> a suite is attached to a work item: the check refuses unless the report
> satisfies all identity, freshness, coverage and verdict checks above. It never re-executes the collection — it trusts the
> agent's own report. It adds to the project's other checks and replaces
> none of them. It adds no approval: the only sign-off for a live run is
> S3, when the phase changes a user interface (`LIFECYCLE.md` §3). The
> rule holds without the check.

## 6. Seeding and Resetting Test Data Safely

### 6.1 When This Applies

Most live e2e runs need nothing here — they read existing state, or the
state they write is idempotent and harmless to leave behind. This section
is for the narrower, riskier case: an e2e run whose test data touches
real, non-idempotent state in a shared dev database, where a failed run
or a careless re-run leaves residue for the next session to trip over.

For example, a setup step might insert a fixture into a table with no
uniqueness constraint. If the run stops before cleanup, the next run can
insert a duplicate. A request expecting a single match then fails even
when the service works correctly. Arrange cleanup before inserting any
rows. If you find existing duplicates, stop and get explicit approval
before repairing shared data.

If your e2e test only reads, or only writes state you're already
comfortable leaving in place, skip this section — it is not a blanket
requirement on every e2e run.

### 6.2 The Concurrency Constraint This Works Around

The recipe needs a way to mark the database's state and later return to
it: a **savepoint** (a named point inside a transaction, rolled back to on
demand) or a **snapshot** (a copy of the database restored afterwards).
Many database tools expose one or the other over a scriptable interface.
The project's adoption profile names the one it uses ("Seed-and-reset
mechanism", `ADOPTING.md` §2).

Check whether callers share a connection or transaction. A savepoint
belongs to its transaction. If two runs use the same transaction, rolling
back to an earlier savepoint can erase the other run's writes. A snapshot
restore can affect every caller using that database. Use a lock shared by
all participating runs and hold it from before setup through cleanup.
If unrelated writers cannot respect that lock, use an isolated database.

This is the design hazard `ARCHITECTURAL-CONSTRAINTS.md` §3.4 State That
Outlives the Request names.

### 6.3 The Recipe

Serialize with a **blocking** lock — wait your turn and then proceed,
unlike a coalescing deploy that bows out when it loses the race. Keep the
lock file next to the thing it guards (for example in the database tool's
own configuration directory), namespaced away from any other lock on the
machine.

```
recipe seed_and_verify(work_item):
    // If the database service isn't up, this convention doesn't apply.
    // Don't start it yourself as a side effect of an unrelated work item.
    if not check(service.health()):
        fail "database service is not running - skipping seed recipe"

    // Blocking: wait for any other seed/reset cycle to finish, then take it.
    lock = acquire_blocking(LOCK_FILE)       // released when the process exits

    // Every call below treats an error response as a failure, never as
    // a result. A missing or empty id stops the run before anything is seeded.
    mark = check(service.savepoint(name = work_item + "-e2e"))
    if mark.id is missing or empty:
        fail "savepoint returned no id - refusing to seed"

    // Guaranteed cleanup - pass or fail, this always runs.
    // Rollback is not a happy-path-only step.
    on_exit:
        if not check(service.rollback(mark.id)):
            report "ROLLBACK FAILED for " + mark.id + " - the shared database is dirty, roll it back by hand"
            fail                              // a dirty shared DB must never look like a clean run

    // Seed this work item's own test-specific data through the same savepoint.
    // The recipe provides no generic fixtures: write the setup your test needs.
    check(service.execute(setup_statements, savepoint = mark.id))

    // Run the actual e2e test (whatever suite §4 has this work item using).
    run_suite()

    // No explicit rollback here: on_exit fires on a normal exit, an early
    // exit, or a failed test step, and rolls back every time.
```

With a shell script, `exec 9>"$LOCK_FILE"; flock 9` (blocking, without
`-n`) is one way to take the lock, and a `trap '...' EXIT` is one way to
write `on_exit`.

**Every call must fail loudly.** `check(...)` above means: an error
response is a failure that stops the run. Most HTTP clients exit 0 on an
HTTP 4xx or 5xx unless told otherwise (`curl` needs `-f`), and a script's
"stop on error" setting never sees a failure that exited 0 — so the
promise in the closing comment would be false: a failed savepoint would
hand back the string `null` as its id, a failed seed would read as
success, and a failed rollback would vanish into a discarded output stream.
That is the failure MEASUREMENT-INTEGRITY.md §1.1 Core Principle names: a
check that fails silently is indistinguishable from one that passed. When
you discard a call's output, discard only its success body; its errors must
still reach the log.

**Never commit the savepoint as cleanup.** If the mechanism also offers a
"release" or "commit" that keeps the savepoint's changes permanently, it is
deliberately not part of this recipe — it is the opposite of what a
disposable e2e seed wants. Reach for it explicitly and separately, for the
rare case where a session genuinely wants to keep real state around, never
as a substitute for rollback here.

## 7. Tearing Down a Throwaway Instance Safely

### 7.1 The Rule

A live e2e verification often needs a scratch server instance to test
against — a throwaway backend on a spare port, a throwaway front-end dev
server — separate from the real, already-running instance you don't want to
disturb. Spinning one up is easy; tearing it down safely is the part with a
sharp edge.

**Never tear down a throwaway instance with a name/command-string match —
`pkill -f "<command>"`, `killall <name>`, or similar.** That pattern kills
every process running that exact command line, and a throwaway instance
almost always runs the *identical* invocation as the real one from a
different directory or port. It cannot tell "the process I just started"
from "any other process that happens to share its command line" —
including the real, primary instance.

**Always kill by the specific port/PID you started it on instead.** Resolve
the process actually listening on that port (for example
`lsof -ti tcp:<port> -sTCP:LISTEN`) and kill only it. A throwaway instance
and the primary are always on different ports by construction, so a
port-scoped kill can never hit the wrong one — unlike a command-string
match, which can't distinguish them at all. A small kill-by-port helper
that does exactly this, and also refuses the primary's port outright as a
second line of defense (see §7.3), makes the safe way the easy way.

### 7.2 Why a command name is ambiguous

Suppose a test starts a second instance of a service from a temporary
directory. The primary service uses the same startup command. A cleanup
step that matches the command line could stop both instances, even if
they listen on different ports.

Record the test process and port at startup. Before stopping it, confirm
that the listener still belongs to that process. If the identity has
changed or cannot be verified, stop cleanup and report the uncertainty.

### 7.3 Why Not Also a PID File for the Primary?

A file recording the primary process ID must be refreshed whenever the
service restarts. A stale ID can even refer to a different process.
Protect the primary port directly instead. Read it from the same
configuration the service uses and refuse to stop a listener on it.
Apply the same rule to reserved ports for parallel environments.
Keep the identity check for the test instance in §7.2.

---

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-07-31 | Initial release. Required a runnable live suite and a results document. |
| 1.1.0 | 2026-08-03 | Added §6 on seeding and resetting test data using savepoints and a lock to serialise access to a shared connection. |
| 1.2.0 | 2026-08-03 | Added §5.1. The author runs the suite. The check verifies the report before attachment. The server must never re-run the collection. |
| 1.3.0 | 2026-08-07 | Added §4.1 on citing local evidence outside its work item. The commit and push checks cover code changes. Reviewers must check change descriptions separately. |
| 1.4.0 | 2026-08-08 | Added §7 on identifying a test instance by its listening port before teardown. Matching a command name can stop the wrong service. |
| 1.5.0 | 2026-10-08 | Aligned the header with the revision history. Updated §6.3 to fail on HTTP errors, missing savepoint IDs and rollback failures. Linked the guidance on measurement integrity and shared state. |
| 2.0.0 | 2026-12-13 | Public edition: names no organization, platform or product as a requirement; tool bindings move to the project's adoption profile (ADOPTING.md). Evidence home from the profile; the API client is one example among several; checks become optional Enforcement notes; §6 is a generic seed-and-reset recipe in pseudocode; §7's kill-by-port helper is described by behaviour; S3 in LIFECYCLE.md replaces the instructions-file screenshot rule. |
| 2.1.0 | 2026-12-13 | §3 to §5: the live suite is not committed, and its evidence record (results doc, run report) is kept in the evidence home; the suite is attached to the work item, or kept in an evidence home outside the repository, so whoever picks the work up can re-run it, and a suite left on one machine is listed under Could not verify; the Enforcement note adds no human approval beyond S3; the audit reference is §4.4; the Seed-and-reset mechanism slot is named. |
| 2.2.0 | 2026-12-13 | Sanitize evidence, reconcile case identities and counts, and handle keyless runs. |
| 2.2.1 | 2026-12-13 | Apply the proof rules regardless of storage and keep separate keyless phases. |
| 2.3.0 | 2026-12-15 | Permit safe versioned suites and shared evidence. Clarify minimum checks. |
| 2.3.1 | 2026-12-15 | Remove an obsolete reference in the evidence instructions. |
| 2.3.2 | 2026-12-21 | Use the resumable import example and generalise cleanup and process checks. Require the author to run the suite and reject server replays. Generalised earlier history wording without changing any rule. |
