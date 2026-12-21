# Plant watering reminder

**Version:** 0.1.0
**Status:** Draft
**Date:** 2026-01-10

## Contract decisions
| # | Where | Decision | Impact | Source |
|---|---|---|---|---|
| D1 | command / name | Decision on interface 1 | 3 | asked Q1: "a" (option a: the first) |
| D2 | plant / name | Decision on data 2 | 3 | asked Q2: "a" (option a: the first) |
| D3 | reminder / input form | Decision on data 3 | 3 | asked Q3: "a" (option a: the first) |
| D4 | record / stored place | Decision on data 4 | 3 | asked Q4: "a" (option a: the first) |
| D5 | record / stored shape | Decision on data 5 | 3 | asked Q5: "a" (option a: the first) |
| D6 | reminder / output content | Decision on scope 6 | 3 | asked Q6: "a" (option a: the first) |
| D7 | plant / lifetime | Handling of removing a plant | 3 | asked Q7: "a" (option a: the first) |
| D8 | command / arguments | Decision on interface 8 | 2 | assumed (none): my choice |
| D9 | overdue list / order | Decision on output 9 | 2 | assumed (none): my choice |
| D10 | date / input form | Decision on input 10 | 2 | assumed (none): my choice |
| D11 | unknown plant / status | Decision on errors 11 | 2 | assumed (none): my choice |
| D12 | duplicate plant / message | Handling of duplicate name | 2 | assumed (none): my choice |
| D13 | empty list / output content | Handling of empty list | 2 | assumed (none): my choice |
| D14 | interval / default | Handling of the default interval | 2 | assumed (none): my choice |
| D15 | late watering / status | Handling of late watering | 2 | assumed (none): my choice |
| D16 | command / status | Handling of exit status | 2 | assumed (none): my choice |
| D17 | time zone / default | Handling of time zone | 2 | assumed (none): my choice |
| D18 | messages / message | Wording of messages | 1 | assumed (none): my choice |
| D19 | colour / default | No colour | 1 | assumed (none): my choice |

## Clarifications
Queue: D1 (3, all, none), D2 (3, all, none), D3 (3, all, none), D4 (3, all, none), D5 (3, all, none), D6 (3, all, none), D7 (3, all, none), D8 (2, some, none), D9 (2, some, none), D10 (2, some, none), D11 (2, some, none), D12 (2, some, none), D13 (2, some, none), D14 (2, some, none), D15 (2, some, none), D16 (2, some, none), D17 (2, some, none)
### Round 1 (2026-01-10)
- Q1 [command / name, D1]: What is the command called?
  A: "a"
- Q2 [plant / name, D2]: How is a plant named?
  A: "a"
- Q3 [reminder / input form, D3]: What is when measured by?
  A: "a"
- Q4 [record / stored place, D4]: Where is the record stored?
  A: "a"
- Q5 [record / stored shape, D5]: In what format is it stored?
  A: "a"
Shown: D8, D9, D10, D11, D12, D13, D14, D15, D16, D17, D18, D19

### Round 2 (2026-01-10)
Queue 2: D6 (3, all, none), D7 (3, all, none)
- Q6 [reminder / output content, D6]: Does the tool notify or only list?
  A: "a"
- Q7 [plant / lifetime, D7]: What does removing a plant do?
  A: "a"
Shown: none

## Behaviour

The commands behave as the decisions above say.
