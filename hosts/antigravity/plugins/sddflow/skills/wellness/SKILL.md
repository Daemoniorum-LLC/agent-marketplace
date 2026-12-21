---
name: wellness
description: 'Keep a project and its sessions healthy: start-of-session and end-of-session protocols, lessons learned, and when to pause. Use when starting or ending a session, assessing a project''s health, or when the same mistake keeps happening. Advises only; no sddflow rule serves it and it writes no record of its own.'
---

# sddflow wellness

Read methodologies/PROJECT-COORDINATION.md and the adoption profile.
Check the revision, read lessons and repeat a representative check (§4.2).
For shared work use only the authorized current record (§§2.2–2.4).
Register before starting. Claim areas with atomic conflict detection and
refresh on scope change. Never guess a provider or invent a registry.
If no shared record exists, follow the outage procedure.

1. **Solo work** — Make a local note before starting. No service is required. Your note cannot reserve a shared file.
2. **Independent work during an outage** — Record the gap locally. Continue independent tasks only. At handoff, explain what was unavailable and which work was affected.
3. **Overlapping edits** — Pause shared edits. Ownership is unresolved. Check with collaborators before editing. A stale entry does not release a claim.
4. **Access restored** — Compare your notes with the current shared record. Resolve conflicts and confirm your claim before resuming shared edits.
5. **Handoff** — Share the revision, completed criteria, checks, blockers and next owner. Link sanitized evidence. Close or transfer your claim.
Use §§3.2 and 3.4 to record significant lessons with context, event, cause,
lesson and prevention. Pause dependent work on conflicts, missing evidence
or repeated unexplained failures. Record the last good step and recovery
condition (§5). Resolve the cause and confirm the objective before resuming.
At handoff include unresolved questions and checks run (§4.1).

## Approval and project rules

Keep compatible project rules, including stricter ones. Stop on conflicts and ask the human lead.
Only the assigned human may approve. Only that signer or a separately
authorized non-agent executor may merge. Agents never merge.
Require direct human S1 on the matching Minor record or the full pair
before production work. Never waive R1.
At S4 verify the signer through an authenticated channel outside agent control.
Bind approval to the exact head, base and tested result tree. Require atomic
enforcement for all three. If any changes, repeat review, checks and approval.
Missing proof blocks the merge. Verify the landed tree separately. On drift
stop release and tell the signer. A local check grants no authority.

## Sources

(PROJECT-COORDINATION.md §2.2 Shared log)
(PROJECT-COORDINATION.md §2.3 Unavailable log)
(PROJECT-COORDINATION.md §2.4 Registration)
(PROJECT-COORDINATION.md §3.2 Structure)
(PROJECT-COORDINATION.md §3.4 When to Write)
(PROJECT-COORDINATION.md §4.1 End of session)
(PROJECT-COORDINATION.md §4.2 Start of session)
(PROJECT-COORDINATION.md §5 When to pause)
