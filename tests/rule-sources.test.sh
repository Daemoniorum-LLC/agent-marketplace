#!/usr/bin/env bash
# rule-sources.test.sh (spec 3.5.4): the rule table and the distilled skills stay true to the bundled documents.
#   1 citations resolve (rule table and skills; a fenced line is never a heading, as CommonMark reads fences)
#   2 each skill cites every section of every rule mapped to it     3 section pins in sources.txt match the text
#   4 not a copy: no long line verbatim, at most 80 lines            5 every number in a skill is in a cited section
#   6 coverage: R1-R9 each map to one existing skill; every bundled guide except README is cited by some skill
# SKILLS_DIR, BUNDLE_DIR and RULES_SH override the real paths, so the probes run on mktemp copies. TAP output.
# `rule-sources.test.sh --pin <FILE.md> <n>` prints the pin (the section's hash) to write into a sources.txt.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILLS_DIR="${SKILLS_DIR:-$ROOT/plugins/sddflow/skills}"; BUNDLE_DIR="${BUNDLE_DIR:-$ROOT/plugins/sddflow/methodologies}"
RULES_SH="${RULES_SH:-$ROOT/plugins/sddflow/hooks/lib/rules.sh}"
DISTILLED="spec checklist tasks red review audit e2e constraints docs wellness"
# sec <dir> <FILE.md> <n> <mode>: mode text = the section (its heading to the next heading of the same or a higher level,
# fenced text included), head = its heading line. A line inside a fenced block is never a heading.
sec() {
  awk -v n="$3" -v mode="$4" '
    { l = $0 }
    fence != "" { sp = 0; while (sp < 3 && substr(l, sp + 1, 1) == " ") sp++; t = substr(l, sp + 1)
      if (t ~ /^(````*|~~~~*)[ \t]*$/ && substr(t, 1, 1) == substr(fence, 1, 1) && length(t) >= length(fence)) fence = ""
      if (on && mode == "text") print l
      next }
    { sp = 0; while (sp < 3 && substr(l, sp + 1, 1) == " ") sp++ }
    match(substr(l, sp + 1), /^(````*|~~~~*)/) { fence = substr(l, sp + 1, RLENGTH); if (on && mode == "text") print l; next }
    match(l, /^#+ +/) { lv = 0; while (substr(l, lv + 1, 1) == "#") lv++
      if (on && lv <= L) exit
      if (!on) { x = substr(l, RLENGTH + 1); split(x, w, " "); k = w[1]; sub(/[.]$/, "", k); if (k == n) { on = 1; L = lv; if (mode == "head") { print x; exit } } } }
    on && mode == "text" { print l }' "$1/$2"
}
pin() { sec "$1" "$2" "$3" text | sha256sum | cut -d' ' -f1; }
if [ "${1:-}" = --pin ]; then pin "$BUNDLE_DIR" "$2" "$3"; exit 0; fi
# headtext <dir> <FILE.md> <n>: the heading text after its number
headtext() { local h; h="$(sec "$1" "$2" "$3" head)"; h="${h#"${h%% *}"}"; echo "${h# }"; }
# rule_cites <rules.sh>: "<rule>|<skill>|<FILE.md>|<n>|<heading or empty>" per cited section
rule_cites() {
  bash -c '. "$1"; printf "%s\n" "$SDDFLOW_RULE_TABLE"' _ "$1" | awk -F'|' '{ id = $1; sk = $2; np = split($4, parts, ";")
    for (i = 1; i <= np; i++) { p = parts[i]; sub(/^ +/, "", p); f = p; sub(/ .*/, "", f); rest = substr(p, length(f) + 1); ni = split(rest, items, ",")
      for (j = 1; j <= ni; j++) { it = items[j]; sub(/^ +/, "", it); if (it !~ /^§[0-9]/) continue; sub(/^§/, "", it); num = it; sub(/ .*/, "", num); h = (index(it, " ") ? substr(it, index(it, " ") + 1) : "")
        print id "|" sk "|" f "|" num "|" h } } }'
}
# cites <SKILL.md>: "<FILE.md>|<n>|<heading>" for each parenthesised citation, one per line
cites() { grep -oE '\([[:upper:][:digit:]-]+[.]md §[0-9][0-9.]* [^()]+\)' "$1" 2>/dev/null | sed -E 's/^\(([^ ]+) §([0-9.]+) (.*)\)$/\1|\2|\3/'; }
check() { # check <skills> <bundle> <rules.sh>: prints one line per failure, "item<N>: ..."
  local S="$1" B="$2" RS="$3" id sk f n h s c line hit num body
  rule_cites "$RS" > "$TMP/rc"
  while IFS='|' read -r id sk f n h; do      # items 1 and 6: the rule table's own citations
    [ -f "$B/$f" ] || { echo "item1: $id cites $f, which is not in the bundle"; continue; }
    t="$(headtext "$B" "$f" "$n")"; [ -n "$t" ] || { echo "item1: $id cites $f §$n, which is not a heading"; continue; }
    [ -z "$h" ] || [ "$h" = "$t" ] || echo "item1: $id cites $f §$n '$h', but the heading is '$t'"
    [ -d "$S/${sk#sddflow:}" ] || { echo "item6: $id maps to skill '$sk', which has no directory"; continue; }
  done < "$TMP/rc"
  for id in R1 R2 R3 R4 R5 R6 R7 R8 R9; do
    [ "$(bash -c '. "$1"; printf "%s\n" "$SDDFLOW_RULE_TABLE"' _ "$RS" | awk -F'|' -v r="$id" '$1 == r && $2 != "" { print $2 }' | wc -l)" = 1 ] || echo "item6: $id maps to no skill, or to more than one"
  done
  for s in $DISTILLED; do
    [ -f "$S/$s/SKILL.md" ] || { echo "item6: distilled skill '$s' has no SKILL.md"; continue; }
    cites "$S/$s/SKILL.md" > "$TMP/c"; [ -s "$TMP/c" ] || echo "item1: skill $s has no citation"
    while IFS='|' read -r f n h; do         # item 1: skill citations resolve
      [ "$(headtext "$B" "$f" "$n")" = "$h" ] || echo "item1: skill $s cites $f §$n '$h', which is not a heading there"
    done < "$TMP/c"
    while IFS='|' read -r id sk f n h; do   # item 2: coverage of the rules' sections
      [ "$sk" = "sddflow:$s" ] || continue; grep -q "^$f|$n|" "$TMP/c" || echo "item2: skill $s does not cite $f §$n, which $id maps to it"
    done < "$TMP/rc"
    while IFS='|' read -r f n h; do         # item 3: pins
      hit="$(grep -F "$f|$n|" "$S/$s/sources.txt" 2>/dev/null | head -1)"
      [ -n "$hit" ] || { echo "item3: skill $s cites $f §$n with no pin in sources.txt"; continue; }
      [ "${hit##*|}" = "$(pin "$B" "$f" "$n")" ] || echo "item3: the text of $f §$n changed; re-read skill $s and update its pin"
    done < "$TMP/c"
    while IFS='|' read -r f n h c; do [ -z "$f" ] || grep -q "^$f|$n|" "$TMP/c" || echo "item3: skill $s pins $f §$n, which it does not cite"; done < "$S/$s/sources.txt" 2>/dev/null
    [ "$(wc -l < "$S/$s/SKILL.md")" -le 80 ] || echo "item4: skill $s is over 80 lines"
    while IFS= read -r line; do               # item 4: no long line verbatim
      [ "${#line}" -ge 80 ] && grep -qF -- "$line" "$B"/*.md && echo "item4: skill $s copies a line of a bundled document"
    done < "$S/$s/SKILL.md"
    body="$(awk 'c >= 2 { print } /^---$/ { c++ }' "$S/$s/SKILL.md" | sed -E 's/\([[:upper:][:digit:]-]+[.]md §[0-9][0-9.]* [^()]+\)//g; s/^[0-9]+[.] //')"
    for num in $(grep -oE '(^|[^[:alnum:]§._-])[0-9]+([.][0-9]+)*' <<<"$body" | grep -oE '[0-9]+([.][0-9]+)*'); do   # item 5
      hit=0; while IFS='|' read -r f n h; do grep -qE "(^|[^[:alnum:].])$num([^[:alnum:]]|$)" <<<"$(sec "$B" "$f" "$n" text)" && { hit=1; break; }; done < "$TMP/c"
      [ "$hit" = 1 ] || echo "item5: skill $s uses the number $num, which no cited section has"
    done
  done
  for f in "$B"/*.md; do                    # item 6: every guide but the README is cited
    [ "$(basename "$f")" = README.md ] && continue
    grep -qF "($(basename "$f") §" "$S"/*/SKILL.md 2>/dev/null || echo "item6: $(basename "$f") is cited by no skill"
  done
}
TMP="$(mktemp -d)" && [ -d "$TMP" ] || { echo "not ok - could not make a temporary directory"; exit 1; }; trap 'rm -rf "$TMP"' EXIT
n=0 bad=0
ok()  { n=$((n+1)); echo "ok $n - $1"; }
nok() { n=$((n+1)); echo "not ok $n - $1"; bad=1; }
[ -d "$BUNDLE_DIR" ] && ls "$BUNDLE_DIR"/*.md >/dev/null 2>&1 || { nok "the bundled directory $BUNDLE_DIR has no documents"; exit 1; }
out="$(check "$SKILLS_DIR" "$BUNDLE_DIR" "$RULES_SH" | sort -u)"
if [ -z "$out" ]; then ok "the rule table and the distilled skills agree with the bundled documents (items 1 to 6)"; else nok "drift against the bundled documents:"; sed 's/^/# /' <<<"$out"; fi
[ -n "${RULE_SOURCES_NO_PROBES:-}" ] && exit "$bad"
# CommonMark fences (spec 3.5.4 item 1), pinned on a synthetic document: a fence closes only on the same character, at least as long,
# with no info string, and may be indented up to three spaces. Headings 2, 3, 4, 6, 7 and 9 sit inside a fence and are not
# headings; 1, 5, 8, 10 and 11 are (a line indented four spaces opens no fence).
FX="$TMP/fx"; mkdir -p "$FX"
cat > "$FX/fence.md" <<'FENCE'
## 1. Real
````text
```js
## 2. Hidden
```
## 3. Hidden
````
~~~
```
## 4. Hidden
~~~
## 5. Real After
```js
## 6. Hidden
``` js
## 7. Hidden
```
## 8. After
  ```
## 9. Hidden
   ```
## 10. Real Indented
    ```
## 11. Real Four
FENCE
WANT="1=Real;2=;3=;4=;5=Real After;6=;7=;8=After;9=;10=Real Indented;11=Real Four;"
heads() { local k o=""; for k in 1 2 3 4 5 6 7 8 9 10 11; do o="$o$k=$("$1" "$k");"; done; echo "$o"; }
ht_real() { headtext "$FX" fence.md "$1"; }
ht_toggle() { awk -v n="$1" '/^ *(```|~~~)/ { f = !f; next } !f && match($0, /^#+ +/) { x = substr($0, RLENGTH + 1); split(x, w, " "); k = w[1]; sub(/[.]$/, "", k); if (k == n) { sub(/^[^ ]+ /, "", x); print x; exit } }' "$FX/fence.md"; }
ht_rules() { # the rule gate's own reader: _r_section_ok answers yes or no for a heading, so ask for the expected one and for "Hidden"
  local k="$1" want; case "$k" in 1) want=Real ;; 5) want="Real After" ;; 8) want=After ;; 10) want="Real Indented" ;; 11) want="Real Four" ;; *) want=Hidden ;; esac
  if MDIR="$FX" bash -c '. "$1"; _r_section_ok fence.md "$2" "$3"' _ "$RULES_SH" "$k" "$want"; then echo "$want"; fi; }
[ "$(heads ht_real)" = "$WANT" ] && ok "the section reader follows the CommonMark fence rules (nested info-string fence, longer outer fence, ~~~)" || nok "the section reader's fences: $(heads ht_real)"
r="$(heads ht_rules)"; [ "$r" = "$WANT" ] && ok "the rule gate's section reader follows the same fence rules" || nok "the rule gate's fences: $r"
[ "$(heads ht_toggle)" != "$WANT" ] && ok "a plain open/close toggle reads that document wrongly, so the document pins the rules" || nok "a plain toggle passes the fence document, so it pins nothing"
# The fence readers stay portable: mawk 1.3.4 panics on an interval inside a group (REcompile) and matches ` ? ? ?` short,
# so a reader counts the indent with a loop and uses no {m,n} interval and no ` ?` optional.
fr="$( { sed -n '/^sec() {/,/^}/p' "${BASH_SOURCE[0]}"; sed -n '/^_r_section_ok() {/,/^}/p' "$RULES_SH"
        sed -n '/^_section() {/,/^}/p' "$(dirname "$RULES_SH")/../status.sh"; } | grep -nE '[`~ ]\{[0-9]| \?' )"
[ -z "$fr" ] && ok "the fence readers use no regex interval or optional indent, which mawk misreads" || nok "a fence reader uses a form mawk misreads: $fr"
# Probes (M6, M11 to M14, M16, M17): each mutation of a mktemp copy must be caught, under the named item
probe() { # probe <label> <expected item> <mutation shell code, run with $P as the copy root>
  local P="$TMP/p$n"; mkdir -p "$P"; cp -r "$SKILLS_DIR" "$P/skills"; cp -r "$BUNDLE_DIR" "$P/bundle"; cp "$RULES_SH" "$P/rules.sh"
  (cd "$P" && eval "$3"); local r; r="$(RULE_SOURCES_NO_PROBES=1 SKILLS_DIR="$P/skills" BUNDLE_DIR="$P/bundle" RULES_SH="$P/rules.sh" bash "${BASH_SOURCE[0]}" 2>&1)"
  case "$r" in *"$2"*) ok "probe $1 is caught ($2)" ;; *) nok "probe $1 was not caught: wanted '$2' in: $(head -c 300 <<<"$r")" ;; esac
}
probe "M6 a rule's section name edited" "item1: R4 cites CODE-REVIEW.md" 'sed -i "s/Where It/Whence It/" rules.sh'
probe "M11a a skill citing a heading that does not exist" "item1: skill review cites" 'sed -i "0,/CODE-REVIEW.md §3 Where It.s Recorded/s//CODE-REVIEW.md §3 Where Nothing Is/" skills/review/SKILL.md'
probe "M11b a distilled skill with no citation" "item1: skill docs has no citation" 'sed -i "s/([A-Z0-9-]*[.]md §[^)]*)//g" skills/docs/SKILL.md'
probe "M12 one byte changed in a cited section, no pin update" "item3: the text of SPEC-DRIVEN-DEVELOPMENT.md §2.1 changed" 'sed -i "s/^1. \*\*SPEC\*\*: Document/1. **SPEC**: Documents/" bundle/SPEC-DRIVEN-DEVELOPMENT.md'
probe "M13a a rule with no skill" "item6: R5 maps to no skill" 'sed -i "s/^R5|sddflow:audit|/R5||/" rules.sh'
probe "M13b a rule mapped to a skill that does not exist" "item6: R5 maps to skill 'sddflow:nowhere'" 'sed -i "s/^R5|sddflow:audit|/R5|sddflow:nowhere|/" rules.sh'
probe "M14 the MEASUREMENT-INTEGRITY citations removed" "item6: MEASUREMENT-INTEGRITY.md is cited by no skill" 'for f in skills/*/SKILL.md; do sed -i "s/([A-Z-]*MEASUREMENT-INTEGRITY[.]md §[^)]*)//g" "$f"; done'
probe "M16 a byte changed after a fenced heading in a cited section" "item3: the text of CODE-REVIEW.md §3 changed" 'sed -i "s/^\*\*Worst:\*\* Tests 2 — the retry/**Worst:** Tests 3 — the retry/" bundle/CODE-REVIEW.md'
probe "M17 a citation to a heading that exists only inside a fence" "item1: skill spec cites SPEC-FORMATTING.md §1 'Conceptual Foundation'" 'sed -i "0,/(SPEC-FORMATTING.md §2.5 Preconditions)/s//(SPEC-FORMATTING.md §1 Conceptual Foundation)/" skills/spec/SKILL.md'
probe "a number that no cited section has" "item5: skill red uses the number 77" 'printf "9. Retry 77 times.\n" >> skills/red/SKILL.md'
probe "a line copied from a bundled document" "item4: skill docs copies a line" 'grep -m1 -E "^.{90,}$" bundle/AGENT-DOCUMENTATION.md >> skills/docs/SKILL.md'
probe "a skill over 80 lines" "item4: skill wellness is over 80 lines" 'for i in $(seq 70); do echo "x" >> skills/wellness/SKILL.md; done'
exit "$bad"
