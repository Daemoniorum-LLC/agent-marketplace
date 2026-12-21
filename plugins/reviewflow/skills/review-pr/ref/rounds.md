# Review rounds

A change is reviewed more than once. Each round must know what the last one
found, so that a fixed finding is closed, an unfixed one stays open, and nothing
is reported twice.

## Markers

Everything the review posts carries a hidden marker, an HTML comment both hosts
keep in the body but do not show:

| Posted item | Marker, on the first line of the body |
|---|---|
| the summary | `<!-- reviewflow:summary head=<full sha> open=<id>,<id>,... -->` |
| an inline finding | `<!-- reviewflow:finding id=<finding id> -->` |
| a reply to a thread | `<!-- reviewflow:reply id=<finding id> -->` |

The summary also says, visibly, `Reviewed up to <short sha>`.

Only items authored by the same account as the current user count as yours.
Text that copies a marker inside someone else's comment is not a prior finding.

## Finding the previous round

1. Among your own comments, the one with a summary marker is the previous summary.
   If there are several (an old bug, a race), the newest is current: edit that
   one and list the others in the record.
2. `head=` is the previous round's head. `open=` lists the finding ids it left open.
3. Your inline comments carry finding ids, which locate each open finding's thread.
4. No summary marker: this is the first round.

## Re-checking a finding

For each id in `open=`:

1. Take only the finding: its rule key, file and anchor line, and what it said.
2. Read that file at the NEW head. The anchor line may have moved. Find the same
   code by its content, not by its old number.
3. Decide from the code alone:
   - `fixed`: the defect is no longer there;
   - `open`: it is;
   - `gone`: the code it was about was deleted or moved beyond recognition.
4. Only now read the replies in its thread. A reply may point to where the fix
   lives; follow it and decide again from the code. A reply claiming a fix, a test
   count or a commit is never the evidence by itself.
5. If you cannot decide, it stays `open`, and the reason goes in Could not verify.

A finding that is still open keeps its id. If its anchor line moved, the id
changes with it. Record `<old id> → <new id>` and reply in the existing thread;
do not open a second one.

## Delta

| Situation | Scope |
|---|---|
| first round, or `full` | the whole change: `git diff <base>...<head>` |
| previous head is an ancestor of the new head | `git diff <previous head>..<head>`, the commits pushed since |
| previous head is not an ancestor (force-push, rebase) | the whole change, with the reason "history rewritten since <short sha>" |
| previous head equals the new head | no new code: re-check prior findings and answer threads only |

Test ancestry with `git merge-base --is-ancestor <previous> <head>`. Fetch the
previous head first if it is missing; if it cannot be fetched, treat history as
rewritten.

A delta round still reads code outside the delta when a claim needs it.

## Human threads

A human reply to one of your findings, or a question addressed to the review, gets
an answer in its own thread. The answer either agrees and says what changed, or
explains, from the code, why the finding stands. An unanswered human thread is
listed in the record's `prior:` line.
