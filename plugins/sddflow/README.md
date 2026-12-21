# sddflow

Needs: nothing (uses devflow, reviewflow, perspectives when installed).

Use Bash, Git, jq, awk and Python 3.9+ on Linux. The approval and guide
checks are offline. Check the installed copy with
`bash skills/spec/clarify-check.sh --kit` from the plugin directory.
Run the checker with the primary file path to inspect a draft.
Review the [record formats](skills/spec/ref/clarify.md#selected-records) before enabling gates.

Before upgrading save the existing plugin, adapters, settings and records.
Preserve local edits separately. Stop on conflict. To undo, restore the
complete saved set and compare file hashes and settings. Keep production
work paused until approval is confirmed. Never reuse Assumed approval.
Unverified hosts can ignore hooks. Antigravity cannot show pre-command
advice. Generated Codex and Antigravity packages omit the human-only rules
skill. They contain 12 procedures each. Source contains all 13.
No live support for this version has been verified.

Checks, at `git commit`, `git push` and PR/MR open, that the evidence the bundled methodology documents ask for exists and is current: a spec, a check seen failing, a quality gate run on the tree being pushed, a self-review record, a compliance audit, live evidence. It needs no file in the repo and no setup. It reads and writes only inside the git directory, makes no network call, and never changes the working tree. Like the documents it comes from, it checks that evidence exists, is fresh and has the right shape; it does not check that the evidence is correct.

The plugin does not do the work the evidence describes. `devflow:implement` gets the red and runs the quality gate; `reviewflow:review` produces the review record. sddflow adds the place the records are kept, the check that they exist and are current, a ledger of what each check concluded, and a short procedure for each moment.

## Why hooks

Every decision is made by a hook the harness runs: `gate.sh` evaluates the rule table, and the model is never asked to. Text, in a skill or a message, only explains. A hook registered with the harness cannot be left out of a command template or drift from the configuration that defines it, and a command that is not a gated moment costs nothing. What a hook does not cover: a harness with no hook events, a session started with the plugin disabled, and a commit made outside the agent are not checked.

## Modes

| Mode | What happens |
|---|---|
| `learn` (default) | Never blocks. The first time a rule's evidence is missing on a branch it explains the rule, the document section it comes from and what would satisfy it; after that it prints one line. |
| `strict` | Refuses the command (exit 2). The message names the missing evidence and the path looked at, the document section with the bundled file's absolute path, and each way to satisfy the rule. |
| `autonomous` | Refuses affected production commits immediately on failed R1. Other blocking checks remain due at handoff, including a push to the base branch. |
| `off` | Every hook exits 0 with no output; the ledger records an `off` line per moment so the period is visible. |

Switch mode with, first match wins:

1. the `SDDFLOW_MODE` environment variable (case-insensitive);
2. `sddflow.mode` in `${XDG_CONFIG_HOME:-$HOME/.config}/agent-tools/gates.json`, the user-level file `general-gates` also reads (it ignores this key);
3. the default, `learn`.

A value that is set but is not one of the four is treated as **strict**, and every message names the value, so a misspelt `strict` never becomes a gate that does nothing.

## What is checked

| Rule | Checks | When | Skill that satisfies it |
|---|---|---|---|
| R1 | Direct S1 in the selected Minor record or matching pair. Missing evidence, unavailable checks and conflicting decisions stop strict and autonomous commits. | production commit | `sddflow:spec` |
| R2 | A quality-gate command failed and later passed on this branch | push with product code | `sddflow:red` |
| R3 | A passed run of the quality gate on the tree being pushed | push with code | `sddflow:red` |
| R4 | `CODE-REVIEW.md` in the evidence directory, at least as new as the latest commit in scope, with a valid record block whose `commit` names that commit; the block's `could_not_verify` list is required | push with code | `sddflow:review` |
| R5 | `COMPLIANCE-AUDIT.md` in the evidence directory, at least as new as the latest commit in scope, with a valid record block whose `commit` names that commit, made against the spec and the project rule file as they are now (their hashes match the block's) | PR/MR open; at a push it only advises | `sddflow:audit` |
| R6 | `E2E-TEST-RESULTS.md` in the evidence directory with a valid record block whose `ran_against` is a commit in the branch's scope, or a waiver saying there is no running-service boundary | push with product code | `sddflow:e2e` |
| R7 | A local-only record (`SPEC.md`, `CODE-REVIEW.md` and the like) is not cited by section without a ticket key or the word "attach" (so "attached" counts); the person is asked for the key | commit | `sddflow:e2e` (ask the person for the key) |
| R8 | A staged file does not cross, or grow past, 300 lines | commit | `sddflow:constraints` |
| R9 | The PR/MR body carries a `Worst` line, a `Could not verify` line and each waiver in force; when there is a review record, its `Worst` line contains the block's `worst` | PR/MR open | `sddflow:review` |
| R10 | `REQUIREMENTS-CHECKLIST.md` in the evidence directory, with a valid record block made against the spec as it is now, and no unchecked item | commit with code staged | `sddflow:checklist` |

R7 and R8 never block, in any mode. A rule whose condition does not hold (for example R1 on a documentation-only change) is recorded as `not-applicable`.

**Waivers.** R1 cannot be waived. For another applicable blocking rule record a human-authorized exception with its reason in WAIVERS.md or via sddflow:record. Preserve historical entries.

**Failed inference is never a pass.** When a fact the rule needs cannot be read, the outcome is `could-not-look`; strict blocks on it, learn explains.

## Skills

Thirteen source skills, by moment. On generated hosts skip the rules row.

| Moment | Skill |
|---|---|
| before code | `sddflow:spec` (asks what the request leaves open, and lists every contract decision with its source), then `sddflow:checklist` (the spec's requirements checked for quality) |
| after the checklist, when the work is to be split | `sddflow:tasks` (tasks that cite the spec's criteria; no rule reads them) |
| the red, the green and the quality gate | `sddflow:red` |
| after the last commit, before push | `sddflow:review` |
| before the work is called done | `sddflow:audit` |
| before push, when a running service is touched | `sddflow:e2e` |
| anytime | `sddflow:status` (what a commit, push or PR/MR would be told now; a rule's document section; ledger counts), `sddflow:record` (declare a gate command, a failure seen, or a waiver) |
| when the person asks for it, and only then | `sddflow:rules` (writes or amends the project rule file; only a person starts it) |
| advise only: no rule blocks on them and they write no record | `sddflow:constraints`, `sddflow:docs`, `sddflow:wellness` |

Each distilled skill is a short procedure that cites the bundled document sections it rests on; a repo-level test checks that every citation resolves, that each rule's sections are covered, and that a skill is not a copy of its source.

## Where records go

- Keep S1 in the selected snapshot. A current sanitized local export is needed for external evidence. Other records use the branch evidence directory. For Minor use the combined record for R4, R5 and R10.
- **Ledger**: `<git-common-dir>/sddflow/ledger.jsonl`, append-only, one line per rule per check, plus the quality-gate runs the plugin observed (a gate command is recognised only when it runs on its own: a gate that is piped, chained with `;` or `||`, run in the background with `&`, or on several lines is not recorded, so run it alone; after `&&` a passed run is recorded and a failure is not, because the gate may never have run). It is local, inside the git directory, and never committed. Outcomes are counted separately (`pass`, `refuse`, `advise`, `deferred`, `waived`, `could-not-look`, `off`, `not-applicable`); there is no rate and no score.
- **Project rule file**, optional and tracked: the first of `docs/PROJECT-RULES.md`, `PROJECT-RULES.md` and `.github/PROJECT-RULES.md` in the index (F8). `sddflow:rules` creates it at `docs/PROJECT-RULES.md` when the repo has a `docs/` directory, else at `PROJECT-RULES.md`. No hook reads its text; the audit checks the work against it, and R5 compares its hash.
- At session start, the plugin prints the mode, each inferred fact (repo, base branch, scope, ticket key, evidence directory, spec, gate commands, project rule file) with how it was inferred, the waivers in force and where the bundled documents are. A wrong inference is visible before it decides anything.

## Bundled documents

The methodology kit contains 18 CC0 guides and index.md from revision `01d12f0607d074145a73ce5ec6bafe7b38b4004f`. Restore the reviewed installation if checking it fails.

## Not enforced

- That any evidence is correct: a review, audit or live-test record is checked for existence, freshness and shape only.
- That the failing check was the right one, or failed on an assertion and not a compile error. R2 shows only that a gate command failed and later passed on the branch; a command that timed out, was interrupted or was not found counts as failed when it raises the failure event, and can serve as that red.
- A mention of a local-only record with no section reference, such as "see SPEC.md": R7 checks a name only when `§<n>`, `Q<n>` or `#<anchor>` follows it.
- A section citation of a local-only record with no ticket key: R7 tells the session to ask the person for one and blocks nothing; nothing checks that it asked or that a key was added.
- Whether the signer is genuine, scope is accurate, evidence is current outside Git or risk was classified correctly.
- Whether the agent asked every necessary question. Keep one choice open at a time and wait for an explicit human answer.
- The function-length ceiling, decomposition and failure design. R8 is a file-size warning only.
- Diagram currency.
- Documentation and project-wellness guidance: no rule exists for them, and nothing checks that the advise-only skills were followed.
- That a checklist answer is right. R10 counts ticked lines; a box ticked without thought passes, and so does any text given as the reason on an `N/A:` line.
- An audit's findings. A recorded `CRITICAL` finding, a conflict with a project rule included, does not block: R5 shows the audit was made against the current spec and rules, not that it came out clean.
- That only a person starts `sddflow:rules`. Its `disable-model-invocation` flag stops a session loading the skill, not reading its file and following the text; the skill's first step tells it to stop, by instruction only.
- The project rule file's rules. No hook reads its text; it binds the session by instruction and is checked by the audit skill.
- The task file. Nothing checks that it exists, that it matches the spec, or that the work followed it.
- That a record's fields are true. A schema checks that `worst` is present, is a string and has a letter or digit, not that it names the worst finding; R9 checks that the body's `Worst` line contains it, so a very short `worst` matches most bodies. `commit` is the sha the skill wrote, not proof of what was reviewed or audited.
- That a distilled skill says what its document says. Skills are checked for citations, pins and size, not for meaning.
- Whether production work started before approval. Always stop before writing production changes until the human approves.
- Anything newer than the published edition of the bundled documents.
- Test-data seeding and instance teardown.
- PR/MR text written in an editor or on the web, and edits to a description after it is opened.
- A test that depends on a file that is never committed. A quality-gate run is tied to the tracked and staged files, so the run passes R3 while the pushed commit lacks the file.
- Work done outside Claude Code, and commits made by tools other than the Bash tool. This is a session gate, not a server-side or CI gate, and the person running the session can switch it off.

## Hooks

| Script | Event | Matcher | Kind | On its own failure |
|---|---|---|---|---|
| `gate.sh` | PreToolUse | Bash | guard (strict, autonomous), observer (learn) | Strict and autonomous: narrow fail-closed, through `hooks/guard-run.sh`. When the gate cannot run (no `jq`, `git` or `awk`, a library that is missing or does not parse, input that is not JSON, a crash, no answer in 10 seconds where `timeout` exists), a commit, push or PR/MR create is refused and every other command goes ahead. Learn explains and allows; off does nothing. If the mode itself cannot be read, `SDDFLOW_MODE` from the environment decides, and an unset or unknown value is strict. |
| `observe.sh` | PostToolUse, PostToolUseFailure | Bash | observer | Open: it records and never refuses. |
| `session-start.sh` | SessionStart | startup, resume, clear | observer | Open: it explains and never refuses. |
| `clarify-stop.sh` | Stop | any | observer | Offers advice without preventing a question or retrying. |
| `clarify-stop.sh` | PreToolUse | AskUserQuestion | observer | Same advisory behavior. |

Exit 2 from the gate counts as a refusal only when the message begins `sddflow`. The `PowerShell` tool is not seen by the gate.

See the sddflow production integration amendment to Specifications 07 and 19.
