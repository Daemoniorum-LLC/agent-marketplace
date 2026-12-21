# Agent-Optimized Test-Driven Development (Agent-TDD)

**Version:** 2.4.3
**Status:** Public Domain
**Authors:** Claude (Opus 4.5) + Human
**Date:** 2026-12-21
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

Agent-TDD is a test-driven development methodology designed for AI agents as primary practitioners, without compromise for human cognitive limitations. It integrates with Spec-Driven Development (SDD) and treats tests as executable specifications that embody understanding rather than checkbox compliance.

---

## 1. Philosophy

### 1.1 Core Principle

**Tests are crystallized understanding, not coverage theater.**

A test suite represents our formalized knowledge of how a system should behave. Each test is a precise statement: "Given these conditions, this invariant holds." When tests pass, they confirm our understanding is consistent with reality. When tests fail, they reveal gaps in understanding that must be addressed.

### 1.2 Tests as specifications

Choose tests that explain a contract, fail when it breaks and give useful feedback.
Balance speed with fidelity. Isolate boundaries deliberately and verify real integrations.

### 1.3 Agent capabilities

Agents can help generate cases, but context limits and blind spots require review.

**Strengths:**
- Trace related behavior within the available context
- Generate candidate test cases
- Reason about invariants and properties systematically
- Iterate red-green-refactor cycles rapidly
- Read and understand test suites as specifications
- Detect patterns across large test surfaces

**Constraints:**
- Context window limits (not attention span)
- Stochastic outputs require verification
- No persistent memory across sessions without artifacts
- Cannot run tests ourselves in many environments

### 1.4 Tests as Primary Artifacts

For agents, well-written tests are often more valuable than prose documentation:

```
Prose: "The function validates email addresses"
Test:  fn test_email_validation() {
         assert(validate("user@example.com") == true);
         assert(validate("invalid") == false);
         assert(validate("user@") == false);
         assert(validate("@domain") == false);
         assert(validate("") == false);
       }
```

The test specifies exactly what "validates" means. The prose requires interpretation.

---

## 2. The Agent-TDD Cycle

### 2.1 The Cycle

When a test reveals a gap, revisit the specification.

```
┌─────────────────────────────────────────────────────────────────────┐
│                                                                     │
│    ┌──────────┐    ┌──────────┐    ┌──────────┐    ┌──────────┐   │
│    │UNDERSTAND│───▶│ SPECIFY  │───▶│IMPLEMENT │───▶│  VERIFY  │   │
│    └──────────┘    └──────────┘    └──────────┘    └──────────┘   │
│          │               │               │               │         │
│          │               ▼               ▼               │         │
│          │         ┌──────────┐    ┌──────────┐         │         │
│          │         │   GAP    │    │ REFACTOR │         │         │
│          │         │DISCOVERED│    └──────────┘         │         │
│          │         └────┬─────┘                         │         │
│          │              │                               │         │
│          └──────────────┴───────────────────────────────┘         │
│                         ▼                                          │
│                  ┌──────────┐                                      │
│                  │UPDATE SDD│  (Integration with Spec-Driven Dev)  │
│                  └──────────┘                                      │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

1. **UNDERSTAND**: Read existing code, tests, and specs. Build mental model.
2. **SPECIFY**: Write tests that express required behavior (RED phase).
3. **IMPLEMENT**: Write minimal code to pass tests (GREEN phase).
4. **VERIFY**: Confirm tests pass. For Minor run the targeted checks and nearest unaffected case. For Standard and Critical run the full regression suite. Name each exclusion and reason under Could not verify. Missing required coverage blocks progression.
5. **REFACTOR**: Improve implementation while tests protect correctness.
6. **GAP DISCOVERED**: When any phase reveals spec inadequacy → UPDATE SDD.

### 2.2 When to Write Tests First

Write tests first when:
- Requirements are clear and stable
- You're implementing a well-understood pattern
- The spec explicitly defines behavior
- You're fixing a bug (write failing test that reproduces it)

### 2.3 When to Explore First

Explore implementation first when:
- Requirements are fuzzy or incomplete
- You're investigating feasibility
- The domain is unfamiliar
- Discovery is the goal

**Then:** Write tests to crystallize what you learned, then make each one fail on purpose (§2.5). Update spec if needed.

This is not heresy. The goal is understanding, not ceremony.

### 2.4 The Evidential Test

Every test should answer: "How do we know this is correct?"

```
// BAD: What does this prove?
fn test_process() {
    let result = process(input);
    assert(result != null);
}

// GOOD: Evidential - specifies exact expected behavior
fn test_process_extracts_user_ids() {
    let input = '{"users": [{"id": 1}, {"id": 2}]}';
    let result = process(input);
    assert_eq(result.ids, [1, 2]);  // Known, verified
}
```

### 2.5 A Test Nobody Has Seen Fail

Every test you rely on must have been seen red at least once. A test written first meets this in its RED phase (§2.1, step 2) only if that failure was on the assertion — a compile error or a missing symbol proves nothing about what the test checks. A test written after the code — including every test from the explore-first path in §2.3 — has never failed, so you make it fail yourself:

1. Break the behavior on purpose: delete the guarded line or branch, or return the empty or default value. Prefer deletion to negating the condition: negation also breaks the cases the code should pass, so the happy-path test goes red and proves nothing about this one.
2. Run the same suite command you will report. The test named for that behavior must be among the failures; another test going red does not count.
3. Restore the code, run it again, and confirm green.

```
// The behavior: expired tokens are rejected
if token.expires_at < now { return Err(Expired) }

// Broken for the check: delete the line, then run the suite
// (line removed)                     // the expired-token test must go red

// Not this: negation also rejects valid tokens, so the happy-path
// test goes red even when no expired-token test exists
if not (token.expires_at < now) { return Err(Expired) }
```

If the named test stays green, it does not cover the behavior, whatever its name says. This is `MEASUREMENT-INTEGRITY.md` §2.1 Can it fail? — the must-fail probe, applied to product tests; that section owns the argument and the same-invocation rule.

If you cannot run the suite, and so cannot run the probe, say so when you report the work (`MEASUREMENT-INTEGRITY.md` §4 Reporting, items 1 and 4) and put it on the review's could-not-verify list (`CODE-REVIEW.md` §6.4 Could Not Verify). Never report it as passing.

---

## 3. Test Categories

### 3.1 Specification Tests (Primary)

Tests that define what the system should do. These are executable specifications.

```
/// Specification: Email validation rules
module email_validation_spec {
    // Valid formats
    fn spec_simple_email_valid() { assert(validate("user@example.com")) }
    fn spec_plus_addressing_valid() { assert(validate("user+tag@example.com")) }
    fn spec_subdomain_valid() { assert(validate("user@mail.example.com")) }

    // Invalid formats
    fn spec_missing_at_invalid() { assert(not validate("example.com")) }
    fn spec_missing_domain_invalid() { assert(not validate("user@")) }
    fn spec_empty_invalid() { assert(not validate("")) }

    // Edge cases
    fn spec_max_length_valid() { assert(validate("a".repeat(64) + "@example.com")) }
    fn spec_over_max_length_invalid() { assert(not validate("a".repeat(65) + "@example.com")) }
}
```

#### 3.1.1 Edge-Case Classes

Which edge cases matter is the spec's call, not the implementer's (`SPEC-DRIVEN-DEVELOPMENT.md` §4.3 Pseudocode, Not Binding Code). This table is the discovery checklist that feeds it. For every behavior the change touches, each class ends in one of three places:

- **Named and tested** — the spec names the case and a test covers it.
- **Not applicable** — one line saying why, in the Tests row's evidence in the review record (`CODE-REVIEW.md` §3 Where It's Recorded, item 1).
- **Discovered** — the spec missed it: it goes into the spec first (`SPEC-DRIVEN-DEVELOPMENT.md` §2.3 What "Update Spec" Means), then gets its test.

| Class | Ask |
|---|---|
| Empty | No rows, empty string, missing optional field |
| Zero / one / many | Does the loop body run zero times correctly? Once? Many times, with state carried between iterations? |
| Limit | Exactly at the limit, and one past it |
| Ordering | Unsorted input, duplicates |
| Concurrency | Two writers at once on the same state |
| Failure | Each dependency failing, slow past its timeout, or answering twice, one at a time: assert an error or a visible degraded result, never an empty `Ok`, and one effect for a doubled answer (the rule: `ARCHITECTURAL-CONSTRAINTS.md` §4.2 Rules, rules 3 "Never swallow" and 5 "Never report success for work not done"; timeouts and retries: `QUALITY-ATTRIBUTES.md` §6 Reliability) |
| Hostile | An unauthorised caller; malformed, oversized or injection-shaped input; instructions embedded in data. Assert a refusal with its reason or a contained outcome (`SECURITY.md` §7 Abuse Scenarios) |
| Growth | The cost at a size *n* and at *k·n* stays within the growth the spec states: counted queries, calls or allocations, not times (`QUALITY-ATTRIBUTES.md` §4.3 Tests) |

Ordering and concurrency are separate rows because they need different techniques: a shuffled fixture finds the first, only interleaved writers find the second.

The eight classes are the same for every behavior; what fills Hostile and Growth comes from the spec. Hostile draws on the threat model (`SECURITY.md` §2 The Threat Model): each mitigation there already has an abuse scenario, and a behavior that reads untrusted input gets at least one Hostile case even when the threat model is only the three questions (`SECURITY.md` §2.1). Growth draws on the quality profile (`QUALITY-ATTRIBUTES.md` §2 The Quality Profile): a behavior on a hot path or over a collection gets a growth test against its stated bound. A Hostile or Growth row marked not applicable names why, like any other row: "reads no input from outside the process", "constant work, no collection".

Each row's test must fail if the guarding logic is removed (§2.5). A row covered by a test that cannot fail is not covered — it is §4.1 Coverage Theater with a checklist attached.

#### 3.1.2 From Scenarios to Specification Tests

When the spec writes a criterion as a scenario (`BEHAVIOR-SCENARIOS.md`), the
scenario is the specification test's source:

- **At least one specification test per scenario**, named after it, so the
  thread from criterion to test can be followed both ways.
- **Given is Arrange, When is Act, Then is Assert** (§6.2). Each Then and And
  becomes an assertion; a Then the test cannot assert is a spec gap, not a
  test to skip.
- **Seen failing once** before it is trusted (§2.5).
- **A scenario outline** gets one case per row of its examples table.

```
Ph2-AC3: A week-overdue invoice gets one reminder
  Given an invoice 7 days past due with no reminder sent
  When the daily reminder run happens
  Then exactly one reminder goes to the invoice's billing contact

fn spec_ph2_ac3_week_overdue_invoice_gets_one_reminder() {
    // Arrange (Given)
    invoice ← invoice(due: today - 7 days, reminder_sent_on: none)
    // Act (When)
    run_daily_reminders(today)
    // Assert (Then)
    assert_eq(sent_reminders_to(invoice.billing_contact).count, 1)
}
```

A project may run scenarios through a tool that reads Given/When/Then text
directly; the kit does not require one.

### 3.2 Property Tests (Preferred)

When possible, specify properties rather than examples:

```
/// Property: Serialization roundtrip preserves data
fn property_json_roundtrip<T: Serialize + Deserialize + Eq>(value: T) {
    let serialized = to_json(value);
    let deserialized = from_json::<T>(serialized);
    assert_eq(value, deserialized);
}

/// Property: Sorting is idempotent
fn property_sort_idempotent(list: [i32]) {
    let once = sort(list);
    let twice = sort(once);
    assert_eq(once, twice);
}

/// Property: Encryption roundtrip with correct key succeeds
fn property_encrypt_decrypt_roundtrip(plaintext: [u8], key: Key) {
    let ciphertext = encrypt(plaintext, key);
    let decrypted = decrypt(ciphertext, key);
    assert_eq(plaintext, decrypted);
}
```

Properties express invariants. Examples only sample the space.

### 3.3 Boundary Tests (Critical)

Test at system boundaries where trust changes:

```
/// Boundary: External API responses
module api_boundary_tests {
    fn boundary_malformed_json_handled() {
        let response = ApiResponse::parse("not json");
        assert(response.is_err());
        assert_eq(response.err(), ParseError::MalformedJson);
    }

    fn boundary_missing_required_field_handled() {
        let response = ApiResponse::parse('{"optional": "value"}');
        assert(response.is_err());
        assert_eq(response.err(), ParseError::MissingField("required"));
    }

    fn boundary_unexpected_field_ignored() {
        let response = ApiResponse::parse('{"required": "v", "unknown": "x"}');
        assert(response.is_ok());
    }
}
```

### 3.4 Regression Tests (Reactive)

Created in response to discovered bugs:

```
/// Regression: Issue #1234 - Off-by-one in pagination
///
/// Bug: When requesting page 0 with page_size 10, returned items 1-10
///      instead of 0-9.
/// Root cause: 1-indexed calculation in SQL OFFSET
/// Fixed in: commit abc123
fn regression_1234_pagination_zero_indexed() {
    let page = paginate(items: test_items_100, page: 0, page_size: 10);
    assert_eq(page.items.first(), test_items_100[0]);  // First item is index 0
    assert_eq(page.items.last(), test_items_100[9]);  // Last item is index 9
}
```

Always document: what was the bug, root cause, and fix reference.

### 3.5 Integration Tests (Boundary Verification)

Test that components work together at trust boundaries:

```
/// Integration: Database → Service → API roundtrip
fn integration_user_crud_flow() {
    // Create
    let created = api.post("/users", { name: "Test" });
    assert_eq(created.status, 201);
    let id = created.body.id;

    // Read
    let fetched = api.get("/users/{id}");
    assert_eq(fetched.body.name, "Test");

    // Update
    let updated = api.put("/users/{id}", { name: "Updated" });
    assert_eq(updated.body.name, "Updated");

    // Delete
    let deleted = api.delete("/users/{id}");
    assert_eq(deleted.status, 204);

    // Verify gone
    let gone = api.get("/users/{id}");
    assert_eq(gone.status, 404);
}
```

### 3.6 Live E2E Verification (Orthogonal, Not a 6th Category)

Every category above (3.1-3.5) answers "what should this test assert."
None of them answer "does this need a service that's actually running
in the target environment, to mean anything" — a real dev server, a real
database, a real external provider. When it does, the CI-safe version of
that test (a mock, a fixture, an in-memory double) can pass while telling
you nothing about whether the real thing works. See
`LIVE-E2E-VERIFICATION.md` for suite storage and run evidence. Apply LIFECYCLE.md §1.3 even when live suites are off.

---

### 3.7 Diagram Coverage (A Test, Not a Document)

An architecture diagram is a claim about the system, and a claim about the
system is exactly the kind of thing §1.1 says a test is for. "A diagram that
has rotted is worse than no diagram" — it is a confident, readable, wrong
answer, which is the same failure §4.1 calls coverage theater in another
costume.

So the cheapest kind of rot is checked mechanically: a test that lists every
component in the source tree and fails when one is drawn by no diagram. The
list is not a hand-list, deliberately: a coverage check that counts only what
it can already see always passes (§4.1 again).

Two properties of that check are worth borrowing anywhere this pattern is
reused:

- **The denominator comes from the world, not from the author.** Read the
  component list from the filesystem, not from an array of names someone must
  remember to append to.
- **Check the exact Git revision under review.** A local checkout can
  lag behind the reviewed branch. Read the component list and the
  diagrams from the same commit and include its ID in the result.
  A passing check on an older tree says nothing about newly added
  components. See `LIVE-E2E-VERIFICATION.md` §1.1.

**What it does NOT check** is everything else: whether a flow diagram still
draws the right sequence, whether a gate that changed is still drawn as it
was. That half is a duty on the author. `DIAGRAMS.md` owns the rule: which
changes touch which diagram (§3), the new-vs-extend test that keeps the corpus
from multiplying (§4), and the limits of a coverage check (§6). Do not mistake
the machine-checked row for the whole obligation.

---

## 4. Anti-Patterns

### 4.1 Coverage Theater

```
// BAD: Achieves coverage, proves nothing
fn test_for_coverage() {
    let x = MyClass::new();
    x.method1();  // No assertion
    x.method2();  // No assertion
    // "100% coverage achieved"
}
```

Coverage is a side effect of understanding, not a goal. A test without meaningful assertions is not a test.

### 4.2 Mock Everything

```
// BAD: So mocked it tests nothing real
fn test_with_all_mocks() {
    let mock_db = MockDb::new();
    let mock_api = MockApi::new();
    let mock_cache = MockCache::new();
    let service = Service::new(mock_db, mock_api, mock_cache);

    mock_db.expect_get().returns(fake_data);
    mock_api.expect_call().returns(fake_response);

    let result = service.process();
    // This only tests that mocks were called as configured
}
```

Mock at trust boundaries. Test real integration where practical.
A test whose only assertion is that a double was called checks the wiring, not the behavior; see §3.5 for testing across the boundary.

### 4.3 Implementation Testing

```
// BAD: Tests implementation details, not behavior
fn test_uses_hashmap() {
    let cache = Cache::new();
    assert(cache.internal_storage is HashMap);  // Brittle
}

// GOOD: Tests behavior contract
fn test_cache_retrieves_stored_value() {
    let cache = Cache::new();
    cache.set("key", "value");
    assert_eq(cache.get("key"), Some("value"));
}
```

### 4.4 Test Interdependence

```
// BAD: Test B depends on Test A's side effects
fn test_a_creates_user() {
    global_user = create_user();
}

fn test_b_uses_user() {
    assert(global_user.active);  // Fails if test_a didn't run
}

// GOOD: Each test is self-contained
fn test_user_activation() {
    let user = create_user();  // Own setup
    assert(user.active);
}
```

### 4.5 Unverified Snapshots

```
// BAD: golden recorded from current output; asserts layout + every field at once
assert_eq(render(invoice), snapshot("invoice.txt"));

// GOOD: the fact the work item changed, value worked out by hand
assert_eq(compute_totals(invoice).total_cents, 10_450);
```

A snapshot records what the code did, not what it should do. A golden made from current output breaks §2.4: if the output was wrong, the snapshot locks the bug in. One that breaks on cosmetic changes gets refreshed without being read, and after that it no longer catches logic changes. It also asserts many facts at once, against §6.3 One Concept Per Test.

Use snapshots only when the text is itself the contract (a wire format, a generated file), and review the golden's diff the way you would review code.

---

## 5. Integration with SDD

Agent-TDD and SDD form a unified methodology:

```
┌─────────────────────────────────────────────────────────────────────┐
│                     SDD + Agent-TDD Integration                     │
│                                                                     │
│   SPEC (prose)                    TESTS (executable)                │
│   ┌──────────────┐                ┌──────────────┐                 │
│   │ Requirements │ ◀───────────▶  │ Spec Tests   │                 │
│   │ as model     │    validate    │ as contract  │                 │
│   └──────────────┘                └──────────────┘                 │
│          │                               │                          │
│          ▼                               ▼                          │
│   ┌──────────────┐                ┌──────────────┐                 │
│   │ Gap          │ ◀───────────▶  │ Failing test │                 │
│   │ discovered   │   reveals      │ that can't   │                 │
│   │ in spec      │                │ be written   │                 │
│   └──────────────┘                └──────────────┘                 │
│          │                               │                          │
│          └───────────────┬───────────────┘                          │
│                          ▼                                          │
│                  ┌──────────────┐                                   │
│                  │ STOP: Update │                                   │
│                  │ spec & tests │                                   │
│                  │ together     │                                   │
│                  └──────────────┘                                   │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

**When writing a test reveals a spec gap:**
1. STOP writing the test
2. Document the gap
3. Update the spec. If approved behaviour changes, bump the spec version, update the companion to
   the same version, and ask S1 again for the changed part (`LIFECYCLE.md` §5)
4. Then complete the test

The test and spec should always agree. If you can't write a test because the spec is ambiguous, that's a spec problem.

---

## 6. Practical Guidelines

### 6.1 Test Naming

Names should specify behavior, not implementation:

```
// BAD
fn test_validate()
fn test_process_1()
fn testUserService()

// GOOD
fn test_email_with_plus_addressing_is_valid()
fn test_empty_input_returns_error_not_panic()
fn test_concurrent_writes_maintain_consistency()
```

### 6.2 Arrange-Act-Assert

Structure tests clearly:

```
fn test_withdrawal_reduces_balance() {
    // Arrange
    let account = Account::new(balance: 100.0);

    // Act
    let result = account.withdraw(30.0);

    // Assert
    assert(result.is_ok());
    assert_eq(account.balance, 70.0);
}
```

### 6.3 One Concept Per Test

```
// BAD: Multiple concepts
fn test_account() {
    let a = Account::new(100.0);
    assert_eq(a.balance, 100.0);     // Initial balance
    a.deposit(50.0);
    assert_eq(a.balance, 150.0);     // Deposit
    a.withdraw(30.0);
    assert_eq(a.balance, 120.0);     // Withdraw
}

// GOOD: Separate concerns
fn test_initial_balance() { ... }
fn test_deposit_increases_balance() { ... }
fn test_withdraw_decreases_balance() { ... }
```

### 6.4 Test Data

Use meaningful test data:

```
// BAD: Magic values
fn test_parse() {
    assert(parse("abc123") == Expected { a: 1, b: 2 });
}

// GOOD: Self-documenting
fn test_parse_extracts_components() {
    let input = "user:alice,role:admin";
    let expected = Parsed { user: "alice", role: "admin" };
    assert_eq(parse(input), expected);
}
```

---

## 7. The Agent-TDD Manifesto

1. **Understanding over coverage.** Tests prove comprehension, not compliance.

2. **Specification over documentation.** Executable tests are unambiguous.

3. **Properties over examples.** Invariants specify; examples illustrate.

4. **Boundaries over isolation.** Trust boundaries matter; internal seams don't.

5. **Discovery over ceremony.** The cycle serves learning; learning doesn't serve the cycle.

6. **Integration over independence.** Tests and specs evolve together.

7. **Correctness over speed.** We don't need fast feedback for motivation.

8. **Semantic density over granularity.** Each test should teach something.

---

## 8. Conclusion

Tests should express observable behavior, reveal failures and remain readable to the next contributor.

The goal is not coverage. The goal is not ceremony. The goal is crystallized understanding that can be verified mechanically.

When tests and specs agree, and tests pass, we have evidence that our understanding matches reality. That's the point.

---

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-01-21 | Initial release. Authored by Claude (Opus 4.5) with human collaboration while building a multi-agent coordination system. |
| 1.1.0 | 2026-07-31 | Added §3.6 cross-referencing LIVE-E2E-VERIFICATION.md. |
| 1.2.0 | 2026-09-14 | Added §3.7 Diagram Coverage — an architecture diagram is a claim about the system, so the cheapest rot (a module drawn by nothing) is a test, with the same filesystem-derived denominator §4.1 demands. Records that the check must measure a git ref rather than the working tree. |
| 1.3.0 | 2026-10-08 | Aligned with a ten-category change-request review rubric (Tests and Correctness rows). Added §2.5 A Test Nobody Has Seen Fail — a test written after the code must be broken on purpose and seen red, the must-fail probe applied to product tests; §2.3 now points to it. Added §3.1.1 Edge-Case Classes as the per-behavior discovery checklist that feeds the spec, with the failure class linked to ARCHITECTURAL-CONSTRAINTS.md §4.2 rather than restated. Added §4.5 Unverified Snapshots and a one-line wiring note to §4.2. |
| 2.0.0 | 2026-12-13 | Public edition: names no organization, platform or product as a requirement; tool bindings move to the project's adoption profile (ADOPTING.md). Code examples are neutral pseudocode instead of one language's syntax; §3.7 states the coverage-check pattern without naming one project's files and links DIAGRAMS.md for the diagram rule. |
| 2.1.0 | 2026-12-13 | New §3.1.2 From Scenarios to Specification Tests: at least one specification test per scenario, named after it; Given/When/Then maps to Arrange/Act/Assert; each test seen failing once; one case per outline row. |
| 2.2.0 | 2026-12-13 | §3.1.1 has eight edge-case classes: new **Hostile** (an unauthorised caller; malformed, oversized or injection-shaped input; instructions embedded in data) and **Growth** (cost at n and at k·n within the stated growth), and **Failure** widened to a dependency failing, slow past its timeout, or answering twice. Hostile cases come from the threat model (`SECURITY.md`), Growth cases from the quality profile (`QUALITY-ATTRIBUTES.md`). |
| 2.3.0 | 2026-12-13 | A spec gap that changes approved behaviour bumps the spec version, updates the companion and asks S1 again (`LIFECYCLE.md` §5); §3.6 says the live suite is not committed and its evidence record is; "ticket" becomes "work item". |
| 2.4.0 | 2026-12-15 | Clarify test design and portable live verification. |
| 2.4.1 | 2026-12-15 | Restore the full Standard and Critical regression suite. Minor uses targeted regression. |
| 2.4.2 | 2026-12-16 | Use reserved example domains in email validation tests, including the local-part length checks. |
| 2.4.3 | 2026-12-21 | Explain how to verify diagram coverage against the exact revision under review. |
