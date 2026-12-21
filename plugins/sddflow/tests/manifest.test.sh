#!/usr/bin/env bash
# The plugin's manifests (spec 3.5.1, 3.5.5, 6): plugin.json and hooks.json parse, the four hook events point at scripts that
# exist, the marketplace lists the plugin, the skills have frontmatter whose name is their directory, `red` names
# devflow:implement and `review` names reviewflow:review, and `rules` can be started only by a person: its frontmatter
# sets disable-model-invocation and its first numbered step begins with the stop sentence (3.10.1, P11). TAP output.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; P="$HERE/.."; ROOT="$P/../.."
command -v jq >/dev/null 2>&1 || { echo "ok 1 - jq missing # SKIP COULD-NOT-LOOK"; exit 0; }
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
is()  { [ "$1" = "$2" ] && ok "$3" || nok "$3: want '$2', got '$1'"; }
is "$(jq -r .name "$P/.claude-plugin/plugin.json" 2>/dev/null)" sddflow "plugin.json parses and is named sddflow"
jq -e . "$P/hooks/hooks.json" >/dev/null 2>&1 && ok "hooks.json parses" || nok "hooks.json does not parse"
is "$(jq -r '.hooks | keys | join(",")' "$P/hooks/hooks.json")" "PostToolUse,PostToolUseFailure,PreToolUse,SessionStart,Stop" "hooks.json has the five events"
for e in PreToolUse PostToolUse PostToolUseFailure SessionStart Stop; do
  c="$(jq -r --arg e "$e" '.hooks[$e][0].hooks[0].command' "$P/hooks/hooks.json")"; s="$(sed -E 's|.*\$\{CLAUDE_PLUGIN_ROOT\}/([^"]*)".*|\1|' <<<"$c")"
  case "$c" in *'${CLAUDE_PLUGIN_ROOT}/'*) [ -f "$P/$s" ] && ok "$e runs $s through CLAUDE_PLUGIN_ROOT, and it exists" || nok "$e runs $s, which does not exist" ;; *) nok "$e does not use CLAUDE_PLUGIN_ROOT: $c" ;; esac
done
is "$(jq -r '.hooks.SessionStart[0].matcher' "$P/hooks/hooks.json")" 'startup|resume|clear' "SessionStart matches startup, resume and clear"
is "$(jq -r '[.plugins[] | select(.name == "sddflow") | .source] | first' "$ROOT/.claude-plugin/marketplace.json" 2>/dev/null)" "./plugins/sddflow" "the marketplace lists sddflow"
for s in status record rules spec checklist tasks red review audit e2e constraints docs wellness; do
  f="$P/skills/$s/SKILL.md"; [ -f "$f" ] || { nok "skill $s has no SKILL.md"; continue; }
  fm="$(awk 'c == 1 && !/^---$/ { print } /^---$/ { c++; if (c == 2) exit }' "$f")"
  [ "$(sed -n 's/^name: //p' <<<"$fm")" = "$s" ] && grep -q '^description: .\{20,\}' <<<"$fm" && ok "skill $s: frontmatter has its name and a description" || nok "skill $s: frontmatter is wrong"
done
for s in spec checklist tasks red review audit e2e constraints docs wellness; do [ -s "$P/skills/$s/sources.txt" ] && ok "skill $s has a sources.txt" || nok "skill $s has no sources.txt"; done
grep -q 'devflow:implement' "$P/skills/red/SKILL.md" && ok "red names devflow:implement" || nok "red does not name devflow:implement"
grep -q 'reviewflow:review' "$P/skills/review/SKILL.md" && ok "review names reviewflow:review" || nok "review does not name reviewflow:review"
for s in status record; do grep -q 'status.sh\|ledger_declare' "$P/skills/$s/SKILL.md" && ok "operating skill $s names the script it runs" || nok "operating skill $s runs nothing"; done
# sddflow:rules: only a person starts it. The flag stops the session loading the skill; the first step stops a session
# that reads the file anyway (3.10.1). The sentence must BEGIN the FIRST numbered step, not merely appear somewhere.
RS="$P/skills/rules/SKILL.md"; STOP='Stop unless the person asked for this skill in this turn.'
rfm="$(awk 'c == 1 && !/^---$/ { print } /^---$/ { c++; if (c == 2) exit }' "$RS" 2>/dev/null)"
grep -qx 'disable-model-invocation: true' <<<"$rfm" && ok "rules: frontmatter sets disable-model-invocation: true" || nok "rules: frontmatter does not set disable-model-invocation: true"
first="$(awk 'c >= 2 && /^[0-9]+\.[[:space:]]/ { print; exit } /^---$/ { c++ }' "$RS" 2>/dev/null)"
case "$first" in "1. $STOP"*) ok "rules: the first numbered step begins with the stop sentence" ;; *) nok "rules: the first numbered step does not begin with the stop sentence: '$first'" ;; esac
# sddflow:audit reads the task file, the plan and the rule file when they are there, and names each finding kind (3.10.4)
AU="$P/skills/audit/SKILL.md"
for w in TASKS.md TDD-ROADMAP.md 'F8 found' untested no-task orphan-task deviation gap contradiction rule-conflict addition 'no task file' 'no project rule file'; do
  grep -qF -- "$w" "$AU" && ok "audit names $w" || nok "audit does not name $w"; done
# sddflow:spec asks on its own and never through devflow's clarify step; the checklist asks about each contract decision
for f in "$P/skills/spec/SKILL.md" "$P/skills/spec/ref/clarify.md"; do
  if [ ! -f "$f" ]; then nok "${f#"$P"/} does not exist"
  elif grep -qF 'devflow:clarify' "$f"; then nok "${f#"$P"/} mentions devflow:clarify"
  else ok "${f#"$P"/} does not mention devflow:clarify"; fi
done
CHK="$P/skills/checklist/SKILL.md"
grep -qF '| contract decision | does it have one source, and has the human resolved each open choice directly? |' "$CHK" && ok "checklist has the contract decision row" || nok "checklist has no contract decision row"
exit "$bad"
