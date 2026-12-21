# Project Coordination and Lessons Learned

**Version:** 3.0.2
**Status:** Public Domain
**Authors:** Claude (Opus 4.5) + Human
**Date:** 2026-12-21
**License:** CC0 1.0 Universal (Public Domain Dedication)

---

## Abstract

Coordinate work across sessions, preserve decisions and make the next step reproducible.
A solo contributor can use local notes. Teams need a project record accessible from each workspace.

## 1. Shared context

Use a stable project identifier, work-item key or spec and phase, and a link to the current
decision record. A handoff points to the human approval. It cannot grant that approval.

## 2. Session coordination

### 2.1 Purpose

Before editing, read active work, check for overlapping files and dependencies and agree
on ownership. Parallel sessions can share a repository without sharing a machine.

### 2.2 Shared log

Name one authoritative log per project in the adoption profile. A shared service, issue
tracker or synchronized repository record can work. Use access controls and revision checks
to prevent lost updates. Keep secrets, personal data and raw artifacts out of entries.

| Field | Example |
|---|---|
| Project and work | Catalogue, shade filter, phase 1 |
| Session and state | Session 32, waiting for evidence |
| Areas and dependencies | Filter component, needs browser run |
| Revision and time | Build 43, 2026-12-14 12:00 UTC |
| Next action | Verify keyboard focus, see run R7 |

### 2.3 Unavailable log

Record the outage locally and disclose it at handoff. Continue independent work only.
Resolve overlaps with collaborators before editing shared areas. Reconcile notes once
access returns. Never assume stale entries mean a session has finished.

### 2.4 Registration

Register before any task. Record solo work locally. For shared work read the authoritative
log, claim the affected areas and refresh on scope changes. Repository records require
a shared, current view and atomic conflict detection. Never treat divergent worktree
copies as a registry or merge competing claims after the fact. Follow §2.3 on outage. Close or
transfer the claim on exit. Agree how to detect stale entries and confirm ownership.

### 2.5 Portability check

From another workspace, retrieve the current revision, reproduce a check and locate its
sanitized result. If any step fails, repair the reference or record the verification gap.

## 3. Lessons Learned

### 3.1 Purpose

Every project should maintain a `LESSONS-LEARNED.md` or `docs/lessons/` directory. This captures:
- Mistakes made and how to avoid them
- Failed approaches that shouldn't be retried
- Successful patterns worth repeating
- Non-obvious discoveries

### 3.2 Structure

```markdown
# Lessons Learned

## [Date] - [Session/Feature Name]

### Context
What were we trying to do?

### What Happened
What went wrong or right?

### Root Cause
Why did this happen?

### Lesson
What should future agents know?

### Prevention
How do we avoid this in future?

---
```

### 3.3 Example Entry

```markdown
## Example entry — Resumable import

### Context
The importer reads records in batches. A restart should continue
from the last committed batch.

### What Happened
The team marked restart support complete after testing a normal import.
Review found three gaps.

- A failed write could advance the saved position.
- Retrying a batch could duplicate records.
- No test interrupted an import and resumed it.

### Root Cause
1. Shifted from "doing it right" to "getting it done" after Phase 1
2. Used todo list as progress bar instead of tracking tool
3. Wrote tests that passed easily instead of tests that proved correctness
4. Didn't perform line-by-line spec compliance check

### Lesson
"Implementation exists" ≠ "Implementation complies with spec"

Spec-driven development requires:
1. Reading the spec carefully before implementing
2. Line-by-line compliance audit after implementing
3. Tests that prove spec requirements, not just code execution

### Prevention
1. Create compliance audit document for each phase
2. Compare implementation against spec line-by-line
3. Write tests that reference specific spec requirements
4. Don't mark phase complete without audit
```

### 3.4 When to Write

Write lessons learned entries when:
- A significant mistake is discovered
- An approach fails and shouldn't be retried
- A non-obvious pattern succeeds
- A code review reveals gaps
- Session ends with unresolved issues

### 3.5 Reading Lessons

Agents should read lessons learned:
- At session start
- When starting work on a previously-touched component
- When encountering unexpected behavior
- Before attempting an approach that might have been tried

---

## 4. Session handoff

### 4.1 End of session

Publish the last revision, completed criteria, unresolved questions, test commands and
results, blockers and next owner. Link sanitized evidence and update the shared log.

### 4.2 Start of session

Read the profile and relevant lessons, verify the checked-out revision and repeat a
representative check. Resolve conflicting instructions with the assigned human.

## 5. When to pause

Pause and reassess when confidence falls, the goal is unclear or checks become mechanical. Confirm the objective and evidence before resuming. Pause dependent work on conflicting edits, inaccessible required evidence or repeated
unexplained failures. Record the last successful step and what would unblock it.

## 6. Project setup

### 6.1 Records

Identify the log, lessons, diagrams and evidence home in project instructions.
Use the project's access and retention rules. Keep links usable after a session ends.

### 6.1.1 Diagrams Are Organizational Memory Too

Keep diagrams visible to collaborators. When a change affects a flow, check
that the published diagram matches it and can be opened from another workspace.
Extend an existing diagram where possible. Apply [DIAGRAMS.md](./DIAGRAMS.md) §4.

### 6.2 Agent instructions

Include the log location and handoff procedure alongside the adoption snippet.
For example, “Read active claims before editing, record changes in ownership,
update affected diagrams and link the verified revision before closing.”

## License

This document is released into the public domain under CC0 1.0 Universal.

---

## Revision History

| Version | Date | Changes |
|---------|------|---------|
| 3.0.0 | 2026-12-15 | Replace machine-specific coordination with shared project records and handoffs. |
| 3.0.1 | 2026-12-15 | Restore registration and pause triggers and prevent divergent worktree claims. |
| 3.0.2 | 2026-12-21 | Use a resumable import to illustrate coordination across dependent tasks. |
