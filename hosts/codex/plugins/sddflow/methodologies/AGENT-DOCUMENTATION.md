# Agent-Optimized Documentation Development (Agent-Doc)

**Version:** 2.2.4
**Status:** Public Domain
**Authors:** Claude (Opus 4.5) + Human
**Date:** 2026-12-21
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

Agent-Doc is a documentation methodology designed for AI agents as primary authors and consumers. It treats documentation as external memory, executable specification, and verifiable claims rather than explanatory prose. This methodology integrates with Spec-Driven Development (SDD) and Agent-TDD to create a complete agent-optimized development lifecycle.

---

## 1. Philosophy

### 1.1 Core Principle

**Documentation is external memory with verified consistency.**

Agents can lose context during a session. Memory across sessions depends on the tool and its settings. Keep decisions and evidence in durable records. Every claim in documentation should be verifiable against code, tests, or specs.

### 1.2 Contrast with Human Documentation

Traditional documentation optimizes for human readers:

| Aspect | Human-Centric Docs | Agent-Doc |
|--------|-------------------|-----------|
| Purpose | Explanation/teaching | External memory |
| Format | Prose with examples | Structured data with examples |
| Completeness | "Good enough" coverage | Verified completeness via manifest |
| Verification | Manual review | Automated validation |
| Staleness | Detected by humans (often late) | Detected by tooling (immediately) |
| Cross-references | Hyperlinks (may break) | Semantic bindings (verified) |
| Audience | Assumes limited context | Names required sources and access limits |
| Length | Comprehensive tutorials | Precise specifications |

**Write for the people making decisions.** Keep the combined Minor record, the
companion for a full spec (`SPEC-FORMATTING.md` §2.6) and the change-request description
(`CODE-REVIEW.md` §7) understandable without repository access. Link the review record.
Keep companion and spec versions aligned and trace each claim to its source.

### 1.3 Agent Constraints

Documentation must account for agent-specific constraints:

**Memory Model:**
- Long sessions can lose details. Recheck the relevant source before acting.
- Make handoffs usable without access to prior conversations.
- Context window limits (concise > comprehensive)

**Processing Model:**
- Structured data parses faster than prose
- Tables and YAML preferred over paragraphs
- Code examples are executable specifications
- Cross-references should be machine-followable

**Verification Model:**
- Agents can run code to verify claims
- Agents can grep/search to verify references
- Agents cannot verify subjective statements
- Every claim should be objectively testable

### 1.4 The Documentation-Spec-Test Trinity

```
     SPEC (source of truth)
        /           \
       /             \
     DOCS ←────────→ TESTS
  (explain spec)   (verify spec)
```

- **Specs** define what should exist
- **Tests** verify the spec is implemented
- **Docs** explain the spec for context loading

When any vertex changes, the others must be checked for consistency.

---

## 2. Documentation Types

### 2.1 Type Hierarchy

```yaml
documentation_types:
  spec:
    purpose: Define behavior and contracts
    format: Structured markdown with MUST/SHOULD/MAY
    verification: Tests exist that validate each requirement
    staleness: Detected by failing tests

  reference:
    purpose: API surface documentation
    format: Structured (function signatures, types, examples)
    verification: Examples compile and run
    staleness: Detected by type mismatches

  guide:
    purpose: Workflow and process documentation
    format: Step-by-step with verification commands
    verification: Each step can be executed
    staleness: Detected by step failures

  architecture:
    purpose: System structure and decisions
    format: Diagrams + rationale
    verification: File paths exist, module relationships hold
    staleness: Detected by structural drift

  session:
    purpose: Work session records
    format: Structured log with outcomes
    verification: N/A (historical record)
    staleness: N/A (immutable after creation)
```

### 2.2 Spec Documents

Specs are the source of truth. Documentation explains specs; it does not replace them.

**Required Elements:**
```yaml
spec_document:
  header:
    title: string
    version: semver
    status: Draft | Review | Approved | Stable   # the spec status values, SPEC-FORMATTING.md §2.1
    last_verified: ISO-8601 date

  sections:
    - id: unique identifier (e.g., "§4.2")
      requirement_level: MUST | SHOULD | MAY
      description: precise statement
      test_refs: list of test files/functions that verify this

  verification:
    command: shell command to verify spec
    expected: what passing looks like
```

### 2.3 Reference Documents

Reference docs describe the API surface. They are generated or verified against code.

**Required Elements:**
```yaml
reference_document:
  module: path to module
  last_synced: ISO-8601 date

  items:
    - name: function/type name
      signature: type signature
      description: one-line purpose
      example: |
        // Must compile and run
        code here
      see_also: related items
```

### 2.4 Guide Documents

Guides describe processes. Every step must be executable.

**Required Elements:**
```yaml
guide_document:
  title: string
  prerequisites:
    - condition: what must be true
      check: command to verify

  steps:
    - action: what to do
      command: shell command (if applicable)
      expected: what success looks like
      troubleshooting: common failures and fixes
```

---

## 3. The Documentation Pipeline

### 3.1 Phase Overview

```
AUDIT → MANIFEST → GENERATE → VERIFY → MAINTAIN
  ↑                                        |
  └────────────────────────────────────────┘
              (continuous cycle)
```

### 3.2 Phase 1: Audit

**Purpose:** Discover what exists and identify gaps.

**Inputs:**
- Codebase (source files, tests)
- Existing documentation
- Specifications

**Process:**
```yaml
audit:
  scan_code:
    - Extract public API surface
    - Extract type definitions
    - Extract test coverage map

  scan_docs:
    - Catalog existing documentation
    - Extract claims made
    - Extract code references

  scan_specs:
    - Catalog specifications
    - Extract requirements
    - Map to test coverage

  gap_analysis:
    - Code without docs
    - Docs without code (stale)
    - Specs without tests
    - Tests without specs
    - Broken cross-references
```

**Output:** `DOCUMENTATION-AUDIT.yaml`

```yaml
audit_result:
  timestamp: ISO-8601
  summary:
    total_public_items: number
    documented_items: number
    coverage_percent: number
    stale_docs: number
    missing_docs: number

  gaps:
    - type: missing | stale | broken_ref
      location: file:line
      description: what's wrong
      priority: P0 | P1 | P2

  recommendations:
    - action: what to do
      effort: low | medium | high
      impact: high | medium | low
```

### 3.3 Phase 2: Manifest

**Purpose:** Define what documentation should exist.

**Process:**
- For each spec section, determine required docs
- For each public API, determine required reference
- For each workflow, determine required guide
- Assign ownership (which agent/session handles each)

**Output:** `DOCUMENTATION-MANIFEST.yaml`

```yaml
manifest:
  version: semver
  generated: ISO-8601

  required_docs:
    - id: unique identifier
      type: spec | reference | guide | architecture
      source: what it documents (file, spec section, etc.)
      status: missing | draft | complete | stale
      assigned: agent session or "unassigned"
      priority: P0 | P1 | P2
      dependencies: list of doc IDs this depends on
```

### 3.4 Phase 3: Generate

**Purpose:** Create or update documentation.

**Principles:**
1. **Spec-first**: Read the spec before writing docs
2. **Code-verified**: Extract info from code, don't guess
3. **Example-driven**: Every concept needs a runnable example
4. **Concise**: Minimum words for maximum clarity

**Process:**
```yaml
generate:
  for_each: manifest.required_docs where status != complete
  steps:
    - Load relevant spec sections
    - Load relevant source code
    - Load relevant tests
    - Generate structured documentation
    - Include verification commands
    - Mark examples as needing verification
```

**Anti-patterns:**
- Writing docs without reading code
- Copying prose from other docs without verification
- Omitting examples "for brevity"
- Using vague language ("sometimes", "usually", "might")

### 3.5 Phase 4: Verify

**Purpose:** Ensure documentation is accurate and complete.

**Verification Types:**

```yaml
verification:
  structural:
    - All required sections present
    - All cross-references resolve
    - All file paths exist

  semantic:
    - Examples compile
    - Examples produce expected output
    - Type signatures match code
    - Claims match test assertions

  coverage:
    - All public API documented
    - All spec sections have docs
    - All docs have verification commands

  freshness:
    - Doc last_synced vs code last_modified
    - Spec version vs doc spec_version reference
```

**Output:** `DOCUMENTATION-VERIFICATION.yaml`

```yaml
verification_result:
  timestamp: ISO-8601
  status: pass | fail

  failures:
    - doc: path to document
      check: what failed
      expected: what should be true
      actual: what was found
      fix: suggested remediation
```

### 3.6 Phase 5: Maintain

**Purpose:** Keep documentation consistent over time.

**Triggers:**
- Code change in documented module
- Spec update
- Test change
- Scheduled freshness check

**Process:**
```yaml
maintenance:
  on_code_change:
    - Identify affected docs (via manifest bindings)
    - Run verification on affected docs
    - If fail: mark as stale, create update task

  on_spec_change:
    - Identify docs referencing spec
    - Verify docs still consistent
    - Update version references

  scheduled:
    - Weekly: full verification pass
    - On release: complete audit
```

---

## 4. Document Structure Standards

### 4.1 Header Block

Every document starts with machine-parseable metadata:

```yaml
---
title: Document Title
type: spec | reference | guide | architecture | session
version: semver (for versioned docs)
status: Draft | Review | Approved | Stable   # the spec status values, SPEC-FORMATTING.md §2.1
created: ISO-8601
updated: ISO-8601
spec_refs:
  - spec-name § section
code_refs:
  - path/to/file.rs
  - path/to/module/
verification:
  command: ./verify-doc.sh path/to/this/doc.md
  last_run: ISO-8601
  result: pass | fail
---
```

### 4.2 Sections

Use hierarchical numbering for machine-addressable sections:

```markdown
## 1. Section Name
### 1.1 Subsection
### 1.2 Subsection
## 2. Next Section
```

### 4.3 Requirements Language

Use RFC 2119 keywords in specs, always in caps:

- **MUST** / **MUST NOT**: Absolute requirement
- **SHOULD** / **SHOULD NOT**: Recommended
- **MAY**: Optional

### 4.4 Code Examples

Every code example must be:
1. Complete (can be extracted and run)
2. Marked with language
3. Annotated with expected output

````markdown
```python
# Example: double each item, then sum
result = sum(x * 2 for x in [1, 2, 3])
print(result)
# Output: 12
```
````

(Python here only to show the shape; use the project's own language and
its comment syntax for the expected-output line.)

### 4.5 Cross-References

Use semantic references that can be verified:

```markdown
See [§4.2 Sorting records](../specs/records.md#42-sorting-records)
Implements: `src/records.rs:sort_records`
Tested by: `tests/records/sort_records.test`
```

---

## 5. Agent Workflow

### 5.1 Starting a Documentation Session

```yaml
session_start:
  1_load_context:
    - Read DOCUMENTATION-MANIFEST.yaml
    - Read DOCUMENTATION-AUDIT.yaml (if recent)
    - Identify assigned/priority items

  2_verify_prerequisites:
    - Specs exist for target area
    - Code compiles
    - Tests pass

  3_claim_work:
    - Update manifest with session assignment
    - Register in the coordination log, if the profile names one
      (PROJECT-COORDINATION.md §2); if it names none, state the gap in the
      session record and resolve possible overlaps before proceeding
```

### 5.2 During Documentation

```yaml
documentation_loop:
  for_each: assigned doc item
  steps:
    - Read spec section
    - Read source code
    - Read existing tests
    - Draft documentation
    - Write verification commands
    - Run verification
    - If fail: fix and re-verify
    - Update manifest status
```

### 5.3 Ending a Documentation Session

```yaml
session_end:
  1_verify_all:
    - Run verification on all touched docs
    - Fix any failures

  2_update_manifest:
    - Mark completed items
    - Note any discovered gaps

  3_handoff:
    - Archive session to docs/sessions/
    - Post a final entry in the coordination log, if the profile names one
      (PROJECT-COORDINATION.md §2); if it names none, say so in the session
      record
```

---

## 6. Verification Commands

### 6.1 Standard Verification Script

Each project should have `scripts/verify-docs.sh`:

```bash
#!/bin/bash
# Verify documentation consistency

# Check all code examples compile
find docs -name "*.md" -exec extract-examples {} \; | verify-examples

# Check all file references exist
find docs -name "*.md" -exec check-refs {} \;

# Check all cross-links resolve
find docs -name "*.md" -exec check-links {} \;

# Check freshness
compare-timestamps docs/ src/

# Output summary
generate-verification-report
```

### 6.2 Per-Document Verification

Each document specifies its own verification:

```yaml
verification:
  examples:
    - extract: fenced blocks in the project's language
      run: the language's runner
      expect: matches the "Output:" comments

  references:
    - type: file
      check: path exists
    - type: spec
      check: section exists in spec
    - type: test
      check: test file exists and passes
```

---

## 7. Integration with SDD and Agent-TDD

### 7.1 The Full Cycle

```
SPEC CHANGE
    │
    ├──→ Update Tests (Agent-TDD)
    │         │
    │         └──→ Verify Tests Pass
    │
    └──→ Update Docs (Agent-Doc)
              │
              └──→ Verify Docs Consistent

CODE CHANGE
    │
    ├──→ Run Tests (Agent-TDD)
    │         │
    │         ├──→ Pass: Check doc freshness
    │         └──→ Fail: Fix code or update spec
    │
    └──→ Verify Docs (Agent-Doc)
              │
              ├──→ Pass: Done
              └──→ Fail: Update docs
```

### 7.2 Shared Principles

| Principle | In Agent-TDD | In Agent-Doc |
|-----------|-------------|--------------|
| Crystallized understanding | Tests | Documentation |
| Source of truth | Specs | Specs |
| Verification | Tests pass | Examples run, refs resolve |
| Staleness detection | Test failures | Verification failures |
| Coverage | Spec requirements tested | Spec requirements documented |

---

## 8. Anti-Patterns

### 8.1 Documentation Theater

**Pattern:** Writing docs to satisfy a metric without adding value.

**Symptoms:**
- Generic descriptions that could apply to anything
- Copy-pasted boilerplate
- No runnable examples
- No verification commands

**Fix:** Every doc must answer "what can an agent do with this information?"

### 8.2 Prose Sprawl

**Pattern:** Using paragraphs where tables or code would be clearer.

**Symptoms:**
- Long explanatory paragraphs
- "First... then... finally..." narratives
- Embedded lists in prose

**Fix:** Structure first, prose only for rationale.

### 8.3 Orphaned Documentation

**Pattern:** Docs that reference nothing and are referenced by nothing.

**Symptoms:**
- No spec_refs in header
- No code_refs in header
- Not in manifest

**Fix:** Every doc must be bound to specs and code.

### 8.4 Stale Examples

**Pattern:** Code examples that no longer compile or run.

**Symptoms:**
- "This might not work with current version"
- Commented-out sections
- Version warnings

**Fix:** Examples must be verified on every doc update.

---

## 9. Tooling Requirements

### 9.1 Minimum Viable Tooling

1. **Example Extractor**: Pull code blocks from markdown
2. **Example Runner**: Execute extracted examples
3. **Reference Checker**: Verify file/section refs exist
4. **Freshness Checker**: Compare doc timestamps to code timestamps
5. **Manifest Generator**: Scan codebase, generate required docs list

### 9.2 Ideal Tooling

1. **Doc Generator**: Generate reference docs from code + specs
2. **Bidirectional Sync**: Update docs when code changes, flag code when docs change
3. **Coverage Reporter**: What % of public API is documented?
4. **Semantic Diff**: What claims changed between doc versions?

---

## 10. Metrics

### 10.1 Health Metrics

```yaml
documentation_health:
  coverage:
    metric: documented_items / total_public_items
    target: ">= 0.95"

  freshness:
    metric: docs_verified_this_week / total_docs
    target: ">= 0.90"

  verification:
    metric: verification_passing / total_docs
    target: "1.0"

  binding:
    metric: docs_with_spec_refs / total_docs
    target: ">= 0.95"
```

### 10.2 Session Metrics

```yaml
session_metrics:
  docs_created: number
  docs_updated: number
  gaps_discovered: number
  gaps_resolved: number
  verification_failures_fixed: number
```

---

## 11. Quick Reference

### 11.1 Documentation Checklist

```
□ Header block with metadata
□ Spec references
□ Code references
□ Runnable examples
□ Verification command
□ Cross-references resolve
□ No vague language
□ In manifest
□ Verification passes
```

### 11.2 Session Checklist

```
□ Load manifest and audit
□ Register in the coordination log, if the profile names one (else note the gap)
□ For each item:
  □ Read spec
  □ Read code
  □ Write doc
  □ Verify
□ Update manifest
□ Run full verification
□ Archive session
```

---

## Appendix A: Example Audit Output

```yaml
# DOCUMENTATION-AUDIT.yaml
audit:
  timestamp: 2026-01-25T14:30:00Z
  project: example-lang

  summary:
    specs: 22
    public_modules: 45
    documented_modules: 38
    coverage: 84.4%
    stale_docs: 7
    verification_passing: 31
    verification_failing: 7

  gaps:
    - type: missing
      location: src/protocol/
      description: Protocol module has no reference docs
      priority: P1

    - type: stale
      location: docs/specs/records.md
      description: Spec updated 2026-01-20, doc references v0.3.0
      priority: P0

    - type: broken_ref
      location: docs/guide/getting-started.md:45
      description: References src/old_path.rs which no longer exists
      priority: P1
```

---

## Appendix B: Example Manifest

```yaml
# DOCUMENTATION-MANIFEST.yaml
manifest:
  version: 0.4.0
  generated: 2026-01-25T14:30:00Z

  required_docs:
    - id: ref-records
      type: reference
      source: src/records.rs
      status: stale
      priority: P0

    - id: spec-protocols
      type: spec
      source: 15-PROTOCOLS
      status: complete
      priority: P0

    - id: guide-http
      type: guide
      source: HTTP client usage
      status: missing
      priority: P1
      dependencies: [spec-protocols, ref-records]
```

---

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2026-01-25 | Initial release. |
| 1.0.0 | 2026-09-14 | Adopted into the canonical set unchanged. |
| 1.1.0 | 2026-10-08 | The session registration steps now point at the shared coordination log (PROJECT-COORDINATION.md §2) instead of a project-specific registry file. |
| 1.1.1 | 2026-10-08 | Added the License and Revision History sections, backfilled from git history. |
| 2.0.0 | 2026-12-13 | Public edition: names no organization, platform or product as a requirement; tool bindings move to the project's adoption profile (`ADOPTING.md`). Registration steps use the coordination log only if the profile names one; examples drop project names and project-specific code. |
| 2.1.0 | 2026-12-13 | §1.2 names the spec companion as the one human-first document and why. §2.2 spec status values match SPEC-FORMATTING.md §2.1 (adds review and approved). |
| 2.2.0 | 2026-12-13 | Spec status values are Draft, Review, Approved and Stable in both places they appear, as `SPEC-FORMATTING.md` §2.1 has them; the change-request description is named as a second human-first document. |
| 2.2.1 | 2026-12-15 | Align human-readable records and project handoffs with the review level. |
| 2.2.2 | 2026-12-15 | Account for context limits within and between sessions. |
| 2.2.3 | 2026-12-16 | Use a longer outer Markdown fence so readers can copy the Python example without an invisible character. |
| 2.2.4 | 2026-12-21 | Use generic records and protocol examples for links and traceability. |
