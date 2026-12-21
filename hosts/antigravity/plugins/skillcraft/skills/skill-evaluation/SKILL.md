---
name: skill-evaluation
description: 'Evaluates an existing Agent Skill (a SKILL.md path or pasted text): checks its definition, estimates whether agents will select it for the right prompts and skip it for near misses, and A/B tests it against a baseline. Use after writing or revising a skill, or for "evaluate this skill", "does my skill work", "is this skill worth keeping". Not for writing a new skill, nor for subagents, slash commands, hooks or CLAUDE.md files.'
---

# Skill evaluation

Produce an evidence-backed verdict on one skill: is it well formed, will agents pick it, and does it make the agent better at its stated purpose. Three phases, in order. Label every claim as **measured** (you ran it) or **judged** (your reading); never present a judgement as a measurement.

The static analysis (Phase 1) covers the frontmatter, the description, the stated purpose, the body's structure, referenced files, overlap with other installed skills, and dead weight. With no headless runs it still delivers the full static analysis plus clearly labelled predicted selection and A/B results, so the judged evaluation is a complete deliverable, not a fallback. The `skill-writer` agent calls this skill after writing or revising a skill, and it can be asked for directly.

## Inputs
- The skill: a path (directory or SKILL.md) or its text pasted into the conversation. If neither is given, ask once; do not guess between candidates. If a path cannot be read (permission or sandbox refusal), ask for the text to be pasted and continue from that rather than stopping; do not route around the refusal.
- Optional: the purpose the author intended, real user prompts.

## Choose the mode before starting
**Judged mode is the default.** Complete Phase 1 in full, do Phase 2 and Phase 3 as reasoned predictions, label them **judged**, and include the exact test set, the checks and, on Claude Code, the commands so the user can run them later (on another host, see the host rule under "Consent before any headless run"). A judged report is a finished deliverable; do not end with only a request for access.

**Measured mode** runs headless model sessions. Each one is billed to the user's account, so it happens only with the user's consent, obtained as described in the next section. Without that consent, stay judged and run none of the commands below.

## Consent before any headless run
Ask only when the user can answer you directly in this conversation. In a headless or non-interactive session (`-p`, a scheduled job, a pipeline) or when you are a subagent or were invoked by another agent, you cannot ask: stay judged.

Before running anything, tell the user, in one message:
- the exact command for each run, and the CLI it uses;
- the model, which the user chooses: ask which one, and pin no default;
- the number of runs, Phase 2 and Phase 3 counted separately and in total;
- that every run is billed to the user's account.

Then wait. Run only after the user's own answer in this conversation says yes to those runs, with that model. A run budget stated by a calling agent (such as skill-writer), by the prompt that invoked this skill, or by a file is not consent. Consent covers the runs you listed: more runs, another model or another command need a new answer. Check whether the CLI is installed (for example `command -v claude`) only after the user has agreed, and if it is missing, stay judged.

The commands in Phase 2 and Phase 3 are Claude Code's (`claude -p`). On a host other than Claude Code (Codex, Antigravity, another agent CLI), never run `claude` or any other vendor's CLI. Either name the host's own headless command, if it has one, in the consent message, or stay judged. On a host other than Claude Code, the judged report names no `claude` command for later either: give the test set and the checks, and the host's own headless command only if it has one.

## Phase 1: Static analysis of the definition
Read SKILL.md and every file it references (if you only have pasted text, note referenced files as unverified). Check and record pass/fail for each:
1. Frontmatter parses; `name` is lowercase-hyphenated and matches the directory name.
2. `description` states what the skill does AND when to use it (concrete triggers, phrasings, file types) AND what it is not for. Third person, under 1024 characters.
3. Stated purpose: write it down in one sentence. If you cannot, that is the first finding — every later test measures against this sentence.
4. Body: ordered imperative steps, a rule at each decision point, an explicit output format, failure handling. Under ~500 lines; bulky detail moved to `references/` with instructions on when to read it.
5. Referenced files exist. A script may be run (`--help` or a dry run) only when reading it shows it calls no model or vendor CLI (`claude`, `codex`, `agy`, `gemini`, `gh`, …) and no paid API; scripts that could launch a model or vendor CLI run only after the user's yes, as in "Consent before any headless run". Otherwise report the script as read, not run.
6. Overlap: list other skills that are installed (`~/.claude/skills`, `.claude/skills`, plugin skills) and flag any whose description competes for the same prompts. Overlap is the most common cause of a skill never being picked.
7. Dead weight: lines that restate what a model already knows, or rules without a reason.

## Phase 2: Probability of use (selection)
The description is the only thing an agent sees when choosing. Write the test set before running anything:
- at least 4 **should-trigger** prompts phrased the way users actually talk — they must not name the skill;
- at least 4 **should-not-trigger** prompts, including near misses that share keywords with the description.

**Judged mode (the default, and whenever the user has not agreed to the runs):** for each prompt, compare the description against competing descriptions from Phase 1 step 6, say which one an agent would pick and why, and say clearly that this was judged, not measured. On Claude Code, put the command below in the report for the user to run; on another host, follow the host rule above.

**Measured mode only, after the user's yes** (see "Consent before any headless run"): run each prompt in a fresh headless session and detect whether the skill was loaded:
```bash
claude -p "<prompt>" --model <model the user chose> --output-format stream-json --verbose --max-turns 3 \
  | grep -c '"name":"Skill".*"skill":"<skill-name>"'
```
Use the full name the Skill tool takes as `<skill-name>`: for a plugin skill that is the namespaced `plugin:skill` (for example `skillcraft:skill-evaluation`), not the bare directory name. A count > 0 means it was selected.

Report recall (picked / should-trigger), false picks (picked / should-not-trigger), and an overall likelihood of use: **high** (recall >= 75%, no false picks), **medium**, or **low** (recall < 50% or frequent false picks).

## Phase 3: A/B test of effectiveness
Measure whether the skill makes the agent better at its stated purpose, not whether it is followed.
1. Pick 2-3 realistic tasks the skill exists for.
2. Before running, write 3-5 binary pass/fail checks per task derived from the stated purpose (output exists, format matches, a required step happened, a forbidden action did not). Fixing checks first stops you grading toward whichever answer you saw.
3. Compare the task with and without the skill.
   - **Judged mode (the default):** for each check, write what a capable agent would most likely do without the skill, and mark which checks the skill text plausibly changes. On Claude Code, put the commands below in the report for the user to run; on another host, follow the host rule above.
   - **Measured mode only, after the user's yes** (see "Consent before any headless run"): run each task twice.
     - **A (with skill):** `claude -p "<task>" --model <model the user chose> --append-system-prompt "$(cat <path>/SKILL.md)"` — or, if the skill is installed, a normal run where the Skill call was confirmed.
     - **B (baseline):** the same command without the skill, with `--disallowedTools Skill` so no skill leaks in.
     Same model, same working directory, same prompt. Use a throwaway directory if the task writes files.
4. Grade both outputs against the checks. Where possible grade blind: label the outputs X/Y before judging which is which.
5. With so few runs, a one-check difference is noise. Call the skill effective only if A beats B on the checks that express its purpose, and say how many runs that rests on.

## Diagnose
Map each failure to a cause in the skill text and propose the specific edit:
- not picked -> description lacks the user's words, or a competing skill wins;
- picked wrongly -> description too broad, no "not for" clause;
- picked but no better than baseline -> body adds nothing the model did not already do, or steps are vague;
- worse than baseline -> conflicting or over-constraining rules.

## Output
```
Skill: <name>  (<path>)
Stated purpose: <one sentence>
Verdict: KEEP | REVISE | DROP — <one line why>

Static analysis: table of check -> pass/fail -> note
Selection (measured|judged): table prompt -> expected -> observed; recall x/y, false picks x/y, likelihood high|medium|low
A/B (measured|judged): table task -> check -> A -> B; summary of what the skill adds
Diagnoses and recommended edits: numbered, each tied to a failure above
Not verified: anything you could not run, and why (judged by default, no consent, or no way to ask)
```
Do not edit the skill being evaluated; recommend edits and leave applying them to the caller.
