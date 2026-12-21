#!/usr/bin/env bash
# perspectives manifest checks (TAP): plugin.json, exact agent and skill sets, read-only tools, eval layout, marketplace.
# PLUGIN_DIR=<path> points the checks at a scratch copy of the plugin (used for must-fail runs).
set -uo pipefail
NAME=perspectives
VERSION=0.1.0
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
P="${PLUGIN_DIR:-$ROOT/plugins/$NAME}"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
command -v jq >/dev/null 2>&1 || { echo "ok 1 - jq missing # SKIP COULD-NOT-LOOK no jq"; exit 0; }

if jq -e . "$P/.claude-plugin/plugin.json" >/dev/null 2>&1; then ok "plugin.json parses"; else nok "plugin.json missing or does not parse"; fi
[ "$(jq -r .name "$P/.claude-plugin/plugin.json" 2>/dev/null)" = "$NAME" ] && ok "plugin.json name is $NAME" || nok "plugin.json name is not $NAME"
[ "$(jq -r .version "$P/.claude-plugin/plugin.json" 2>/dev/null)" = "$VERSION" ] && ok "plugin.json version is $VERSION" || nok "plugin.json version is not $VERSION"

# fm <file> <key>: the value of a flat key in the file's first YAML frontmatter block ('' when absent).
fm() { awk -v k="$2" 'NR==1&&$0!="---"{exit} NR>1&&$0=="---"{exit} NR>1&&index($0,k":")==1{sub(/^[^:]*:[ ]*/,"");print;exit}' "$1" 2>/dev/null; }

# names <dir> <glob-suffix>: sorted basenames, one per line.
EXPECT_AGENTS="adversarial-reviewer.md architect.md devils-advocate.md optimist.md pessimist.md"
EXPECT_SKILLS="design-review plan-check"
got="$(cd "$P/agents" 2>/dev/null && ls -1 | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//')"
[ "$got" = "$EXPECT_AGENTS" ] && ok "agents/ is exactly the five named agents" || nok "agents/ is not exactly the five named agents (got: ${got:-none})"
got="$(cd "$P/skills" 2>/dev/null && ls -1 | LC_ALL=C sort | tr '\n' ' ' | sed 's/ $//')"
[ "$got" = "$EXPECT_SKILLS" ] && ok "skills/ is exactly design-review and plan-check" || nok "skills/ is not exactly design-review and plan-check (got: ${got:-none})"

# fmok <file> <expected-name>: frontmatter is closed, name equals expected-name, description is a real value.
fmclosed() { awk 'NR==1&&$0!="---"{print 0;exit} NR>1&&$0=="---"{print 1;exit}' "$1" 2>/dev/null; }
fmok() {
  local desc; desc="$(fm "$1" description)"
  [ "$(fmclosed "$1")" = 1 ] && [ "$(fm "$1" name)" = "$2" ] && [ -n "$desc" ] && [ "$desc" != ">" ] && [ "$desc" != "|" ] && [ "$desc" != '""' ]
}

for s in $EXPECT_SKILLS; do
  f="$P/skills/$s/SKILL.md"
  if fmok "$f" "$s"; then ok "skill $s has closed frontmatter, matching name and a description"; else nok "skill $s: SKILL.md missing or frontmatter unclosed, name not $s, or description empty"; fi
  if grep -qiE '^allowed-tools:' "$f" 2>/dev/null; then nok "skill $s declares allowed-tools (skills here take none)"; else ok "skill $s declares no allowed-tools"; fi
done
for f in "$P"/agents/*.md; do
  [ -e "$f" ] || continue
  a="$(basename "$f")"
  if fmok "$f" "${a%.md}"; then ok "agent $a has closed frontmatter, matching name and a description"; else nok "agent $a: frontmatter unclosed, name not ${a%.md}, or description empty"; fi
  extra="$(awk 'NR==1{next} $0=="---"{exit} /^[A-Za-z][A-Za-z-]*:/{split($0,p,":");print p[1]}' "$f" | grep -vxE 'name|description|tools|model|effort|color' | tr '\n' ' ')"
  if [ -z "$extra" ]; then ok "agent $a frontmatter keys are within the allowed set"; else nok "agent $a has frontmatter keys outside the allowed set: $extra"; fi
  t="$(fm "$f" tools)"
  if [ -z "$t" ]; then nok "agent $a has no tools: line (a missing line inherits every tool)"; continue; fi
  badtool=""
  IFS=',' read -ra items <<<"$t"
  for i in "${items[@]}"; do
    i="$(echo "$i" | tr -d '[:space:]')"
    case "$i" in Read|Grep|Glob) ;; *) badtool="$badtool $i" ;; esac
  done
  if [ -z "$badtool" ]; then ok "agent $a tools are within Read, Grep, Glob"; else nok "agent $a has tools outside Read, Grep, Glob:$badtool"; fi
done

for e in design-review-seeded-cache-design plan-check-seeded-migration-plan; do
  d="$P/evals/$e/"
  miss=""
  [ -d "$d" ] || miss="$miss directory"
  for x in case.yaml prompt.md scaffold.sh; do [ -s "$d$x" ] || miss="$miss $x"; done
  ls "$d"graders/*.md >/dev/null 2>&1 || miss="$miss graders/*.md"
  if [ -z "$miss" ]; then ok "eval $e has case.yaml, prompt.md, scaffold.sh and graders"; else nok "eval $e is missing:$miss"; fi
done

if jq -e --arg n "$NAME" --arg s "./plugins/$NAME" '.plugins | map(select(.name==$n and .source==$s)) | length == 1' "$ROOT/.claude-plugin/marketplace.json" >/dev/null 2>&1; then
  ok "marketplace.json lists $NAME with source ./plugins/$NAME"; else nok "marketplace.json does not list $NAME"; fi
exit "$bad"
