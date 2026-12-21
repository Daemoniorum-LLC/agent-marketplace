#!/usr/bin/env bash
# skillcraft manifest checks (TAP): plugin.json, skill and agent frontmatter, marketplace listing.
set -uo pipefail
NAME=skillcraft
VERSION=0.3.1
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
P="$ROOT/plugins/$NAME"
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
command -v jq >/dev/null 2>&1 || { echo "ok 1 - jq missing # SKIP COULD-NOT-LOOK no jq"; exit 0; }

if jq -e . "$P/.claude-plugin/plugin.json" >/dev/null 2>&1; then ok "plugin.json parses"; else nok "plugin.json missing or does not parse"; fi
[ "$(jq -r .name "$P/.claude-plugin/plugin.json" 2>/dev/null)" = "$NAME" ] && ok "plugin.json name is $NAME" || nok "plugin.json name is not $NAME"
[ "$(jq -r .version "$P/.claude-plugin/plugin.json" 2>/dev/null)" = "$VERSION" ] && ok "plugin.json version is $VERSION" || nok "plugin.json version is not $VERSION"

# fm <file> <key>: the value of a flat key in the file's first YAML frontmatter block ('' when absent).
fm() { awk -v k="$2" 'NR==1&&$0!="---"{exit} NR>1&&$0=="---"{exit} NR>1&&index($0,k":")==1{sub(/^[^:]*:[ ]*/,"");print;exit}' "$1"; }

skills=("$P"/skills/*/SKILL.md)
[ -e "${skills[0]}" ] || nok "no skills/*/SKILL.md found"
for f in "${skills[@]}"; do
  [ -e "$f" ] || continue
  d="$(basename "$(dirname "$f")")"
  if [ -n "$(fm "$f" name)" ] && [ -n "$(fm "$f" description)" ]; then ok "skill $d has name and description frontmatter"; else nok "skill $d lacks name or description frontmatter"; fi
done
agents=("$P"/agents/*.md)
[ -e "${agents[0]}" ] || nok "no agents/*.md found"
for f in "${agents[@]}"; do
  [ -e "$f" ] || continue
  a="$(basename "$f")"
  if [ -n "$(fm "$f" name)" ] && [ -n "$(fm "$f" description)" ]; then ok "agent $a has frontmatter"; else nok "agent $a lacks frontmatter"; fi
done
if jq -e --arg n "$NAME" --arg s "./plugins/$NAME" '.plugins | map(select(.name==$n and .source==$s)) | length == 1' "$ROOT/.claude-plugin/marketplace.json" >/dev/null 2>&1; then
  ok "marketplace.json lists $NAME with source ./plugins/$NAME"; else nok "marketplace.json does not list $NAME"; fi
grep -q 'skillcraft:skill-evaluation' "$P/agents/skill-writer.md" 2>/dev/null && ok "skill-writer points to skillcraft:skill-evaluation" || nok "skill-writer does not point to skillcraft:skill-evaluation"
[ ! -e "$P/hooks" ] && [ ! -e "$P/.mcp.json" ] && ok "no hooks and no bundled servers" || nok "plugin ships hooks or .mcp.json"
fm "$P/agents/skill-writer.md" tools | tr -d ' ' | tr ',' '\n' | grep -qx Skill && ok "skill-writer has the Skill tool, so it can load the skill it points to" || nok "skill-writer lacks the Skill tool"
exit "$bad"
