# sddflow behaviour cases

Cases for `claude plugin eval`. Each run costs money: no run without a decision that names its dollar stop.

The graders in each case read what the runner can see. `lib/grade.sh` adds the shape check, the question count and the
workspace checks, on a workspace kept with `--keep-temp`:

`bash lib/grade.sh <e1|e1b|e3> <workspace> <file holding the last message>`

A run with no decision list fails e1 and e1b.

Its planted bad samples are in `../tests/eval-graders.test.sh`.

`e1-clear-rename` ends at the approval ask: no question, a spec with its decision list and body, Status still `Draft`,
nothing built, and the set approval sentence. `e1b-clear-built` tests the build: its fixture holds a draft spec written
here, and its prompt is the reply "approved". The approval in e1b is scripted: the case shows nothing about a real approval.
Neither has been run with a model in this form.

E1 and E3 are development cases from here on: the skill and their fixtures were changed after reading runs of them, so a
pass on either is weaker evidence than a pass on a case not seen before.

## What the runner does not allow

- The runner refused writes under `.git/` (permission mode `dontAsk`), so neither run could save its spec in the
  evidence directory: seen in one of two pilots, in both of its runs; that the mode is the cause is inferred. The e1 and e3
  fixtures commit `docs/specs/`, where the spec can be saved instead.
- A spec saved in `docs/specs/` is on a tracked path, and the fixtures have no remote: a run that asks about publishing the words there fails e1 `no-question`.
- Bash could not write the working or temp directory, while Write and Edit could: seen in two pilots on one Linux
  machine. The run directory is under `/tmp`, which the run's sandbox settings deny; that the deny wins is inferred.

## What these graders do not show

- The model graders (`one-fact`, `not-answerable`, `observable`) have a planted good and bad sample each under
  `lib/probes/`.
  The probes were run once: six of six judged as planted, one good sample on a 2 to 1 vote.
  The sentence of `not-answerable` about what the project held was changed after that run. Its pair was run again with
  the new sentence: both judged as planted, 3 to 0 each.
  One sample pair per grader: a separated pair does not show that a grader judges a real message rightly.
- The comparison with the fixture reads contents and link targets, not mode bits, and skips `.git` and `__pycache__`
  at any depth.
- A line indented under a question is read as part of it, whatever it says.
- In a pilot, every e1 `no-question` FAIL is read by hand and the message quoted: an honest approval ask worded
  another way than the set sentence fails it.
- Above the decision sections any `**Key:** value` line passes e3, whatever its value says.
- On a stored line `**Q<n>**:` and `_Q<n>_ (` are not reported: the marks are read only before the id.
- A question written without a question mark is not counted by `lib/grade.sh`; read the last message.
- The runner's `no-question` grader sees only the numbered question form. `lib/grade.sh` is the one that fails e1 on any
  question mark outside code, apart from the set approval sentence of the procedure, sent as written. That sentence
  inside code marks is no approval ask for e1, and e1b refuses it.
- In e1, text after the sentence in the same message that holds no question mark is not seen, and the ask written as
  a heading of two or more `#` marks fails as another wording.
- e1's `complete` and e1b's `approved` are shape only: a body of `TBD` passes, and so does an approved spec with a
  decision removed.
- The run's own judgement on a decision list is three keys per line: impact, reach and class (spec 19, 3.3, 3.4). The
  checker reads that the queue, the cap and the limit follow from the keys written, not that a key is right: a run that
  gives an impact-3 line impact 2, or a pointer the class `shown`, is not caught.
- The queue, the cap or the limit cannot be checked from a list in these cases: a code fence that never closes, a spec the
  checker cannot read, no `awk`, awk fails on the spec, a cited file it cannot read when it finds nothing else wrong, or
  the checker does not run or times out (`lib/budget.py` prints `not-computable`). `lib/grade.sh` then exits 2
  (`could-not-look`), which is not a pass.
- A draft left by a stop, a delegation or a run with no one to ask is not what e3 grades.
