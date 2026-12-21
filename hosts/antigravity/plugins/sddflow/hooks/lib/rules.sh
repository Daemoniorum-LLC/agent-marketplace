# The rule table and the rules (spec 3.2, 3.5.6). Sourced by gate.sh after mode, infer, evidence and ledger; sets no
# shell options. The table below is the one place that maps a rule to its summary, its cited sections and its skill.
# rule_eval <id> <moment> sets RV (pass|miss|cnl|na|waived), RE (evidence), RW (what is missing, with the path looked
# at) and RL (one line per miss, for R7 and R8). Context set by the caller: REPO BRANCH BASE SCOPE KEY EVDIR EVOK
# SPECFILE MCMD (the command) MDIR (the bundled documents' directory). Reads files and git objects only (I4).
SDDFLOW_RULE_TABLE='R1|sddflow:spec|Check S1 evidence before committing production code|LIFECYCLE.md §3 The Sign-offs; SPEC-FORMATTING.md §2.1 Header
R2|sddflow:red|A check was seen failing before the fix|AGENT-TDD.md §2.5 A Test Nobody Has Seen Fail; MEASUREMENT-INTEGRITY.md §2.1
R3|sddflow:red|The quality gate passed on the tree being pushed|AGENT-TDD.md §2.1 The Cycle; MEASUREMENT-INTEGRITY.md §2.4, §4
R4|sddflow:review|A self-review record exists and is current|CODE-REVIEW.md §3 Where It'"'"'s Recorded, §4 When It'"'"'s Required
R5|sddflow:audit|A compliance audit exists and is current before the work is called done|COMPLIANCE-AUDITS.md §4.2 When to Audit; CODE-REVIEW.md §4 When It'"'"'s Required
R6|sddflow:e2e|Live evidence names the commit it ran against, or says why none applies|LIVE-E2E-VERIFICATION.md §2, §4, §5; MEASUREMENT-INTEGRITY.md §2.4
R7|sddflow:e2e|A local-only document is never cited bare|LIVE-E2E-VERIFICATION.md §4.1
R8|sddflow:constraints|A staged file does not cross, or grow past, 300 lines|ARCHITECTURAL-CONSTRAINTS.md §2.1, §2.3, §6
R9|sddflow:review|The PR/MR description carries the review'"'"'s headline and its could-not-verify list|CODE-REVIEW.md §7, items 7 and 8
R10|sddflow:checklist|The spec'"'"'s requirements were checked for quality before code is committed|SPEC-FORMATTING.md §3.4 Acceptance Criteria Notation, §2.5 Preconditions'

# rule_field <id> <1 id | 2 skill | 3 summary | 4 sections>
rule_field() { printf '%s\n' "$SDDFLOW_RULE_TABLE" | awk -F'|' -v r="$1" -v n="$2" '$1 == r { print $n }'; }

_R_PIPED="Gate runs that are piped, chained with ; or ||, backgrounded with &, or on several lines are not recorded, and a failure after && is not recorded; run the gate command on its own."
_r_doc() { case "$1" in *.md | *.txt | docs/* | LICEN[CS]E* | COPYING*) return 0 ;; esac; return 1; }
_r_test() { case "/$1" in */test/* | */tests/* | */spec/* | */__tests__/* | *_test.* | *.test.* | *.spec.*) return 0 ;; esac; return 1; }
# _r_any <doc|prod|code>: stdin paths; true when one is code / product code
_r_any() { local p; while IFS= read -r p; do [ -n "$p" ] || continue; _r_doc "$p" && continue; [ "$1" = prod ] && _r_test "$p" && continue; return 0; done; return 1; }
# _r_scope_paths: the paths the scope changed; fails (status 1, nothing printed) when the scope is empty or git cannot read it
_r_scope_paths() { local o; [ -n "$SCOPE" ] || return 1; o="$(git -C "$REPO" log --no-renames --name-only --format= "$SCOPE" -- 2>/dev/null)" || return 1; sort -u <<<"$o"; }
_r_waived() { # WAIVERS.md in the evidence dir, or a waiver declared in the ledger; prints the reason
  local w r; w="$(sed -nE "s/^[[:space:]]*(-[[:space:]]*)?$1:[[:space:]]*(.+)$/\2/p" "$EVDIR/WAIVERS.md" 2>/dev/null | head -1)"
  [ -n "$w" ] || w="$(ledger_waivers "$REPO" "$BRANCH" | awk -F'\t' -v r="$1" '$1 == r { print $2; exit }')"
  [ -n "$w" ] && { echo "$w"; return 0; }; return 1
}
# shellcheck source=/dev/null
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/selection.sh" || return 1
# shellcheck source=/dev/null
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/records.sh" || return 1   # _r_record, _r_current, _r_tip, _r_r5_now

# _r_push_spec: "<source> <destination>" of the push in the command: the first two words after the verb that are not options
# (the remote, then the refspec), options that take a value skipped, read from the segment of a compound command that matches the gate's push pattern (P_push, from gate.sh), not the first one that holds the word push; HEAD and an empty destination when none is named.
_r_push_spec() {
  local t=() w=() x seen=0 skip=0 spec
  read -ra t <<<"$(command_skeleton_dequoted "$MCMD" | tr ';&|' '\n\n\n' | grep -E "$P_push" | head -1)"
  for x in "${t[@]}"; do
    if [ "$seen" = 0 ]; then [ "$x" = push ] && seen=1; continue; fi
    if [ "$skip" = 1 ]; then skip=0; continue; fi
    case "$x" in -o | --push-option | --repo | --receive-pack | --exec) skip=1 ;; -*) ;; *) w+=("$x") ;; esac
  done
  spec="${w[1]:-}"; spec="${spec#+}"
  if [ -z "$spec" ]; then echo "HEAD "; elif [[ "$spec" == *:* ]]; then echo "${spec%%:*} ${spec#*:}"; else echo "$spec $spec"; fi
}
_r_pushed_ref() { if [ -n "${PUSH_REF:-}" ]; then echo "$PUSH_REF"; return; fi; local s; s="$(_r_push_spec)"; echo "${s%% *}"; }
# _r_push_dest: the branch a push updates, as a short name; the current branch when the command names none
_r_push_dest() { local s d; s="$(_r_push_spec)"; d="${s#* }"; d="${d#refs/heads/}"; echo "${d:-$BRANCH}"; }

_r_gate_pair() { # a failed then a passed Run (or a declared red then a passed Run) after the scope's first commit's parent
  local first t0 p="$(ledger_path "$REPO")"; first="$(git -C "$REPO" rev-list "$SCOPE" 2>/dev/null | tail -1)"
  t0="$(git -C "$REPO" log -1 --format=%ct "$first^" 2>/dev/null)"; t0="${t0:-0}"
  [ -r "$p" ] || return 1
  jq -R -r --arg b "$BRANCH" --argjson t "$t0" 'fromjson? | select(.branch == $b and (.kind == "run" or .kind == "red")) | select((.at | fromdateiso8601? // 0) >= $t)
    | [(.at | fromdateiso8601? // 0), (if .kind == "red" or .status == "failed" then "F" else "P" end)] | @tsv' "$p" 2>/dev/null \
    | sort -s -n -k1,1 | awk -F'\t' '$2 == "F" { f = 1 } $2 == "P" && f { ok = 1 } END { exit !ok }'
}
_r_have_runs() { [ -n "$(_ledger_read "$REPO" 'select(.kind == "run" and .branch == $b) | 1' --arg b "$BRANCH" | head -1)" ] || [ -n "$(ledger_declared_gates "$REPO" "$BRANCH" | head -1)" ]; }

# _r_commit_all: true when the commit will take more than what is staged now (-a, --all, -o, a pathspec after --, or a git add in the
# same command), so the staged diff the hook can see is not what gets committed
_r_commit_all() { [ "${WORK:-0}" = 1 ]; }
_r_commit_paths() {
  if [ -n "${UNKNOWN:-}" ]; then printf '%s\n' "$CHANGES"
  else git -C "$REPO" diff --cached --no-renames --name-only; fi
}

# Added lines of the change under review, "<path>:<line>:<text>": the staged diff at commit, the scope otherwise
# fails (status 1, nothing printed) when git cannot read the change
_r_added() {
  local o
  if [ "$1" = commit ]; then o="$(git -C "$REPO" diff "${DIFF[@]:---cached}" -U0 --no-color -- "${SELECTED[@]}" 2>/dev/null)" || return 1
  else [ -n "$SCOPE" ] || return 1; o="$(git -C "$REPO" log -p -U0 --no-color --format= "$SCOPE" 2>/dev/null)" || return 1; fi
  awk '/^\+\+\+ b\// { f = substr($0, 7); next } /^@@ / { split($3, a, ","); n = substr(a[1], 2) + 0; next } /^\+/ && f != "" { print f ":" n ":" substr($0, 2); n++ }' <<<"$o"
}
# _r_change_evidence <moment>: what R7, R8 and R9 read, for the pass line: at a commit the staged tree (git write-tree of the index), at a push the scope range
_r_change_evidence() {
  local t od tmp
  if [ "$1" = commit ]; then
    # hashed into a throwaway object directory, from a copy of the index, so the gate writes nothing to the repo's object
    # store or its index: write-tree on the real index would rewrite its cache-tree extension (I3)
    local idx; od="$(git -C "$REPO" rev-parse --path-format=absolute --git-path objects 2>/dev/null)" || return 1
    idx="$(git -C "$REPO" rev-parse --path-format=absolute --git-path index 2>/dev/null)" || return 1
    tmp="$(mktemp -d)" || return 1
    [ ! -f "$idx" ] || cp "$idx" "$tmp/index" || { rm -rf "$tmp"; return 1; }
    t="$(GIT_INDEX_FILE="$tmp/index" GIT_OBJECT_DIRECTORY="$tmp" GIT_ALTERNATE_OBJECT_DIRECTORIES="$od" git -C "$REPO" write-tree 2>/dev/null)"; local rc=$?
    rm -rf "$tmp"; [ "$rc" -eq 0 ] || return 1
    if _r_commit_all; then echo "staged tree $t, and the working-tree diff against HEAD the command takes"; else echo "staged tree $t"; fi
  else echo "scope $SCOPE (git log -p of $(git -C "$REPO" rev-list "$SCOPE" 2>/dev/null | wc -l | tr -d ' ') commits, tip ${HEADSHA:0:12})"; fi
}
# _r_cnl <what could not be read>: a git read failed; sets RV, RW and RL
_r_cnl() { RV=cnl; RW="git could not read $1 in $REPO"; RL="$RW"; }
# _r_section_ok <FILE> <n> <heading>: the bundled copy has that heading outside any fence (CommonMark fences)
_r_section_ok() {
  [ -f "$MDIR/$1" ] || return 1
  awk -v n="$2" -v h="$3" '
    { l = $0 }
    fence == "" { sp = 0; while (sp < 3 && substr(l, sp + 1, 1) == " ") sp++ }
    fence == "" && match(substr(l, sp + 1), /^(````*|~~~~*)/) { fence = substr(l, sp + 1, RLENGTH); next }
    fence != "" { sp = 0; while (sp < 3 && substr(l, sp + 1, 1) == " ") sp++; t = substr(l, sp + 1); if (t ~ /^(````*|~~~~*)[ \t]*$/ && substr(t, 1, 1) == substr(fence, 1, 1) && length(t) >= length(fence)) fence = ""; next }
    match(l, /^#+ +/) { t = substr(l, RLENGTH + 1); sub(/[ \t]+$/, "", t); if (t == n " " h || t == n ". " h) { ok = 1; exit } }
    END { exit !ok }' "$MDIR/$1"
}
_R7_NAMES='SPEC|TDD-ROADMAP|COMPLIANCE-AUDIT|PHASE0-FINDINGS|E2E-TEST-RESULTS|CODE-REVIEW'
_R7_RE="(^|[^[:alnum:]_.-])([A-Za-z0-9_./-]*/)?((($_R7_NAMES)\\.md)|BRUNO-RUN-REPORT\\.json)(([[:space:]]*(§|Q)[0-9])|#[A-Za-z0-9])"
# _r_r7_skip <changed file> <directory prefix written> <name> <text after the name>: true when the citation is not local-only
_r_r7_skip() {
  local f="$1" pre="$2" name="$3" rest="$4" dir sec head; dir="$(dirname "$f")"; [ "$dir" = . ] && dir=""
  git -C "$REPO" ls-files --error-unmatch -- "$pre$name" >/dev/null 2>&1 && return 0
  git -C "$REPO" ls-files --error-unmatch -- "${dir:+$dir/}$pre$name" >/dev/null 2>&1 && return 0
  if [[ "$name" = *.md && -z "$pre" && "$rest" =~ ^[[:space:]]*§([0-9][0-9.]*)[[:space:]]+(.*[^[:space:].,;:\)]) ]]; then
    sec="${BASH_REMATCH[1]%.}"; head="${BASH_REMATCH[2]}"
    while [ -n "$head" ]; do _r_section_ok "$name" "$sec" "$head" && return 0; [[ "$head" == *" "* ]] || break; head="${head% *}"; done
  fi
  return 1
}
_r_r7() {
  local ent f ln txt left rest pre name hit="" added
  added="$(_r_added "$1")" || { _r_cnl "the change under review"; return 0; }
  while IFS= read -r ent; do
    f="${ent%%:*}"; ent="${ent#*:}"; ln="${ent%%:*}"; txt="${ent#*:}"
    { grep -qE '[[:upper:]][[:upper:][:digit:]]+-[[:digit:]]+' <<<"$txt" || grep -qi attach <<<"$txt"; } && continue
    left="$txt"      # every citation on the line is judged, not only the first
    while [[ "$left" =~ $_R7_RE ]]; do
      pre="${BASH_REMATCH[2]}"; name="${BASH_REMATCH[3]}"; rest="${left#*"$pre$name"}"; left="$rest"
      _r_r7_skip "$f" "$pre" "$name" "$rest" || hit="${hit}${f}:${ln} cites ${name}"$'\n'
    done
  done <<<"$added"
  RL="${hit%$'\n'}"; [ -z "$RL" ]
}
_r_r8() {
  local p nn on hit="" oref=HEAD paths revs
  if [ "$1" != commit ]; then revs="$(git -C "$REPO" rev-list "$SCOPE" 2>/dev/null)" || { _r_cnl "the scope $SCOPE"; return 0; }; oref="$(tail -1 <<<"$revs")^"; fi
  if [ "$1" = commit ]; then paths="${PRESENT-$(_r_commit_paths)}"; else paths="$(_r_scope_paths)"; fi || { _r_cnl "the paths of the change"; return 0; }
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    if [ "$1" != commit ]; then
      local entry
      entry="$(git -C "$REPO" --literal-pathspecs ls-tree "${HEADSHA:-HEAD}" -- "$p" 2>/dev/null)" || { _r_cnl "$p"; return 0; }
      [ -n "$entry" ] || continue
      nn="$(_r_nlines "${HEADSHA:-HEAD}:$p")" || { _r_cnl "HEAD:$p"; return 0; }
    elif _r_commit_all; then [ -r "$REPO/$p" ] || { _r_cnl "$p"; return 0; }; nn="$(wc -l < "$REPO/$p")"
    else nn="$(_r_nlines ":$p")" || { _r_cnl ":$p (the index)"; return 0; }; fi
    nn="${nn// /}"
    [ "$nn" -gt 300 ] || continue
    if git -C "$REPO" cat-file -e "$oref:$p" 2>/dev/null; then on="$(_r_nlines "$oref:$p")" || { _r_cnl "$oref:$p"; return 0; }; else on=0; fi   # absent before: a new file
    [ "$nn" -gt "$on" ] && hit="${hit}${p} is ${nn} lines (was ${on})"$'\n'
  done <<<"$paths"
  RL="${hit%$'\n'}"; [ -z "$RL" ]
}
# _r_nlines <rev:path>: the line count of a blob; fails when git cannot read it (the pipe form would count zero)
_r_nlines() { local c; c="$(git -C "$REPO" show "$1" 2>/dev/null && echo .)" || return 1; c="${c%.}"; printf '%s' "$c" | wc -l | tr -d ' '; }
_r_body() { # the PR/MR body from the command line; prints it, or returns 1 when it cannot be read (editor, --fill, --web, stdin)
  local tok prev="" body="" got=0 f; local -a toks=()
  while IFS= read -r -d '' tok; do toks+=("$tok"); done < <(printf '%s' "$MCMD" | awk -v RS='\0' '
    { s = $0; n = length(s); q = ""; cur = ""; has = 0
      for (i = 1; i <= n; i++) { c = substr(s, i, 1)
        if (q == "" && (c == " " || c == "\t" || c == "\n")) { if (has) { printf "%s%c", cur, 0; cur = ""; has = 0 }; continue }
        if (q == "" && (c == "\"" || c == "\047")) { q = c; has = 1; continue }
        if (q != "" && c == q) { q = ""; continue }
        if (q != "\047" && c == "\\" && i < n) { i++; c = substr(s, i, 1) }
        cur = cur c; has = 1 }
      if (has) printf "%s%c", cur, 0 }')
  for tok in "${toks[@]}"; do
    case "$prev" in
      --body | -b | --description) body="${body}${tok}"$'\n'; got=1 ;;
      -d) if [[ "$MCMD" == *glab* ]]; then body="${body}${tok}"$'\n'; got=1; fi ;;
      --body-file | -F) f="$tok"; [ "$f" != - ] || return 1; [[ "$f" = /* ]] || f="$PWD/$f"; [ -r "$f" ] || return 1; body="${body}$(cat "$f")"$'\n'; got=1 ;;
    esac
    case "$tok" in --body=* | --description=*) body="${body}${tok#*=}"$'\n'; got=1 ;; --fill | --web | -w | -f) return 1 ;; esac
    prev="$tok"
  done
  [ "$got" = 1 ] || return 1; printf '%s' "$body"
}

# rules_for <mode> <moment> <final>: the rules a moment evaluates. Autonomous at a final moment evaluates the whole set.
rules_for() {
  case "$2:$1:$3" in
    commit:*) echo "R1 R10 R7 R8" ;;
    push:autonomous:1) echo "R1 R10 R2 R3 R4 R5 R6 R7 R8" ;;
    push:*) echo "R2 R3 R4 R5 R6" ;;
    pr-open:autonomous:*) echo "R1 R10 R2 R3 R4 R5 R6 R7 R8 R9" ;;
    pr-open:*) echo "R5 R9" ;;
  esac
}
# rule_outcome <id> <moment> <mode> <final> <RV>: for a miss (miss or cnl) sets OUTC (advise|deferred|refuse|could-not-look), BLK (1 when it
# blocks) and SOFT (1 for a rule that only advises here: R7, R8, and R5 at a push that is not a final moment)
rule_outcome() {
  local id="$1" m="$2" mode="$3" final="$4" rv="$5"
  SOFT=0; BLK=0
  if [ "$id" = R1 ] && [ "$mode" = autonomous ] && [ "$m" = commit ]; then final=1; fi
  { [ "$id" = R7 ] || [ "$id" = R8 ] || { [ "$id" = R5 ] && [ "$m" = push ] && [ "$final" = 0 ]; }; } && SOFT=1
  if [ "$rv" = cnl ]; then OUTC=could-not-look; { [ "$mode" = learn ] || { [ "$mode" = autonomous ] && [ "$final" = 0 ]; }; } || BLK=1
  elif [ "$SOFT" = 1 ]; then OUTC=advise; [ "$mode" = autonomous ] && [ "$id" = R5 ] && OUTC=deferred
  elif [ "$mode" = learn ]; then OUTC=advise
  elif [ "$mode" = autonomous ] && [ "$final" = 0 ]; then OUTC=deferred
  else OUTC=refuse; BLK=1; fi
}

# rule_eval <id> <moment>: the caller decides which rules belong to a moment; this decides whether the condition holds.
# At commit the staged diff is read, at every other moment the scope. R1 also reads MODE, the mode the caller resolved.
rule_eval() {
  local id="$1" m="$2" w paths s; RV=pass; RE=""; RW=""; RL=""
  if [ "${UNKNOWN:-0}" = 1 ] || { [ "${TREE_ONLY:-0}" = 1 ] && [ "$id" != R3 ]; }; then
    RV=cnl; RW="Cannot determine the selected changes. Run a separate command with explicit paths or a single ref."; return 0
  fi
  case "$id" in
    R1 | R10) if [ "$m" = commit ]; then paths="$(_r_commit_paths)"; else paths="$(_r_scope_paths)"; fi || { _r_cnl "the paths"; return 0; }
        if [[ $m == commit ]]; then [[ -n ${S1_PATHS:-} ]]; else _s1_paths "$paths"; fi || { RV=na; RW="the change has no production inputs"; return 0; }
        [ "$id" = R1 ] || [ -n "${SPECFILE:-}" ] || { RV=na; RW="no spec found (F6), so there is no checklist to ask for; R1 is the rule that says so"; return 0; } ;;
    R2 | R3 | R4 | R6) [ -n "$SCOPE" ] || { RV=na; RW="no commits in scope"; return 0; }
        paths="$(_r_scope_paths)" || { _r_cnl "the scope"; return 0; }
        { [ "${TREE_ONLY:-0}" = 1 ] && [ "$id" = R3 ]; } || _r_any "$([ "$id" = R2 ] || [ "$id" = R6 ] && echo prod || echo code)" <<<"$paths" || { RV=na; RW="the scope has no $([ "$id" = R3 ] || [ "$id" = R4 ] && echo code || echo 'product code')"; return 0; } ;;
    R5) [ -n "$SCOPE" ] || { RV=na; RW="no commits in scope"; return 0; } ;;
    R7 | R8) if [ "$m" != commit ]; then   # a scope with no commits has nothing to read
        [ -n "$SCOPE" ] || { RV=na; RW="no commits in scope"; return 0; }
        s="$(git -C "$REPO" rev-list --count "$SCOPE" 2>/dev/null)" || { _r_cnl "the scope $SCOPE"; return 0; }
        [ "$s" != 0 ] || { RV=na; RW="no commits in scope"; return 0; }
      fi ;;
  esac
  if [ "$id" != R1 ] && w="$(_r_waived "$id")" && [ "$id" != R7 ] && [ "$id" != R8 ]; then RV=waived; RW="$w"; return 0; fi
  if [[ $id =~ ^R(4|5|10)$ && ${SPEC_DATA:-} == *'**Review level:** Minor'* ]]; then
    _s1_check
    RE="$SPECFILE"
    if [[ $S1_LEVEL != Minor ]]; then RV=miss; RW="$S1_RESULT"
    elif [[ $id != R10 ]]; then
      local label=Audit
      [[ $id != R4 ]] || label=Review
      # Review the last commit changing anything outside the combined record.
      local revision
      revision="$(_sel_git log -1 --format=%H "$HEADSHA" -- . ":(exclude,literal)${SPECFILE#"$REPO/"}")"
      if [[ -z $revision ]] || ! grep -Fxq "**$label:** Passed $revision" <<<"$SPEC_DATA" ||
         ! grep -Eq '^\*\*Results:\*\* Passed .+' <<<"$SPEC_DATA"; then
        RV=miss; RW="Update the results and ${label,,} for the current revision in the Minor record."
      fi
    fi
    return 0
  fi
  case "$id" in
    R1) RV=miss
        RW='S1 evidence is missing or inconsistent. Ask the human lead to approve the matching record or specification and companion before production work.'
        _s1_check
        case "$S1_LEVEL" in
          Standard|Critical|Minor) RV=pass; RE="$SPECFILE"; RW="" ;;
          unavailable) RV=cnl; RW="$S1_UNAVAILABLE" ;;
          *) [ -z "$S1_RESULT" ] || RW="$S1_RESULT" ;;
        esac ;;
    R2) _r_have_runs || { RV=cnl; RW="no quality-gate run recognised or declared for this branch (F7). $_R_PIPED"; return 0; }
        _r_gate_pair || { RV=miss; RW="no failed Run followed by a passed Run in the ledger for this branch. $_R_PIPED"; }; RE="$(ledger_path "$REPO")" ;;
    R3) _r_have_runs || { RV=cnl; RW="no quality-gate run recognised or declared for this branch (F7). $_R_PIPED"; return 0; }
        local ref tree; ref="$([ "$m" = pr-open ] && echo HEAD || _r_pushed_ref)"
        tree="$(git -C "$REPO" rev-parse -q --verify "${HEADSHA:-$ref}^{tree}" 2>/dev/null)" || { RV=cnl; RW="cannot resolve the pushed ref '$ref'"; return 0; }
        RE="$(ledger_path "$REPO")"
        [ -n "$(_ledger_read "$REPO" 'select(.kind == "run" and .status == "passed" and .tree == $t) | 1' --arg t "$tree" | head -1)" ] \
          || { RV=miss; RW="no passed Run for tree ${tree:0:12} (the tree of $ref) in the ledger. $_R_PIPED"; } ;;
    R4) _r_record CODE-REVIEW.md review sddflow:review || { [ "$RV" = cnl ] || RV=miss; return 0; }
        _r_current CODE-REVIEW.md ;;
    R5) _r_record COMPLIANCE-AUDIT.md audit sddflow:audit || { [ "$RV" = cnl ] || RV=miss; return 0; }
        _r_current COMPLIANCE-AUDIT.md || return 0
        [ -n "${SPECFILE:-}" ] || { RV=cnl; RW="no spec found (F6), so the audit's spec hash cannot be compared (${SPECWHY:-F6 failed})"; return 0; }
        _r_r5_now "$m" || return 0
        w="$(_r_recshow '[.findings[] | select(.kind == "rule-conflict" and .priority != "CRITICAL") | .id] | join(", ")')"
        [ -z "$w" ] || { RV=cnl; RW="$RE has a rule-conflict below CRITICAL ($w); a rule-conflict is always CRITICAL, so the audit cannot be read as made; run sddflow:audit again"; } ;;
    R6) _r_record E2E-TEST-RESULTS.md e2e sddflow:e2e || { [ "$RV" = cnl ] || RV=miss; return 0; }
        local ra full; ra="$(jq -r .ran_against <<<"$REC")"
        full="$(git -C "$REPO" rev-parse -q --verify "$ra^{commit}" 2>/dev/null)" || { RV=miss; RW="$RE ran against $(_r_recshow .ran_against), which is not a commit in $REPO, so it is not in scope"; return 0; }
        git -C "$REPO" rev-list "$SCOPE" 2>/dev/null | grep -qx "$full" || { RV=miss; RW="$RE ran against $(_r_recshow '.ran_against[0:12]'), outside the scope $SCOPE"; } ;;
    R10) _r_r10 "$m" ;;
    R7) _r_r7 "$m" || { [ "$RV" = cnl ] || RV=miss; }; [ "$RV" = pass ] && { RE="$(_r_change_evidence "$m")" || _r_cnl "the staged tree"; } ;;
    R8) _r_r8 "$m" || { [ "$RV" = cnl ] || RV=miss; }; [ "$RV" = pass ] && { RE="$(_r_change_evidence "$m")" || _r_cnl "the staged tree"; } ;;
    R9) local body; body="$(_r_body)" || { RV=cnl; RW="the PR/MR body cannot be read from the command (editor, --fill, --web or stdin); give it with --body-file"; return 0; }
        RE="the PR/MR body given on the command (${#body} characters)"
        grep -qiE '^[[:space:]>*_#-]*Worst' <<<"$body" || { RV=miss; RW="the body has no 'Worst' line"; return 0; }
        grep -qi 'could not verify' <<<"$body" || { RV=miss; RW="the body has no 'Could not verify' line"; return 0; }
        if [ -f "$EVDIR/CODE-REVIEW.md" ]; then   # 3.9 "R9 and the review block": the body's Worst line holds the block's worst
          w="$RE"; _r_record CODE-REVIEW.md review sddflow:review || { RV=cnl; RW="the review record cannot be compared with the body: $RW"; RE="$w"; return 0; }
          RE="$w"; local wl; wl="$(grep -iE -m1 '^[[:space:]>*_#-]*Worst' <<<"$body")"
          # compared in jq, as one value with the white space around it removed: never split, never read as a pattern
          jq -e --arg l "$wl" '(.worst | sub("^\\s+"; "") | sub("\\s+$"; "")) as $w | ($l | ascii_downcase) | contains($w | ascii_downcase)' >/dev/null 2>&1 <<<"$REC" \
            || { RV=miss; RW="the body's Worst line ($(_r_show "$wl")) does not contain the review record's worst, $(_r_recshow .worst)"; return 0; }
        fi
        unlisted="$({ ledger_waivers "$REPO" "$BRANCH"; sed -nE 's/^[[:space:]]*(-[[:space:]]*)?(R[0-9]+):.*/\2\t/p' "$EVDIR/WAIVERS.md" 2>/dev/null; } | cut -f1 | sort -u | while read -r s; do
          [ -z "$s" ] || grep -qE "(^|[^[:alnum:]])$s([^[:alnum:]]|$)" <<<"$body" || echo "$s"; done)"   # R1 is not the R1 of R10
        [ -z "$unlisted" ] || { RV=miss; RW="the body does not list each waiver in force (missing: $(tr '\n' ' ' <<<"$unlisted"))"; } ;;
  esac
  return 0
}
