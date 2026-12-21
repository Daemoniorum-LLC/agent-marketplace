# Plant watering reminder

**Version:** 0.1.0
**Status:** Review
**Date:** 2026-01-10

## Contract decisions
| # | Where | Decision | Impact | Source |
|---|---|---|---|---|
| D1 | command / name | Decision on item 1 | 3 | asked Q1: "a" (option a: the first) |
| D2 | plant / name | Decision on item 2 | 3 | asked Q2: "a" (option a: the first) |
| D3 | reminder / input form | Decision on item 3 | 3 | asked Q3: "a" (option a: the first) |
| D4 | record / stored place | Decision on item 4 | 3 | assumed (none): my choice |
| D5 | messages / message | Decision on item 5 | 1 | assumed (none): my choice |

## Clarifications
Limit: 6, "six at most"
Queue: D1 (3, all, none), D2 (3, all, none), D3 (3, all, none)
### Round 1 (2026-01-10)
- Q1 [command / name, D1]: Which is it for item 1?
  A: "a"
- Q2 [plant / name, D2]: Which is it for item 2?
  A: "a"
- Q3 [reminder / input form, D3]: Which is it for item 3?
  A: "a"
Opened: D4
Limit: 3, "three, no more"
Shown: D5

### Round 2 (2026-01-10)
Queue 2: D4 (3, all, none)
Shown: none

## Behaviour

The commands behave as the decisions above say.
