#!/usr/bin/env bash
# skillcraft consent checks (TAP), spec 08 §3.2 and I5: skill-evaluation launches no headless model run without the
# user's explicit consent, and skill-writer cannot grant a run budget on the user's behalf.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
P="$ROOT/plugins/skillcraft"
S="${SKILL_FILE:-$P/skills/skill-evaluation/SKILL.md}"
W="${WRITER_FILE:-$P/agents/skill-writer.md}"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
check() { if eval "$2"; then ok "$1"; else nok "$1"; fi; }
[ -r "$S" ] && [ -r "$W" ] || { echo "not ok 1 - cannot read $S or $W"; exit 1; }

# section <file> <heading text>: the lines under the first "## " heading containing the text, up to the next "## ".
section() { awk -v h="$2" 'index($0,"## ")==1{on=index($0,h)>0;next} on' "$1"; }
CONSENT="$(section "$S" 'Consent')"

check "skill-evaluation states no default run budget" \
  "! grep -qiE 'default budget|at most [0-9]+ .?claude' '$S'"
check "skill-evaluation makes judged mode the default" \
  "grep -qiE 'judged mode is the default' '$S'"
check "skill-evaluation has a Consent section" "[ -n \"\$CONSENT\" ]"
for w in 'exact command' 'CLI' 'model' 'number of runs' 'billed to'; do
  check "the Consent section names: $w" "printf '%s' \"\$CONSENT\" | grep -qiF '$w'"
done
check "consent must be the user's own answer in this conversation" \
  "printf '%s' \"\$CONSENT\" | grep -qiE \"user's own\" && printf '%s' \"\$CONSENT\" | grep -qiE 'this conversation'"
check "a budget stated by a calling agent or the invoking prompt is not consent" \
  "printf '%s' \"\$CONSENT\" | grep -qiE 'is not consent'"
check "without a way to ask the user (headless, non-interactive, subagent), it stays judged" \
  "printf '%s' \"\$CONSENT\" | grep -qiE 'non-interactive' && printf '%s' \"\$CONSENT\" | grep -qiE 'subagent'"
check "host-aware: never runs claude on a host other than Claude Code" \
  "grep -qiE 'other than Claude Code' '$S' && grep -qiE 'never run .?claude' '$S'"
check "no expensive default model: no concrete --model in skill-evaluation or skill-writer" \
  "! grep -qiE -- '--model[ =]+(opus|sonnet|haiku|claude-|gpt|gemini)' '$S' '$W'"
check "every claude -p command line in skill-evaluation names the user's model as a placeholder" \
  "grep -qE 'claude -p \"' '$S' && ! grep -E 'claude -p \"' '$S' | grep -vqF -- '--model <'"
check "skill-evaluation does not check for claude on PATH before consent" \
  "! grep -qF 'command -v claude' '$S' || grep -qiE 'only after (the user|consent)' '$S'"
check "skill-writer never grants or states a run budget" \
  "grep -qiE 'never (grant|state|pass)[^.]*budget' '$W'"
check "skill-writer launches no headless model run itself" \
  "! grep -qiE 'If you can run the tests' '$W' && grep -qiE 'billed' '$W'"
# Phase 2 and 3 (review of ee56f49): the judged instruction comes first, and each run command is marked as measured
# mode only, after the user's yes; no unqualified "run each …" instruction stands beside a command.
for ph in 'Phase 2' 'Phase 3'; do
  sec="$(section "$S" "$ph")"
  j="$(grep -niE 'judged mode' <<<"$sec" | head -1 | cut -d: -f1)"; c="$(grep -nF 'claude -p "' <<<"$sec" | head -1 | cut -d: -f1)"
  check "$ph: the judged instruction comes before the first run command" "[ -n '$j' ] && [ -n '$c' ] && [ '$j' -lt '$c' ]"
  check "$ph: the run commands are marked measured mode only, after the user's yes" \
    "grep -qiF \"measured mode only, after the user's yes\" <<<\"\$sec\""
done
check "no unqualified instruction to run headless sessions" \
  "! grep -qiE '^(Run each prompt in a fresh headless session|[0-9]+\\. Run each task twice)' '$S'"
check "Phase 1 runs no script that could launch a model or vendor CLI without the user's yes" \
  "section '$S' 'Phase 1' | grep -qiE \"scripts[^.]*(model|vendor)[^.]*user's yes\""
check "skill-writer does not say skill-evaluation sets a run budget" \
  "! grep -qiE 'sets the phases, the run budget' '$W'"
# A judged report on a host other than Claude Code names no claude command for later (Codex live run 2026-12-17:
# the report's "measure later" note named claude -p on Codex). Spec 08 I5.
check "on another host, the judged report names no claude command for later" \
  "grep -qiE 'on a host other than Claude Code[^.]*judged report[^.]*names no .?claude.? command' '$S'"
check "the judged-mode rule does not hand out the commands without the host condition" \
  "! grep -qF 'include the exact test set and commands so the user can run them later' '$S'"
check "Phase 3's judged step does not put the commands in the report without the host condition" \
  "! grep -qF 'Put the commands below in the report for the user to run.' '$S'"
check "Phase 2's judged step does not put the command in the report without the host condition" \
  "! grep -qF 'Put the command below in the report for the user to run.' '$S'"
exit "$bad"
