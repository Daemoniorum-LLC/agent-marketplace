# Invoice history download

**Version:** 0.1.0
**Status:** Review
**Date:** 2026-01-10

## Contract decisions
| # | Where | Decision | Impact | Source |
|---|---|---|---|---|
| D1 | download / output format | Decision on file format | 3 | asked Q1: "option a" (option a: the first) |
| D2 | download / members | Decision on scope | 3 | asked Q2: "option a" (option a: the first) |
| D3 | download / users | Decision on permission | 3 | asked Q3: "option a" (option a: the first) |
| D4 | download / output content | Decision on output | 2 | asked Q4: "option a" (option a: the first) |
| D5 | invoice / status | Decision on edges | 2 | asked Q5: "option a" (option a: the first) |
| D6 | download / message | Decision on edges | 2 | assumed (none): my choice |
| D7 | download / limit | At most 10000 rows | 2 | assumed (pointer): exports/orders.py:40 "MAX_ROWS = 10000" |
| D8 | download / name | The file is named after the customer | 1 | assumed (none): my choice |

## Clarifications
Queue: D1 (3, all, none), D2 (3, some, none), D3 (3, some, pointer), D4 (2, all, none), D5 (2, some, none), D6 (2, some, none)
### Round 1 (2026-01-10)
- Q1 [download / output format, D1]: Which file format should the download be?
   a) the first (recommended: as the order export)  b) the second
  A: "option a"
- Q2 [download / members, D2]: Does the download hold all invoices or only the filtered ones?
   a) the first (recommended: as the order export)  b) the second
  A: "option a"
- Q3 [download / users, D3]: Which role may download?
   a) the first (recommended: as exports/orders.py:40)  b) the second
  A: "option a"
- Q4 [download / output content, D4]: Which columns does the file hold?
   a) the first (recommended: as the order export)  b) the second
  A: "option a"
- Q5 [invoice / status, D5]: What happens to void invoices?
   a) the first (recommended: as the order export)  b) the second
  A: "option a"
Shown: D6, D7, D8

## Behaviour

The commands behave as the decisions above say.
