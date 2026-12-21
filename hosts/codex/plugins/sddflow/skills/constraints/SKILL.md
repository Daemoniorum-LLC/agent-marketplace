---
name: constraints
description: Keep files and functions under their size ceilings and split before adding to one that is over; what to do when a staged file crosses or grows past the line ceiling (R8). Use when shaping or splitting code, or when a file nears the ceiling. Advises only; it writes no record and no rule blocks on it.
---

> Host adapter note: `${CLAUDE_PLUGIN_ROOT}` in this file means the plugin folder, `../..` from the folder this file is in. Use that folder's absolute path wherever this file names `${CLAUDE_PLUGIN_ROOT}`.

# sddflow constraints

Use when shaping or splitting code, or when a file nears the ceiling. The gate's rule R8 only explains, and never blocks; this skill is the procedure it points to. It writes no record.

The bundled documents are in `${CLAUDE_PLUGIN_ROOT}/methodologies/`. Keep compatible project rules, including stricter ones. Stop on conflicts and ask the human lead.

No other skill does this work, so the whole procedure is here.

1. Count blanks and comments. Split or justify files above 300 lines and functions above 80. Check nesting and decisions too.

2. When a unit must stay over the ceiling, say why in the pull request, in a sentence a reviewer can disagree with. A reason that could be pasted onto any oversized file is not a reason. (ARCHITECTURAL-CONSTRAINTS.md §2.2 Justification, not exemption)
3. Split before growth. If impossible, explain why and file a deferred work item naming its consumer before merge.

4. When the methods of a file all need the same object, decompose the state before splitting the files: cluster the fields by which methods touch them, promote each cluster to its own type, and narrow the receivers. (ARCHITECTURAL-CONSTRAINTS.md §3.1 State decomposes before text)
5. Treat a type that carries more fields than the guide's trigger as a design question to answer, not a threshold to satisfy. (ARCHITECTURAL-CONSTRAINTS.md §3.2 The god-object trigger)
6. When a defect is diagnosed inside an oversized unit, extract that unit and fix it in the same change, as two commits: the byte-identical extraction first, then the fix with its test. State the largest file and function the change produces. (ARCHITECTURAL-CONSTRAINTS.md §5.5 Carve Out While Fixing)
7. When writing the failure paths of what you split, give each distinct failure its own variant, name what was expected and what was seen, never swallow, preserve the cause, and never report success for work not done. (ARCHITECTURAL-CONSTRAINTS.md §4.2 Rules)
8. Verify which CI check actually blocks.

9. Record the deferred split using project tracking.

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

(ARCHITECTURAL-CONSTRAINTS.md §2.1 The numbers)
(ARCHITECTURAL-CONSTRAINTS.md §2.3 The rule that stops growth)
(ARCHITECTURAL-CONSTRAINTS.md §6 Enforcement)
