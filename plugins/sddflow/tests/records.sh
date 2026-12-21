# Test library, sourced by the rule suites: writes the three records a rule reads (CODE-REVIEW.md, COMPLIANCE-AUDIT.md,
# E2E-TEST-RESULTS.md) as a skill writes them (spec 3.9): Markdown, with one sddflow-record block holding one JSON object.
# Needs jq. Sets no shell options.

# record_obj <review|audit|e2e> <commit> [<jq object merged on top>]: a compact JSON object that passes the record's schema
record_obj() {
  jq -nc --arg t "$1" --arg c "$2" --argjson x "${3:-null}" '
    {record: $t, schema: 1, commit: $c, at: "2026-11-25T00:00:00Z"}
    + (if $t == "review" then {schema:2,base:("a"*40),subject:("b"*64),exclusions:[],algorithm:"SHA-256",worst: "correctness", could_not_verify: [], by: "reviewflow:review"}
       elif $t == "audit" then {spec: {path: "SPEC.md", hash: "0000000"}, rules: null, tasks: false, findings: [],
                                could_not_check: ["no project rule file", "no task file"]}
       elif $t == "e2e" then {schema:2,discovered:["a"],executed:["a"],skipped:[],ran_against: $c, boundary: "the service HTTP API"}
       else {} end)
    + ($x // {})'
}

# record_block <json>: the block, with > inside a JSON string written as its > escape so --> never appears in it
record_block() { printf '<!-- sddflow-record\n%s\n-->\n' "$(sed 's/>/\\u003e/g' <<<"$1")"; }

# record_write <file> <review|audit|e2e> <commit> [<jq object merged on top>]: writes the record, replacing the file;
# RECORD_APPEND=1 adds a section instead, as a second review does. The prose carries the fields a reader looks for.
record_write() {
  local f="$1" o; o="$(record_obj "$2" "$3" "${4:-}")" || return 1
  { [ "${RECORD_APPEND:-0}" = 1 ] || printf '# %s record\n' "$2"
    printf '\n## %s at %s\n\n' "$2" "$3"
    case "$2" in
      review) printf '**Worst:** %s\n\n**Could not verify:** %s\n\n' "$(jq -r '.worst | explode | map(select(. != 0)) | implode' <<<"$o")" "$(jq -r '.could_not_verify | if length == 0 then "nothing" else join("; ") end' <<<"$o")" ;;
      audit) printf 'Findings: %s\n\n' "$(jq -r '.findings | length' <<<"$o")" ;;
      e2e) printf 'Ran against %s: %s\n\n' "$(jq -r .ran_against <<<"$o")" "$(jq -r .boundary <<<"$o")" ;;
    esac
    record_block "$o"
  } > "$f.tmp" || return 1
  if [ "${RECORD_APPEND:-0}" = 1 ]; then cat "$f.tmp" >> "$f"; rm -f "$f.tmp"; else mv "$f.tmp" "$f"; fi
}
