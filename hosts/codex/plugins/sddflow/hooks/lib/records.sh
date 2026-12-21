# Record reading for the rules (spec 3.9, 3.10 "Hash", 3.10.4). Sourced by rules.sh; sets no shell options. Each record
# rules R4, R5, R6 and R9 read is a Markdown file in the evidence dir with one sddflow-record block, checked against its
# skill's schema before any field is trusted. Uses the context rules.sh documents (REPO SCOPE EVDIR EVOK EVSTATE
# HEADSHA SPECFILE) and sets RV, RW, RE and REC as rule_eval does. Reads files and git objects only (I4).
_R_LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# The one escaper, a jq def: a string made safe for a one-line message. Each control character (NUL, newline, CR, tab,
# ESC and the rest below 0x20, and DEL) becomes a visible escape (\x00, \n, \r, \t, \x1b), so a value never adds a
# line to a message or reaches a terminal as a control sequence. Every other character is left as it is.
_R_SHOWDEF='def show: def hx: "0123456789abcdef" as $d | $d[(. / 16 | floor):(. / 16 | floor) + 1] + $d[(. % 16):(. % 16) + 1];
  [explode[] | if . == 10 then "\\n" elif . == 13 then "\\r" elif . == 9 then "\\t"
    elif . < 32 or . == 127 then "\\x" + hx else [.] | implode end] | add // "";'
# _r_show <value>: a value the shell already holds (from git or the PR/MR body), shown with the escaper
_r_show() { jq -rn --arg v "$1" "$_R_SHOWDEF"' $v | show'; }
# _r_recshow <jq filter>: a field of REC, escaped inside jq in the same call that extracts it. A record value is never
# decoded into a shell variable for a message, where bash would drop a NUL and warn on stderr.
_r_recshow() { jq -r "$_R_SHOWDEF"' '"$1"' | tostring | show' <<<"$REC"; }
# _r_record <file> <record> <skill>: reads the record's block and checks it with its skill's schema (3.9). Returns 0 with
# REC (the object) and RE set when it passes. A missing file returns 1 with RV unchanged, for the caller's miss; no block,
# a block that is not JSON or one that fails its schema sets RV=cnl, RW naming the failing field: never pass, never refuse.
_r_record() {
  local f="$EVDIR/$1" b sc out again="run $3 again: it rewrites the record with its block"; REC=""
  [ "$EVOK" = 1 ] || { RV=cnl; RW="the evidence directory is not usable ($EVSTATE)"; return 1; }
  [ -f "$f" ] || { RW="$1 is not in $EVDIR"; return 1; }
  RE="$f"
  b="$(evidence_record_block "$f")" || { RV=cnl; RW="$f has no sddflow-record block (a record written before sddflow 0.2.0 has none); $again"; return 1; }
  sc="$(cat "$_R_LIB/../../skills/$2/record.schema.json" 2>/dev/null)" || { RV=cnl; RW="the $2 record schema could not be read"; return 1; }
  out="$(jq -cn --argjson schema "$sc" --argjson value "$b" -f "$_R_LIB/schema-check.jq" 2>/dev/null)" \
    || { RV=cnl; RW="the sddflow-record block in $f is not JSON; $again"; return 1; }
  jq -e '.ok == true' >/dev/null 2>&1 <<<"$out" \
    || { RV=cnl; RW="the sddflow-record block in $f fails its schema ($(jq -r "$_R_SHOWDEF"' [.errors[] | "\(.path) \(.why)"] | join(", ") | show' <<<"$out")); $again"; return 1; }
  if [ "$2" = review ]; then
    jq -e '.exclusions == [] or .exclusions == ["CODE-REVIEW.md"]' <<<"$b" >/dev/null 2>&1 ||
      { RV=cnl; RW='Check unavailable. Stop and restore Python 3, the installed plugin and its guides before retrying.'; return 1; }
  elif [ "$2" = e2e ]; then
    jq -e '(.executed | length) > 0 and
      (.discovered | length) == (.discovered | unique | length) and
      (.discovered | sort) == ((.executed + .skipped) | sort)' <<<"$b" >/dev/null 2>&1 ||
      { RV=cnl; RW='Check unavailable. Stop and restore Python 3, the installed plugin and its guides before retrying.'; return 1; }
  fi
  REC="$(jq -c . <<<"$b")"
}
# _r_current <file>: the record's commit names the latest commit in scope (in full or as a prefix) and the file is at
# least as new as that commit (3.9); else a miss, stale, with both shas
_r_current() {
  local f="$EVDIR/$1" c latest fr
  latest="$(git -C "$REPO" rev-list -n 1 "$SCOPE" 2>/dev/null)" && [ -n "$latest" ] || { _r_cnl "the scope $SCOPE"; return 1; }
  c="$(jq -r .commit <<<"$REC")"; local cs; cs="$(_r_recshow '.commit[0:12]')"
  case "$latest" in "$c"*) ;; *) RV=miss; RW="$f is stale: the record's commit $cs is not the latest commit in scope ${latest:0:12}"; return 1 ;; esac
  fr="$(evidence_freshness "$REPO" "$f" "$SCOPE")"
  case "$fr" in stale*) RV=miss; RW="$f is older than the latest commit in scope (the record's commit $cs, the latest commit in scope ${latest:0:12}; file ${fr#stale|}, newest commit ${fr##*|}, epoch seconds)"; return 1 ;; esac
}
# _r_tip <moment>: the commit the moment checks, for a hash (3.10 "Hash"): the pushed ref at a push, HEAD at a PR/MR open
_r_tip() { if [ -n "${PUSH_REF:-}" ]; then echo "$HEADSHA"; return; fi; case "$1" in push) git -C "$REPO" rev-parse -q --verify "$(_r_pushed_ref)^{commit}" 2>/dev/null ;; pr-open) echo "$HEADSHA" ;; esac; }
# _r_r5_now <moment>: the audit was made against the spec (F6) and the project rule file (F8) as they are now (3.10.4)
_r_r5_now() {
  local hm="${1/pr-open/pr}" tip h rf rh rv nv
  tip="$(_r_tip "$1")"
  if [ -n "${SPEC_HASH:-}" ]; then h="selected blob|$SPEC_HASH"; else h="$(evidence_blob_hash "$REPO" "$SPECFILE" "$hm" "$tip")" || { RV=cnl; RW="the spec $SPECFILE could not be hashed: ${h%%|*}"; return 1; }; fi
  jq -e --arg h "${h#*|}" '.spec.hash == $h' >/dev/null <<<"$REC" || { RV=miss; RW="stale: the spec changed since the audit ($SPECFILE is ${h#*|}, from ${h%%|*}; the audit names $(_r_recshow .spec.hash))"; return 1; }
  rf="$(infer_rules_file "$REPO")" || { RV=cnl; RW="the project rule file could not be looked for (F8: ${rf%%|*})"; return 1; }
  rh=0; jq -e '.rules != null' >/dev/null <<<"$REC" && rh=1; rv="$(_r_recshow '.rules.version // ""')"
  if [ "${rf%%|*}" = "fallback(none)" ]; then
    [ "$rh" = 0 ] || { RV=miss; RW="stale: the project rules changed since the audit (the audit names version $rv, and F8 finds no rule file now)"; return 1; }
    return 0
  fi
  h="$(evidence_blob_hash "$REPO" "${rf#*|}" "$hm" "$tip")" || { RV=cnl; RW="the project rule file ${rf#*|} could not be hashed: ${h%%|*}"; return 1; }
  nv="$({ git -C "$REPO" cat-file -p "${h#*|}" 2>/dev/null || cat "$REPO/${rf#*|}"; } | sed -nE 's/^\*\*Version:\*\*[[:space:]]*([^[:space:]]+).*/\1/p' | head -1)"; nv="$(_r_show "$nv")"
  [ "$rh" = 1 ] || { RV=miss; RW="stale: the project rules changed since the audit (the audit recorded no rule file; F8 finds ${rf#*|} at version ${nv:-unknown})"; return 1; }
  jq -e --arg h "${h#*|}" '.rules.hash == $h' >/dev/null <<<"$REC" || { RV=miss; RW="stale: the project rules changed since the audit (the audit names version $rv; ${rf#*|} is at version ${nv:-unknown}, hash ${h#*|} from ${h%%|*})"; return 1; }
}
# _r_r10 <moment>: the requirement checklist (3.10.2). A valid block made against the spec as it is now (the staged blob
# at a commit, the commit's blob at a push or PR/MR), a line for every id in items, and every line checked: its box is
# [x], and a line with N/A: has a reason after it. The hook counts the lines; it does not judge the answers (11).
_r_r10() {
  local f="$EVDIR/REQUIREMENTS-CHECKLIST.md" h lines unchecked missing id
  _r_record REQUIREMENTS-CHECKLIST.md checklist sddflow:checklist || { [ "$RV" = cnl ] || RV=miss; return 0; }
  if [ -n "${SPEC_HASH:-}" ]; then h="selected blob|$SPEC_HASH"; else h="$(evidence_blob_hash "$REPO" "$SPECFILE" "${1/pr-open/pr}" "$(_r_tip "$1")")" || { RV=cnl; RW="the spec $SPECFILE could not be hashed: ${h%%|*}"; return 0; }; fi
  jq -e --arg h "${h#*|}" '.spec.hash == $h' >/dev/null <<<"$REC" \
    || { RV=miss; RW="stale: the spec changed since the checklist ($SPECFILE is ${h#*|}, from ${h%%|*}; the checklist names $(_r_recshow .spec.hash)); run sddflow:checklist again"; return 0; }
  lines="$(sed -nE 's/^[[:space:]]*[-*][[:space:]]+\[([ xX])\][[:space:]]+(CHK-[0-9]+)([^0-9].*)?$/\1\t\2\t\3/p' "$f")"
  unchecked="$(awk -F'\t' '$1 == " " || ($3 ~ /N\/A:/ && $3 !~ /N\/A:[[:space:]]*[^[:space:]]/) { print $2 }' <<<"$lines" | paste -sd' ' -)"
  missing="$(jq -r '.items[]' <<<"$REC" | while IFS= read -r id; do cut -f2 <<<"$lines" | grep -qx -- "$id" || printf '%s ' "$id"; done)"
  [ -z "$unchecked$missing" ] && return 0
  RV=miss; RW="$f${unchecked:+ has unchecked lines: $unchecked}${missing:+${unchecked:+;} has no line for $missing}"; RW="${RW% }"
}
