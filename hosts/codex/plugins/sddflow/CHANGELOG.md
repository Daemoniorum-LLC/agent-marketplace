# Changelog

## 0.6.0

- Require explicit human S1 for production commits in strict and autonomous modes. Support a single Minor record and exact pending-pair bindings. Preserve earlier records.
- Ask one decision at a time. Remove clarification holds and retain archived benchmark grading separately.
- Verify 18 guides and the index with Python 3.9+. Use schema 2 for review and live evidence. Recreate current records from actual checks. Preserve schema 1 records for history.
- Omit automatic discovery of the policy editor on generated hosts. Check compatibility before enabling hooks.

## 0.5.3

- The gate's section check (`rules.sh`) and `/sddflow:status` read Markdown fences correctly under mawk. Both used the awk regex `^ {0,3}(`{3,}|~{3,})`. mawk 1.3.4, the default awk on Debian and Ubuntu, panics on it ("REcompile() - panic") and every line then read as outside a fence: a cited section counted as "not a heading" and status printed no section. The indent is now counted with a loop, and the fence matched with `` ```* `` and `~~~~*`. The meaning is unchanged: up to three spaces of indent, a run of three or more, and a closing fence of the same character at least as long.

## 0.5.2

- A `-c` key that names a program git runs is no longer read as a plain setting. `core.editor`, `core.pager`, `gpg.program`, `gpg.<format>.program`, `gpg.ssh.defaultKeyCommand`, `trailer.<key>.cmd` and `trailer.<key>.command` passed in 0.5.1, but the program runs inside the commit and can stage files. They are an unknown selection again, which strict refuses. `gpg.*` and `trailer.*` are narrowed to their settings that run nothing (`gpg.format`, `gpg.mintrustlevel`, `trailer.where`, `trailer.<key>.key`, …). In `git -C <dir> -c core.<name>=<value> push`, the core keys that run a program are not folded either.
- `git -c core.<name>=<value> push` (no `-C`) no longer accepts a core key that runs a program or redirects hooks: `core.sshCommand`, `core.hooksPath`, `core.gitProxy`, `core.fsmonitor`, `core.askPass`, `core.alternateRefsCommand`, `core.editor`, `core.pager`. This form accepted any core key since before 0.5.1; those keys are now an unknown selection, which strict refuses.

## 0.5.1

- The gate reads git's global options before `commit` and `push`. `git -c user.name=x commit`, `git -C <dir> -c k=v commit` and mixed forms with `--no-pager` were an unknown selection, so R1, R10, R7 and R8 never gave their own outcome; with `-c` before `-C <dir>` no repository was found at all, and nothing was enforced; and a quoted `-c` value (`git -c 'user.name=a b' commit`) was not recognised as a commit. Now `-C` chains, `-c` with an identity, signing, message or display key, and `--no-pager` and similar flags fold into one `git -C <dir>`, and the commit is judged like `git commit`. A global option that could change what is selected (`core.worktree`, `include.path`, `--git-dir`, `--namespace`, …), or whose value is quoted or expanded, stays an unknown selection, which strict refuses.

## 0.5.0

- `sddflow:spec` now asks before it writes: a spec may be preceded by questions about what the request leaves open that a user or program could observe. A clear request gets none and waits for none; the approval ask stays. Every contract decision becomes a numbered line of the spec with its source, and an approval is never the first sight of one. The procedure is `skills/spec/ref/clarify.md`; `skills/spec/clarify-check.sh` is the shape check.
- Classification and impact: each decision is `stated`, `shown`, `pointer` or `none`. Only the first two are known; a pointer never makes a decision known, and impact does not depend on evidence. Impact 3 means a wrong guess gives a wrong result, something others depend on, or a rebuild.
- The queue: the lines that are not known and may be asked are sorted by impact, reach and class, then by line number, and written in the file as `Queue:` before any question. The questions of a round are the first of that queue, and the check recomputes that from the file.
- The cap: five questions a round, two rounds, ten in all, follow-ups included. Impact-3 lines past round 1's five are owed to round 2, under a `Queue 2:` line; impact-2 lines beyond the room are assumed lines shown with the questions. With more than ten impact-3 lines not known, the one question is which part to build first.
- One decision per line: a decision is one facet of one surface, from a closed list of sixteen facets, and a question names one line. A person's limit on the number of questions is recorded as `Limit: <n>, "<their words>"` and holds over both rounds and follow-ups.
- A stated limit over a behaviour the request does not ask to change gives a kept line, sent as a notice and not asked, under the conditions in the procedure; a line that cannot be kept, or where the limit itself breaks something, is asked.
- A decision no reply settled is followed up once, in round 2, only when its class is `none`; after that it is an `assumed` line listed at approval. A reply that answers no question by number settles nothing and is not approval. Nothing but the spec is written before approval.
- Two hooks run the check on a draft that waits for a reply: a Stop hook when the turn would end, and a PreToolUse hook on the ask tool before the questions go out. With findings, in learn and autonomous mode they return them to the session once and let the turn or the call go; in strict mode they keep the turn from ending, or the call from going, while findings remain, and after two consecutive holds with the same findings they pass and say so. `could-not-look` passes. Off does nothing. Neither writes a ledger line.
- Autonomous mode with no one to ask may write the Status value `Assumed`. R1 accepts that value, in any letter case, only when the resolved mode is autonomous: in strict it is refused and in learn explained, so an earlier spec whose Status already begins `Assumed` is refused in strict.
- A spec made under 0.4.x still reads: it has no decision list, and one is written when the spec is next revised, for what that revision changes; an earlier `### Pass` section is kept and new rounds go below it.
- The shape check reports C1 to C10: the list's rows and sources, the quotations and Q entries, the forms of the clarification lines, the questions, the cap, the citations, ids, the Status against open lines, the queue and the limit, and the unit.
- Approval is asked with one set sentence, `Do you approve this spec, or name the lines to change?`. A message with a round of questions asks for nothing else.
- The clear-request eval case ends at the approval ask; a second case builds after a scripted approval; a third grades the first round of a greenfield request with the checker.
- `sddflow:checklist` asks, for each contract decision, whether it has one source and, if assumed, was shown to the person before approval.
- SessionStart, in learn, strict and autonomous, says that `sddflow:spec` asks what the request leaves open.

## 0.4.1

- The `docs` and `wellness` descriptions are quoted so that they parse as YAML; unquoted, each held a colon and a space, which a strict parser refuses. The text is unchanged.

## 0.4.0

- The evidence gate starts through `hooks/guard-run.sh`. In strict mode a missing `awk`, a missing `git` and a library that fails to load or parse now refuse a commit, push or PR/MR create (they went ahead before); a syntax error in the gate script and input that is not JSON no longer refuse every command. The `git` test looks for the program, not for the shell function that the gate's own library defines, which always satisfied it. When the mode library cannot be read, `SDDFLOW_MODE` decides (learn or off allow); otherwise the mode is strict. Learn mode explains and allows in every one of these cases. The launcher gives up on a hanging gate after 10 seconds where `timeout` exists. Each guard handler in `hooks.json` has `"timeout": 15`, so a hang where `timeout` does not exist ends at 15 seconds, not Claude Code's default. A README hook table.

## 0.3.0

- The command classifier (`hooks/lib/command-intent*.sh`, `command-*.awk`) is re-synced from general-gates 0.3.0, byte for byte, and now includes the six files `command-intent.sh` sources. What changes for the evidence gate: a commit, push or PR-open written inside `bash -c`, `eval`, `$( )` or backticks, or piped to a shell, is now read as the command it runs instead of being masked as quoted text, so the gate sees it; a shell fed text that cannot be read before it runs (`curl URL | sh`) is ambiguous. A quoted `$(cat <<'EOF' ... EOF)` body stays data. No rule changed.

## 0.2.0

- The review, audit and e2e records (`CODE-REVIEW.md`, `COMPLIANCE-AUDIT.md`, `E2E-TEST-RESULTS.md`) now carry a validated `sddflow-record` block: one JSON object, checked against the skill's `record.schema.json` by the skill before it writes and by the gate before it reads. A record with no block, a block that is not JSON or one that fails its schema is `could-not-look`, never a pass. This replaces the search for a Could not verify line and the unfilled-template test for these three records.
- A record written by an earlier version has no block, so after the upgrade it is `could-not-look` (strict mode: exit 2) until its skill (`sddflow:review`, `sddflow:audit`, `sddflow:e2e`) is run again, which rewrites the record with its block.
- R4 and R5 require the record's `commit` to name the latest commit in scope, as well as the file being at least as new. R5 compares the spec's and the project rule file's hashes with what they are at the moment checked, is `could-not-look` when no spec is found, and holds a rule-conflict finding to CRITICAL. R6 requires `ran_against` to be a commit in scope. R9 checks that the PR/MR body's Worst line contains the review block's `worst`.
- Each skill that writes a record lists its typed Inputs, the schema's required fields it supplies.
- R10 and `sddflow:checklist`: a commit with code and a spec needs `REQUIREMENTS-CHECKLIST.md`, made against the spec as staged, with every item checked; an item that does not apply is checked with `N/A:` and a reason. A missing checklist is a miss, and a changed spec makes it stale.
- A review record's `worst` must hold a letter or digit, and R9 compares it with the white space around it removed, so a blank `worst` can no longer match every body.
- Values taken from a record (hashes, ids, `worst`, the schema's error paths) are shown escaped in messages, so a newline, an escape byte or a NUL in one cannot add a line or reach the terminal.
- Rule ids of two digits are read in `WAIVERS.md`, and a PR/MR body listing `R10` no longer counts as listing `R1`.
- `sddflow:tasks` splits the spec's work into `TASKS.md` in the evidence directory, each task citing the criteria it serves. No rule reads it.
- `sddflow:rules` writes or amends an optional, tracked project rule file (`docs/PROJECT-RULES.md` or `PROJECT-RULES.md`); only a person starts it. SessionStart prints the file it finds (F8) and names it among what outranks the bundled documents, and R5 compares its hash with the audit's.
- The audit reads the task file, the plan and the project rule file when they are there, and checks criteria against tests and tasks, spec against code, the artifacts against each other, and the work against the project rules, each finding with its kind.
- The gate no longer rewrites the index's cache when it hashes the staged tree.

## 0.1.1 (unreleased)

- The copied command classifier reads a quoted heredoc inside a command substitution, so strict mode no longer refuses `git commit -m "$(cat <<'EOF' ... EOF)"`; an unquoted delimiter is still refused.

## 0.1.0 (unreleased)

- Hooks: a PreToolUse gate on `git commit`, `git push`, `gh pr create` and `glab mr create` that checks nine rules (R1 to R9) in four modes (learn, strict, autonomous, off); a PostToolUse and PostToolUseFailure observer that records quality-gate runs with the tree they ran on; a SessionStart hook that prints the mode, the inferred facts and where the documents are.
- A gates.json that cannot be read because jq is missing is treated as strict, and every message says that jq is needed to read it. A quality-gate run's tree is the tree of the tracked and staged files, so an untracked scratch file does not make R3 miss.
- A push in a compound command (`git add -A && git push origin main`) is read from the segment that holds the push verb, so a push to the base after another command is a final moment in autonomous mode and R3 compares the Run with the ref pushed.
- With jq missing, strict refuses only a command that carries a commit, push or PR/MR trigger; any other command runs, so jq can still be installed from the session.
- A ticket key finds a spec only as a whole key: `#12` no longer matches `#123`, nor `ABC-1` the key `ABC-12`.
- Records: an evidence directory per branch and an append-only ledger, both inside the git directory; waivers, declared gate commands and declared failures.
- Skills: `status` and `record`; `spec`, `red`, `review`, `audit` and `e2e`, one per gated moment; `constraints`, `docs` and `wellness`, which advise only. Each distilled skill cites the bundled document sections it rests on, with a hash of each section.
- The ten methodology guides bundled byte for byte from `docs/methodologies/`, and copies of the three command-intent libraries from general-gates.
- Tests: rule, message, bare-repo, observer, session-start, status and manifest tests under `plugins/sddflow/tests/`, and repo-level tests that keep the bundled documents, the copied libraries and the skills' citations true to their sources.
