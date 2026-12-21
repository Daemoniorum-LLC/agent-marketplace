#!/usr/bin/env bash
# Record schemas (spec 3.9): each skills/*/record.schema.json parses and uses only the keywords of 3.9, walked through
# every nested schema; hooks/lib/schema-check.jq passes a valid record and names the field path of a missing field, a
# wrong type, a value outside an enum and the other failures; an empty could_not_verify/could_not_check passes; the
# block extraction in hooks/lib/evidence.sh reads the last sddflow-record block and fails when there is none; gate.sh
# reads each record's block and never passes one it could not validate (section 5 below). TAP output.
set -uo pipefail
P="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; LIB="$P/hooks/lib"; SK="$P/skills"
command -v jq >/dev/null 2>&1 || { echo "ok 1 - jq missing # SKIP COULD-NOT-LOOK"; exit 0; }
T="$(mktemp -d)" && [ -d "$T" ] && T="$(cd "$T" && pwd -P)" && [ -n "$T" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$T"' EXIT
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
is()  { [ "$1" = "$2" ] && ok "$3" || nok "$3: want '$2', got '$1'"; }
KW='["type","required","properties","additionalProperties","enum","pattern","minLength","items","minItems"]'

# check <schema json> <value json>: the validator's output, compacted; "EXIT <rc>" when it does not exit 0.
check() {
  local out rc
  out="$(jq -cn --argjson schema "$1" --argjson value "$2" -f "$LIB/schema-check.jq" 2>&1)"; rc=$?
  [ "$rc" -eq 0 ] && printf '%s\n' "$out" || echo "EXIT $rc: $out"
}
# verdict <schema> <value>: "true" or "false|<path>:<why>,..." from the validator's output.
verdict() {
  check "$1" "$2" | jq -r 'if .ok == true and .errors == [] then "true"
    elif .ok == false then "false|" + ([.errors[] | "\(.path):\(.why)"] | join(","))
    else "malformed: \(tojson)" end' 2>/dev/null || echo "not JSON: $(check "$1" "$2")"
}

# 1. Every schema parses and uses only the keywords of 3.9, nested ones included. The walk is the test's own, so a
# validator that ignores a keyword cannot hide it.
for s in checklist review audit e2e; do [ -f "$SK/$s/record.schema.json" ] && ok "skill $s has a record.schema.json" || nok "skill $s has no record.schema.json"; done
for f in "$SK"/*/record.schema.json; do
  [ -e "$f" ] || continue
  rel="${f#"$SK"/}"
  if ! jq -e 'type == "object"' "$f" >/dev/null 2>&1; then nok "$rel does not parse as a JSON object"; continue; fi
  ok "$rel parses"
  stray="$(jq -r --argjson kw "$KW" '
    def walk_s($p):
      if type != "object" then "\($p) is not a schema object"
      else (keys[] | select(IN($kw[]) | not) | "\($p).\(.)"),
           ((.properties // {}) | to_entries[] | .key as $k | .value | walk_s("\($p).properties.\($k)")),
           (if (.items | type) == "object" or has("items") then .items | walk_s("\($p).items") else empty end),
           (if (.additionalProperties | type) == "object" then .additionalProperties | walk_s("\($p).additionalProperties") else empty end)
      end;
    walk_s("")' "$f")"
  [ -z "$stray" ] && ok "$rel uses only the keywords of 3.9" || nok "$rel uses keywords outside 3.9: $(echo $stray)"
  # pattern runs on jq's regex engine; these characters mean the same there and in JSON Schema's.
  odd="$(jq -r 'paths(type == "string") as $p | select($p[-1] == "pattern") | getpath($p) | select(test("^[][{}^$,0-9a-zA-Z-]*$") | not)' "$f")"
  [ -z "$odd" ] && ok "$rel: every pattern uses only characters both regex engines read alike" || nok "$rel: pattern outside the shared character set: $odd"
done

# 2. The four schemas against valid and invalid records. A schema file that is missing or unparseable skips its cases
# as failures, so nothing passes by default.
SHA=0123456789abcdef0123456789abcdef01234567 AT=2026-11-25T10:00:00Z
VALID_review="$(jq -cn --arg c "$SHA" --arg at "$AT" '{record:"review",schema:2,base:("a"*40),subject:("b"*64),exclusions:[],algorithm:"SHA-256",commit:$c,at:$at,worst:"correctness",could_not_verify:["the deploy script"],by:"reviewflow:review"}')"
VALID_audit="$(jq -cn --arg c "$SHA" --arg at "$AT" '{record:"audit",schema:1,commit:$c,at:$at,
  spec:{path:"docs/SPEC.md",hash:"abc"},rules:{path:"docs/PROJECT-RULES.md",version:1,hash:"def"},tasks:true,
  findings:[{id:"F1",priority:"HIGH",kind:"untested",text:"AC3 has no test",refs:["AC3"]}],could_not_check:["no task file"]}')"
VALID_e2e="$(jq -cn --arg c "$SHA" --arg at "$AT" '{record:"e2e",schema:2,discovered:["a"],executed:["a"],skipped:[],commit:$c,at:$at,ran_against:$c,boundary:"POST /orders through the API gateway"}')"
# checklist item ids are built at run time: the plugin's files may not carry a literal key-shaped string (denylist)
CK=CHK; VALID_checklist="$(jq -cn --arg c "$SHA" --arg at "$AT" --arg k "$CK" '{record:"checklist",schema:1,commit:$c,at:$at,spec:{path:"docs/SPEC.md",hash:"abc"},items:["\($k)-1","\($k)-2"]}')"
for s in checklist review audit e2e; do
  f="$SK/$s/record.schema.json"; v="VALID_$s"; v="${!v}"
  S="$(jq -c . "$f" 2>/dev/null)" || S=""
  [ -n "$S" ] || { nok "$s: no schema to run the cases against"; continue; }
  is "$(verdict "$S" "$v")" true "$s: a valid record passes"
  for fld in record schema commit at $(jq -r '.required[]' "$f" | grep -vxE 'record|schema|commit|at'); do
    is "$(verdict "$S" "$(jq -c --arg k "$fld" 'del(.[$k])' <<<"$v")")" "false|.$fld:missing" "$s: a missing $fld fails, naming .$fld"
  done
  is "$(verdict "$S" "$(jq -c '.schema = "1"' <<<"$v")")" "false|.schema:type" "$s: schema as a string is a wrong type, naming .schema"
  is "$(verdict "$S" "$(jq -c '.schema = 3' <<<"$v")")" "false|.schema:enum" "$s: schema 3 is not this schema's version, naming .schema"
  is "$(verdict "$S" "$(jq -c '.commit = 7' <<<"$v")")" "false|.commit:type" "$s: commit as a number is a wrong type, naming .commit"
  other="$(case "$s" in review) echo audit ;; *) echo review ;; esac)"
  is "$(verdict "$S" "$(jq -c --arg o "$other" '.record = $o' <<<"$v")")" "false|.record:enum" "$s: record \"$other\" is outside the enum, naming .record"
  is "$(verdict "$S" "$(jq -c '.commit = "<sha>"' <<<"$v")")" "false|.commit:pattern" "$s: an unfilled commit placeholder fails its pattern"
done
S="$(jq -c . "$SK/review/record.schema.json" 2>/dev/null)" || S='{}'
is "$(verdict "$S" "$(jq -c '.could_not_verify = []' <<<"$VALID_review")")" true "review: an empty could_not_verify passes"
is "$(verdict "$S" "$(jq -c '.could_not_verify = "none"' <<<"$VALID_review")")" "false|.could_not_verify:type" "review: could_not_verify as a string is a wrong type"
is "$(verdict "$S" "$(jq -c '.could_not_verify = ["a", 3]' <<<"$VALID_review")")" "false|.could_not_verify[1]:type" "review: a non-string could_not_verify entry names its index"
is "$(verdict "$S" "$(jq -c '.worst = ""' <<<"$VALID_review")")" "false|.worst:pattern,.worst:minLength" "review: an empty worst fails minLength, and the pattern, which needs a letter or digit"
is "$(verdict "$S" "$(jq -c '.worst = " ?! "' <<<"$VALID_review")")" "false|.worst:pattern" "review: a worst with no ASCII letter or digit fails its pattern"
S="$(jq -c . "$SK/audit/record.schema.json" 2>/dev/null)" || S='{}'
is "$(verdict "$S" "$(jq -c '.could_not_check = [] | .findings = []' <<<"$VALID_audit")")" true "audit: empty could_not_check and findings pass"
is "$(verdict "$S" "$(jq -c '.rules = null' <<<"$VALID_audit")")" true "audit: rules null (no project rule file) passes"
is "$(verdict "$S" "$(jq -c '.rules = "none"' <<<"$VALID_audit")")" "false|.rules:type" "audit: rules as a string is a wrong type"
is "$(verdict "$S" "$(jq -c 'del(.rules.version)' <<<"$VALID_audit")")" "false|.rules.version:missing" "audit: a rules object without version names .rules.version"
is "$(verdict "$S" "$(jq -c '.rules.version = "1"' <<<"$VALID_audit")")" "false|.rules.version:type" "audit: a string rules.version is a wrong type (it is an integer, 3.10.1)"
is "$(verdict "$S" "$(jq -c 'del(.spec.hash)' <<<"$VALID_audit")")" "false|.spec.hash:missing" "audit: a spec without hash names .spec.hash"
is "$(verdict "$S" "$(jq -c '.tasks = "yes"' <<<"$VALID_audit")")" "false|.tasks:type" "audit: tasks as a string is a wrong type"
is "$(verdict "$S" "$(jq -c '.findings[0].priority = "URGENT"' <<<"$VALID_audit")")" "false|.findings[0].priority:enum" "audit: a priority outside 3.10.4 names .findings[0].priority"
is "$(verdict "$S" "$(jq -c '.findings[0].kind = "typo"' <<<"$VALID_audit")")" "false|.findings[0].kind:enum" "audit: a kind outside 3.10.4 names .findings[0].kind"
is "$(verdict "$S" "$(jq -c 'del(.findings[0].refs)' <<<"$VALID_audit")")" "false|.findings[0].refs:missing" "audit: a finding without refs names .findings[0].refs"
for p in CRITICAL HIGH MEDIUM LOW ACCEPTED; do
  is "$(verdict "$S" "$(jq -c --arg p "$p" '.findings[0].priority = $p' <<<"$VALID_audit")")" true "audit: priority $p passes"
done
for k in untested no-task orphan-task deviation gap contradiction rule-conflict addition; do
  is "$(verdict "$S" "$(jq -c --arg k "$k" '.findings[0].kind = $k' <<<"$VALID_audit")")" true "audit: kind $k passes"
done
S="$(jq -c . "$SK/e2e/record.schema.json" 2>/dev/null)" || S='{}'
is "$(verdict "$S" "$(jq -c '.ran_against = "main"' <<<"$VALID_e2e")")" "false|.ran_against:pattern" "e2e: ran_against that is not a sha fails its pattern"
is "$(verdict "$S" "$(jq -c '.boundary = ""' <<<"$VALID_e2e")")" "false|.boundary:minLength" "e2e: an empty boundary fails minLength"

# 3. The validator on its own: each failure kind, nested paths, exit 0 on failure, and an unknown keyword never ignored.
G='{"type":"object","required":["a"],"properties":{"a":{"type":"array","minItems":1,"items":{"type":"object","properties":{"b":{"type":"string","pattern":"^x"}},"additionalProperties":false}}}}'
is "$(verdict "$G" '{"a":[{"b":"xy"}]}')" true "validator: a nested valid value passes"
is "$(verdict "$G" '{"a":[]}')" "false|.a:minItems" "validator: minItems names .a"
is "$(verdict "$G" '{"a":[{"b":"y"}]}')" "false|.a[0].b:pattern" "validator: pattern names .a[0].b"
is "$(verdict "$G" '{"a":[{"b":"x","c":1}]}')" "false|.a[0].c:additional" "validator: additionalProperties false names the extra key"
is "$(verdict "$G" '[]')" "false|.:type" "validator: a wrong root type names ."
is "$(verdict '{"type":"integer"}' '1.5')" "false|.:type" "validator: 1.5 is not an integer"
is "$(verdict '{"type":"integer"}' '2')" true "validator: 2 is an integer"
is "$(verdict '{"type":["object","null"]}' 'null')" true "validator: a type list accepts any listed type"
is "$(verdict '{"type":"object","properties":{"a":{"oneOf":[]}}}' '{}')" "false|.properties.a.oneOf:unsupported-keyword" "validator: an unknown keyword is never silently ignored"
is "$(verdict '{"type":"object","properties":{"a":{"type":"string"}}}' '{"a":1,"b":2}')" "false|.a:type" "validator: absent additionalProperties allows extra keys"
out="$(jq -n --argjson schema '{"required":["a"]}' --argjson value '{}' -f "$LIB/schema-check.jq" >/dev/null 2>&1; echo $?)"
is "$out" 0 "validator: exits 0 when the value fails"
# The validator is total over parsed schemas: a keyword with the wrong shape is reported, never a jq error.
is "$(verdict '{"required":"a"}' '{}')" "false|.required:unsupported-keyword" "validator: required that is not an array of strings is reported"
is "$(verdict '{"properties":"bad"}' '{}')" "false|.properties:unsupported-keyword" "validator: properties that is not an object is reported"
is "$(verdict '{"enum":7}' '{}')" "false|.enum:unsupported-keyword" "validator: enum that is not an array is reported"
is "$(verdict '{"type":"object","properties":{"a":{"type":"strng"}}}' '{}')" "false|.properties.a.type:unsupported-keyword" "validator: an unknown type name is reported where it is"
is "$(verdict '{"minLength":-1}' '"x"')" "false|.minLength:unsupported-keyword" "validator: a negative minLength is reported"
is "$(verdict '{"type":"object","properties":{"a":true}}' '{"a":1}')" "false|.properties.a:unsupported-keyword" "validator: a boolean subschema is outside the subset and reported"
# one_object <schema> <value>: "1" when the validator exits 0 and prints exactly one object with ok and errors.
one_object() {
  local out rc
  out="$(jq -cn --argjson schema "$1" --argjson value "$2" -f "$LIB/schema-check.jq" 2>/dev/null)"; rc=$?
  [ "$rc" -eq 0 ] || { echo "rc $rc"; return; }
  [ "$(jq -s length <<<"$out" 2>/dev/null)" = 1 ] && jq -e 'has("ok") and has("errors")' >/dev/null 2>&1 <<<"$out" && echo 1 || echo "printed: $out"
}
for k in type required properties additionalProperties enum pattern minLength items minItems; do
  for shape in '"s"' 7 '{}' '[]' null true; do
    for val in '{}' '"x"' '[1]'; do
      is "$(one_object "{\"$k\":$shape}" "$val")" 1 "validator: schema {\"$k\":$shape} against $val gives one result object, exit 0"
    done
  done
done
for root in '"s"' 7 '[]' null true; do
  is "$(verdict "$root" '{}')" "false|.:unsupported-keyword" "validator: a root schema $root is reported, not a jq error"
done

# checklist: at least one item, each an id of the form CHK-<n>, and the spec it was made against
S="$(jq -c . "$SK/checklist/record.schema.json" 2>/dev/null)" || S=""
if [ -n "$S" ]; then
  is "$(verdict "$S" "$(jq -c '.items = []' <<<"$VALID_checklist")")" "false|.items:minItems" "checklist: no items fails minItems"
  is "$(verdict "$S" "$(jq -c --arg k "$CK" '.items = ["\($k)-1", "item two"]' <<<"$VALID_checklist")")" 'false|.items[1]:pattern' "checklist: an item that is not CHK-<n> fails its pattern, naming its index"
  is "$(verdict "$S" "$(jq -c --arg k "$CK" '.items = "\($k)-1"' <<<"$VALID_checklist")")" "false|.items:type" "checklist: items as a string is a wrong type"
  is "$(verdict "$S" "$(jq -c 'del(.spec.hash)' <<<"$VALID_checklist")")" "false|.spec.hash:missing" "checklist: a spec with no hash fails, naming .spec.hash"
else nok "checklist: no schema to run its own cases against"; fi

# 4. Block extraction: the last sddflow-record block, raw; non-zero when there is none. It does not validate.
E() { bash -c '. "$1/evidence.sh"; evidence_record_block "$2"' _ "$LIB" "$1"; }
printf '# Review\n\nWorst: correctness\n' > "$T/none.md"
E "$T/none.md" >/dev/null 2>&1 && nok "a record with no block returns 0" || ok "a record with no block returns non-zero"
printf '# Review\n\n<!-- a plain comment -->\n<!-- sddflow-record\n{"record": "review", "schema": 1\n' > "$T/open.md"
E "$T/open.md" >/dev/null 2>&1 && nok "an unterminated block is read" || ok "an unterminated block is no block"
printf '<!-- sddflow-record\n{"record":"review","schema":1}\n-->\n<!-- sddflow-record\n{"record":"review","schema":2}\n' > "$T/late-open.md"
got="$(E "$T/late-open.md" 2>/dev/null)"; rc=$?
is "$rc|$got" "1|" "the last opener decides: an unterminated last block is no block, never the earlier complete one"
printf '# Audit\n\n<!-- sddflow-record\nnot json at all\n-->\n' > "$T/notjson.md"
got="$(E "$T/notjson.md")"; rc=$?
is "$rc" 0 "a block that is not JSON is still extracted (extraction does not validate)"
jq -e . >/dev/null 2>&1 <<<"$got" && nok "a non-JSON block parsed as JSON" || ok "a non-JSON block does not parse as JSON"
cat > "$T/CODE-REVIEW.md" <<'EOF'
# Code review

## Review 1

Worst: design

<!-- sddflow-record
{"record": "review", "schema": 1, "worst": "design"}
-->

## Review 2

Worst: correctness

<!-- sddflow-record
{"record": "review", "schema": 1,
 "worst": "correctness"}
-->
EOF
is "$(E "$T/CODE-REVIEW.md" | jq -r .worst 2>/dev/null)" correctness "CODE-REVIEW.md with two blocks: the last one is read"
printf '<!-- sddflow-record {"record":"e2e"} -->\n' > "$T/oneline.md"
is "$(E "$T/oneline.md" | jq -r .record 2>/dev/null)" e2e "a block on one line is read"
printf 'see <!-- sddflow-record\n{"record":"review"}\n-->\n' > "$T/inline.md"
got="$(E "$T/inline.md" 2>/dev/null)"; rc=$?
is "$rc|$got" "1|" "an opener after other text on its line is no block"
printf '<!-- sddflow-record\n{"record":"review","worst":"x --> y"}\n-->\n' > "$T/arrow.md"
got="$(E "$T/arrow.md" 2>/dev/null)"
if [ -z "$got" ]; then nok "a block whose JSON holds --> printed nothing"
elif jq -e . >/dev/null 2>&1 <<<"$got"; then nok "a block whose JSON holds --> was read as JSON: $got"
else ok "a block whose JSON holds --> ends there and is not JSON, so it can never pass"; fi
# The parser ends a block at the first -->, so every skill that writes a block must write > inside a JSON string as \u003e.
for sf in "$SK"/*/record.schema.json; do
  sk="$(basename "$(dirname "$sf")")"
  grep -qF 'Inside any JSON string write `>` as `\u003e`' "$SK/$sk/SKILL.md" && ok "skill $sk tells the writer to encode > as \\u003e inside its block" \
    || nok "skill $sk does not tell the writer to encode > as \\u003e inside its block"
done


# 6. Typed inputs (3.9): each skill's Inputs list, the backticked names on the "- " lines under its "## Inputs" heading,
# is the same set as its schema's required fields less the four the skill fills itself (record, schema, commit, at).
for sf in "$SK"/*/record.schema.json; do
  sk="$(basename "$(dirname "$sf")")"
  want="$(jq -r '.required - ["record", "schema", "commit", "at"] | .[]' "$sf" | sort | paste -sd' ' -)"
  got="$(awk '/^## Inputs[[:space:]]*$/ { on = 1; next } on && /^#/ { exit } on' "$SK/$sk/SKILL.md" | sed -nE 's/^- `([a-z_]+)`.*/\1/p' | sort | paste -sd' ' -)"
  is "$got" "$want" "skill $sk: the Inputs list is its schema's required fields less record, schema, commit and at"
  [ -z "$got" ] || [ "$(awk '/^## Inputs[[:space:]]*$/ { on = 1; next } on && /^#/ { exit } on' "$SK/$sk/SKILL.md" | grep -cE '^- `[a-z_]+` \([^)]+\)')" = "$(wc -w <<<"$got" | tr -d ' ')" ] \
    && ok "skill $sk: each input is given with its type" || nok "skill $sk: an input without a (type)"
done

# 5. Through gate.sh (3.9 "Who validates"): for each record type, in learn and in strict, a valid block passes; no block,
# a block that is not JSON, a missing required field and a wrong type are each could-not-look, never pass, with the
# field named in the ledger line's reason. Environment pinned (I8), so no user config can change the mode.
command -v git >/dev/null 2>&1 || { echo "ok $((n+1)) - git missing # SKIP COULD-NOT-LOOK"; exit "$bad"; }
export HOME="$T/home" XDG_CONFIG_HOME="$T/xdg" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@e.test GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@e.test
mkdir -p "$HOME" "$XDG_CONFIG_HOME"; for v in $(compgen -e | grep '^SDDFLOW_'); do unset "$v"; done
GATE="${UNDER_TEST:-$P/hooks/gate.sh}"; . "$LIB/ledger.sh"; . "$P/tests/records.sh"
G="$T/g"; git init -q -b main "$G"; echo r > "$G/README.md"; git -C "$G" add -A; git -C "$G" commit -qm init
git -C "$G" checkout -q -b feat/issue-7-x; mkdir -p "$G/src"; echo a > "$G/src/a.js"; . "$P/tests/approved.sh"; approved_pair "$G"; git -C "$G" add -A; git -C "$G" commit -qm work
EV="$G/.git/sddflow/feat-issue-7-x"; mkdir -p "$EV"; HS="$(git -C "$G" rev-parse HEAD)"
SH="$(git hash-object "$G/docs/specs/issue-7-x.md")"
AUD="{\"spec\":{\"path\":\"$EV/SPEC.md\",\"hash\":\"$SH\"}}"
printf 'Worst: correctness\nCould not verify: nothing\n' > "$T/body.md"
gt() { jq -nc --arg c "$2" --arg d "$G" '{hook_event_name:"PreToolUse",tool_name:"Bash",cwd:$d,tool_input:{command:$c}}' | SDDFLOW_MODE="$1" bash "$GATE" >/dev/null 2>&1; RC=$?; }
last() { jq -r --arg r "$1" "select(.kind == null and .rule == \$r) | .$2 // \"\"" "$G/.git/sddflow/ledger.jsonl" 2>/dev/null | tail -1; }
# rec <type>: the rule, the file and the moment's command for a record type
rec() { case "$1" in checklist) echo "R10 REQUIREMENTS-CHECKLIST.md commit";; review) echo "R4 CODE-REVIEW.md push";; audit) echo "R5 COMPLIANCE-AUDIT.md pr";; e2e) echo "R6 E2E-TEST-RESULTS.md push";; esac; }
# wr <type> <block text or ""> : the record with that block (no block when empty), newer than the commit
wr() { local f; read -r _ f _ <<<"$(rec "$1")"; { printf '# %s\n\nprose\n\n' "$1"; [ "$1" != checklist ] || printf -- '- [x] %s-1 (AC one): is it a claim a test could fail on?\n\n' "$CK"; [ -z "$2" ] || printf '<!-- sddflow-record\n%s\n-->\n' "$2"; } > "$EV/$f"; touch -d '+1 hour' "$EV/$f"; }
# case_ <type> <mode> <want outcome> <reason substring> <label>
case_() {
  local r f m cmd; read -r r f m <<<"$(rec "$1")"
  case "$m" in pr) cmd="gh pr create --title t --body-file $T/body.md";; commit) cmd="git commit -m x";; *) cmd="git push origin feat/issue-7-x";; esac
  gt "$2" "$cmd"; is "$(last "$r" outcome)" "$3" "$1/$2: $5: $3"
  [ -z "$4" ] || case "$(last "$r" reason)" in *"$4"*) ok "$1/$2: $5: the reason names $4";; *) nok "$1/$2: $5: reason lacks '$4': $(last "$r" reason)";; esac
  [ "$2" = learn ] && is "$RC" 0 "$1/learn: $5: exit 0"
  [ "$2" = strict ] && [ "$3" = could-not-look ] && is "$RC" 2 "$1/strict: $5: exit 2"
  return 0
}
# a required field to drop and a field to give the wrong type, per record
echo b > "$G/src/b.js"; git -C "$G" add src/b.js   # staged code, for the checklist's commit moment
CKX="$(jq -nc --arg p "$EV/SPEC.md" --arg h "$SH" --arg k "$CK" '{spec: {path: $p, hash: $h}, items: ["\($k)-1"]}')"
for t in checklist review audit e2e; do
  case "$t" in checklist) x="$CKX"; miss=items; wrong='{"spec":"docs/SPEC.md"}'; wf=spec;;
               review) x='{}'; miss=worst; wrong='{"could_not_verify":"none"}'; wf=could_not_verify;;
               audit) x="$AUD"; miss=findings; wrong='{"tasks":"yes"}'; wf=tasks;;
               e2e) x='{}'; miss=boundary; wrong='{"boundary":7}'; wf=boundary;; esac
  for md in learn strict; do
    wr "$t" "$(record_obj "$t" "$HS" "$x")"; case_ "$t" "$md" pass "" "a valid block"
    wr "$t" ""; case_ "$t" "$md" could-not-look "no sddflow-record block" "no block"
    wr "$t" "not json at all"; case_ "$t" "$md" could-not-look "not JSON" "a block that is not JSON"
    wr "$t" "$(record_obj "$t" "$HS" "$x" | jq -c "del(.$miss)")"; case_ "$t" "$md" could-not-look "$miss" "a missing $miss"
    wr "$t" "$(record_obj "$t" "$HS" "$x" | jq -c --argjson w "$wrong" '. + $w')"; case_ "$t" "$md" could-not-look "$wf" "$wf of the wrong type"
  done
done
# a review worst needs an ASCII letter or digit: white space alone or punctuation alone is an invalid block, naming worst
for md in learn strict; do
  wr review "$(record_obj review "$HS" '{"worst":"   "}')"; case_ review "$md" could-not-look "worst" "a worst of white space alone"
  wr review "$(record_obj review "$HS" '{"worst":"--?!"}')"; case_ review "$md" could-not-look "worst" "a worst of punctuation alone"
done
# the no-block reason says how to rewrite the record: run its skill again
wr review ""; case_ review strict could-not-look "sddflow:review" "no block, the remedy"
wr audit ""; case_ audit strict could-not-look "sddflow:audit" "no block, the remedy"
wr e2e ""; case_ e2e strict could-not-look "sddflow:e2e" "no block, the remedy"
wr checklist ""; case_ checklist strict could-not-look "sddflow:checklist" "no block, the remedy"
# a CODE-REVIEW.md with two sections: the last block is the one the gate reads
{ printf '# Code review\n\n## First\n\n'; record_block "$(record_obj review "$HS" '{}' | jq -c 'del(.worst)')"; printf '\n## Second\n\n'; record_block "$(record_obj review "$HS")"; } > "$EV/CODE-REVIEW.md"; touch -d '+1 hour' "$EV/CODE-REVIEW.md"
case_ review strict pass "" "two sections, the last valid"
{ printf '# Code review\n\n## First\n\n'; record_block "$(record_obj review "$HS")"; printf '\n## Second\n\n'; record_block "$(record_obj review "$HS" '{}' | jq -c 'del(.worst)')"; } > "$EV/CODE-REVIEW.md"; touch -d '+1 hour' "$EV/CODE-REVIEW.md"
case_ review strict could-not-look "worst" "two sections, the last invalid though the first is valid"

[ "$n" -gt 0 ] || echo "ok 1 - nothing ran # SKIP COULD-NOT-LOOK"
exit "$bad"
