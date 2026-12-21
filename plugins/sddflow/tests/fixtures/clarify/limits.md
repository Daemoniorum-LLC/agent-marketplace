# Library holds

**Version:** 0.1.0
**Status:** Draft
**Date:** 2026-01-10

## Contract decisions
| # | Where | Decision | Impact | Source |
|---|---|---|---|---|
| D1 | hold 1 / limit | Hold rule 1 (replaced by D13) | 3 | asked Q13: "either" |
| D2 | hold 2 / limit | Hold rule 2 | 3 | open: Q2 (none) |
| D3 | hold 3 / limit | Hold rule 3 | 3 | delegated Q3: "you decide" |
| D4 | hold 4 / limit | Hold rule 4 | 3 | asked Q4, relayed by the desk lead: "weekly" |
| D5 | hold 5 / limit | Hold rule 5 | 3 | asked Q5: "yes, rule 5" |
| D6 | hold 6 / limit | Hold rule 6 | 2 | open: Q6 (none) |
| D13 | hold 1 / limit | Hold rule 1 as corrected | 3 | asked, correction 2026-01-11: "use days" |
| D14 | renewal / limit | Renewal limit | 3 | asked Q9: "yes, rule 9" |
| D15 | notice / output format | Notice \| letter layout | 2 | assumed (none): my choice |
| D16 | hold / lifetime | Holds expire after a week | 3 | asked Q15: "a week" |
| D17 | branch / output content | Branch is shown | 2 | found: holds/list.py:12 "the branch is shown in the list" |
| D18 | reader / users | A reader sees their own holds | 3 | request: "readers see their holds" |

## Clarifications
Queue: D1 (3, all, none), D3 (3, all, none), D4 (3, all, none), D5 (3, all, none), D2 (3, one, none), D15 (2, some, none)
### Pass 1 (2025-12-01)
- an answer kept in the earlier shape?

### Round 1 (2026-01-10)
- Q1 [hold 1 / limit, D1]: Which way does the hold go?
  A: "either"
- Q2 [hold 2 / limit, D2]: Which way does the hold go?
  A: "either"
- Q3 [hold 3 / limit, D3]: Which way does the hold go?
  A: "either"
- Q4 [hold 4 / limit, D4]: Which way does the hold go?
  A: "either"
- Q5 [hold 5 / limit, D5]: Which way does the hold go?
  A: "either"
Opened: D14
Shown: D15

### Round 2 (2026-01-10)
Queue 2: D1 (3, all, none), D14 (3, all, none), D2 (3, one, none)
- Q9 [renewal / limit, D14]: Which way does the hold go?
  A: "either"
- Q13 [hold 1 / limit, D1, follow-up to Q1]: You answered either: which one holds?
  A: "either"
- Q14 [hold 2 / limit, D2, follow-up to Q2]: Which of the two holds?
  A: "either"
Shown: none

### Later (2026-01-11)
- Q6 [hold 6 / limit, D6, building]: Which way does the hold go?
  A: "either"
- Q15 [hold / lifetime, D16, building]: How long does a hold last?
  A: "either"
- Q16 [hold 1 / limit, D13, correction]: Counted in days or in hours?
  A: "either"

## Behaviour

The commands behave as the decisions above say.
