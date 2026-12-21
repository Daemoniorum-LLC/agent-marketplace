# One selection per moment. Never evaluate command text or stage work in the user's index.
# git-globals.sh holds the one list of core keys that run a program (_gg_core_runs_program, spec 07 §3.11).
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/git-globals.sh" || return 1
_sel_git() { git -C "$REPO" "$@" 2>/dev/null; }

# Accept a small literal subset. Preserve quoted spaces. Reject expansion, multiple
# operations and commands which can change the source before the selected verb.
_sel_args() {
  local line prefix tok
  line="$(printf '%s\n' "$MCMD" | awk -v verb="$MOMENT" '
    BEGIN { RS="[;&|\n]" }
    $0 ~ "(^|[ \t(])git[ \t]+(-[Cc][ \t]+[^ \t]+[ \t]+)?" verb "([ \t)]|$)" {
      if (++n > 1) exit 1
      print $0
    }
    END { if (n != 1) exit 1 }')" || return 1
  prefix="${MCMD%%"$line"*}"
  [[ -z $prefix || $prefix =~ ^[[:space:]]*cd[[:space:]][^\;\&\|]+\&\&$ || $prefix =~ ^echo[[:space:]][^\;\&\|]+\;$ ]] || {
    if [[ $MOMENT = commit && $prefix =~ ^git[[:space:]]add[[:space:]]([-A-Za-z0-9_./]+)[[:space:]]*\&\&$ ]]; then
      BEFORE_ADD="${BASH_REMATCH[1]}"
    elif [[ $MOMENT != push || ! $prefix =~ ^git[[:space:]](stash[[:space:]]push|add[[:space:]]-A)[[:space:]]*(\&\&|\;|\|\|)$ ]]; then return 1; fi
  }
  [[ $MCMD != *GIT_INDEX_FILE* && $line != *'$'* && $line != *'\'* && $line != *'`'* ]] || return 1
  [[ $line =~ ^[[:space:]]*\(?git[[:space:]] ]] || return 1
  [[ $line != *'<'* && $line != *'>'* ]] || return 1
  # A per-command push setting could select extra sources, and a core key that names a program (core.sshCommand,
  # core.hooksPath, …) runs it inside the push: neither is a plain setting.
  [[ ! $line =~ [[:space:]]-c[[:space:]] ]] || {
    [[ $MOMENT = push && $line =~ ^[[:space:]]*git[[:space:]]+-c[[:space:]]+(core[.][a-zA-Z]+)=[[:alnum:]]+[[:space:]]+ ]] || return 1
    ! _gg_core_runs_program "${BASH_REMATCH[1],,}" || return 1
  }
  ARGS=()
  while IFS= read -r -d '' tok; do ARGS+=("$tok"); done < <(
    awk -v verb="$MOMENT" '
    { sub("^[ \t(]*git[ \t]+(-[Cc][ \t]+[^ \t]+[ \t]+)?" verb, "")
      sub(/\)[ \t]*$/, "")
      for(i=1;i<=length;i++) {
        c=substr($0,i,1)
        if (!q && c ~ /[ \t]/) { if(has) printf "%s%c",w,0; w=""; has=0; continue }
        has=1
        if (!q && (c=="\047" || c=="\"")) {q=c; continue}
        if (q==c) {q=""; continue}
        w=w c
      }
      if(q) exit 1
      if(has) printf "%s%c",w,0
      printf "END%c",0
    }' <<<"$line")
  ((${#ARGS[@]})) && [ "${ARGS[-1]:-}" = END ] || return 1
  unset 'ARGS[-1]'
}

_sel_push() {
  local x skip=0 src ref resolved
  local -a operands=()
  for x in "${ARGS[@]}"; do
    if ((skip)); then skip=0; continue; fi
    case "$x" in
      --repo) continue ;;
      --repo=*) operands+=("${x#*=}") ;;
      -o|--push-option|--receive-pack|--exec) skip=1 ;;
      -u|-f|--force|--force-with-lease*|--set-upstream|--atomic|--no-verify|--dry-run|--push-option=*|--quiet|-q|-v|--) ;;
      -*|*'*'*|*'?'*|*'['*) return 1 ;;
      *) operands+=("$x") ;;
    esac
  done
  if (( !skip && ${#operands[@]} < 2 )); then
    # Without a configured remote the only comparison we can offer is HEAD.
    local remotes
    remotes="$(_sel_git remote)" || return 1
    [ -z "$remotes" ] && [ -n "$BRANCH" ] && [ -n "$HEADSHA" ] || return 1
    TREE_ONLY=1; PUSH_REF=HEAD; return 0
  fi
  (( !skip && ${#operands[@]} == 2 )) || return 1
  [ -n "${operands[0]}" ] || return 1
  ref="${operands[1]#+}"; src="${ref%%:*}"
  DEST="${ref#*:}"; DEST="${DEST#refs/heads/}"
  [ "$DEST" != HEAD ] || DEST="$BRANCH"
  _sel_git check-ref-format "refs/heads/$DEST" || return 1
  DEST_KNOWN=1
  [ -n "$BRANCH" ] && [ -n "$HEADSHA" ] || return 1
  case "$src" in
    HEAD|"refs/heads/$BRANCH"|"$BRANCH") ;;
    HEAD~[0-9]*) [[ $src =~ ^HEAD~[0-9]+$ ]] || return 1 ;;
    *) return 1 ;;
  esac
  resolved="$(_sel_git rev-parse --verify --end-of-options "$src^{commit}")" || return 1
  [ "$resolved" = "$HEADSHA" ] || [[ $src =~ ^HEAD~[0-9]+$ ]] || return 1
  PUSH_REF="$src"
  if [ "$resolved" != "$HEADSHA" ]; then
    HEADSHA="$resolved"; SCOPE="$resolved^!"; F3="inferred(explicit ancestor only)"
    # Only the tree comparison is independent of current branch records.
    TREE_ONLY=1
  fi
}

_sel_commit() {
  local x skip=0 sep=0 extra
  for x in "${ARGS[@]}"; do
    if ((skip)); then skip=0; continue; fi
    if ((!sep)); then
      case "$x" in
        --) sep=1; continue ;;
        -m|-F|--message|--file|-C|-c|--author|--date) skip=1; continue ;;
        -am|-qam) WORK=1; skip=1; continue ;;
        -a|--all) WORK=1; continue ;;
        -m?*|--message=*|-q|-s|-o|--only|--no-edit|--signoff|--no-verify|--allow-empty|-S) continue ;;
        -*) return 1 ;;
      esac
    fi
    case "$x" in ''|:*|/*|*'*'*|*'?'*|*'['*|*'..'*|*'~'*|*'{'*) return 1 ;; esac
    SELECTED+=("$x")
  done
  (( !skip )) || return 1
  if ((${#SELECTED[@]})); then
    [[ -z $BEFORE_ADD && $WORK = 0 && $PWD = "$REPO" && $MCMD != *' -C '* && $MCMD != *'cd '* ]] || return 1
    WORK=1
  fi
  if [ -n "$BEFORE_ADD" ]; then
    # A preceding add and --all select different sets of paths.
    (( !WORK )) || return 1
    extra="$(_sel_git diff --cached --name-only)" && [ -z "$extra" ] || return 1
    WORK=1
    [[ $PWD = "$REPO" ]] || return 1
    case "$BEFORE_ADD" in
      -A|--all|-u|--update) ;;
      -*|/*|*..*) return 1 ;;
      *) SELECTED+=("$BEFORE_ADD") ;;
    esac
    if [[ $BEFORE_ADD != -u && $BEFORE_ADD != --update ]]; then
      extra="$(_sel_git ls-files -o --exclude-standard -- "${SELECTED[@]}")" || return 1
    fi
  fi
  DIFF=(--cached)
  if ((WORK)); then [ -n "$HEADSHA" ] || return 1; DIFF=("$HEADSHA"); fi
  DIFF+=(--no-renames --no-ext-diff --no-textconv)
  CHANGES="$(_sel_git diff "${DIFF[@]}" --name-only -- "${SELECTED[@]}")" || return 1
  PRESENT="$(_sel_git diff "${DIFF[@]}" --name-only --diff-filter=d -- "${SELECTED[@]}")" || return 1
  if [ -n "${extra:-}" ]; then CHANGES+=$'\n'"$extra"; PRESENT+=$'\n'"$extra"; fi
  ! grep -q '^"' <<<"$CHANGES"
}

# F6 discovery takes place in the selected files. A path tracked in either
# HEAD or the index is never local evidence, even if recreated after deletion.
# Use only the selected snapshot. A companion is never a primary spec.
_s1_source() {
    S1_SOURCE="$HEADSHA:"
    if [ "$MOMENT" = commit ]; then
        if ((!WORK)); then S1_SOURCE=:
        elif grep -Fxq -- "$1" <<<"$CHANGES"; then
            grep -Fxq -- "$1" <<<"$PRESENT" || return 1
            S1_SOURCE=work
        fi
    fi
}

_s1_read() {
    local p="$1" mode
    _s1_source "$p" || return 1
    if [ "$S1_SOURCE" = work ]; then
        [ "$(realpath -- "$REPO/$p")" = "$REPO/$p" ] || return 1
    else
        if [ "$S1_SOURCE" = : ]; then mode="$(_sel_git ls-files -s -- "$p")" || return 1
        else mode="$(_sel_git ls-tree "$HEADSHA" -- "$p")" || return 1; fi
        [[ $mode = '100644 '* ]] || return 1
    fi
    _sel_read "$S1_SOURCE" "$REPO/$p" || return 1
    [[ $(printf %s "$data" | _sel_git hash-object --stdin) = "$hash" ]]
}

_sel_spec() {
    local p d files scoped="" idx="" key="${KEY#\#}" best=99 rank data hash S1_SOURCE
    local -a dirs
    PRIOR_DATA="" HUMAN_DATA="" LOG_DATA="" PROFILE_DATA="" SIBLINGS="" S1_LEVEL="" S1_RESULT=""
    read -ra dirs <<<"$_SDDFLOW_SPECS_DIRS"
    files=""
    if [ -n "$HEADSHA" ]; then
        files="$(_sel_git ls-tree -r --name-only "$HEADSHA" -- "${dirs[@]}" docs/PROFILE.md)" || return 1
    fi
    if [ "$MOMENT" = commit ]; then
        idx="$(_sel_git ls-files --cached -- "${dirs[@]}" docs/PROFILE.md)" || return 1
    fi
    if [ -n "$SCOPE" ]; then
        scoped="$(_sel_git log --no-renames --format= --name-only "$SCOPE" -- "${dirs[@]}" docs/PROFILE.md)" || return 1
    fi
    local tree="$files"
    files="$(printf '%s\n' "$files" "$idx" "${PRESENT:-}" | sort -u)" || return 1
    local ambiguous=0
    while IFS= read -r p; do
        [[ $p != \"* ]] || return 1
        [[ $p = *.md && $p != *-human.md && $p != *-decisions.md ]] || continue
        [[ $p =~ ^(docs/specs|specs|docs/spec|spec|docs/design|docs/rfcs|rfcs)/[^/]+\.md$ ]] || continue
        _s1_source "$p" || continue
        if [[ $S1_SOURCE == "$HEADSHA:" ]]; then grep -Fxq -- "$p" <<<"$tree" || continue; fi
        if [ "$S1_SOURCE" = : ]; then grep -Fxq -- "$p" <<<"$idx" || continue; fi
        if [ "$MOMENT" = commit ] && grep -Fxq -- "$p" <<<"$PRESENT"; then rank=1
        elif grep -Fxq -- "$p" <<<"$scoped"; then rank=1
        elif [ -n "$key" ] && [[ ${p##*/} =~ $key([^0-9]|$) ]]; then rank=1
        else continue; fi
        ((rank <= best)) || continue
        if ((rank == best)); then ambiguous=1; continue; fi
        ambiguous=0; best=$rank; SPECFILE="$REPO/$p"
    done <<<"$files"
    (( !ambiguous )) || return 1
    [ -n "$SPECFILE" ] || return 0
    p="${SPECFILE#"$REPO/"}"
    _s1_read "$p" || return 1
    SPEC_HASH="$hash"; SPEC_DATA="$data"
    if [[ $MOMENT == commit ]] && grep -Fxq -- "$p" <<<"$tree"; then
        _sel_read "$HEADSHA:" "$SPECFILE" || return 1
        PRIOR_DATA="$data"
    fi
    local sibling
    for sibling in "${p%.md}-human.md" "${p%.md}-decisions.md" docs/PROFILE.md; do
        _s1_source "$sibling" || return 1
        case "$S1_SOURCE" in
            :) grep -Fxq -- "$sibling" <<<"$idx" || continue ;;
            work) ;;
            *) grep -Fxq -- "$sibling" <<<"$tree" || continue ;;
        esac
        _s1_read "$sibling" && [ -n "$data" ] || return 1
        case "$sibling" in
            *-human.md) HUMAN_DATA="$data"; SIBLINGS+=h ;;
            *-decisions.md) LOG_DATA="$data"; SIBLINGS+=l ;;
            *) PROFILE_DATA="$data" ;;
        esac
    done
    return 0
}
_sel_read() {
  local path="${2#"$REPO/"}" attrs
  case "$1" in
    local|work)
      [ -f "$2" ] && [ ! -L "$2" ] || return 1
      [ ! -x "$2" ] && [ "$(wc -c <"$2")" = "$(LC_ALL=C tr -d '\000' <"$2" | wc -c)" ] || return 1
      data="$(cat "$2" && echo .)" || return 1
      hash="$(printf '%s' "${data%.}" | _sel_git hash-object --stdin)" || return 1
      if [ "$1" = work ]; then
        attrs="$(_sel_git check-attr filter -- "$path")" || return 1
        [[ $attrs = *': unspecified' ]] && [ "$hash" = "$(_sel_git hash-object --path="$path" "$2")" ] || return 1
      fi ;;
    *) hash="$(_sel_git rev-parse --verify "$1$path")" || return 1
       data="$(_sel_git cat-file blob "$hash" && echo .)" || return 1 ;;
  esac
  data="${data%.}"
}

prepare_selection() {
  SPECFILE=""; SPECWHY="no spec in selected files"; SPEC_DATA=""; SPEC_HASH=""
  WORK=0; SELECTED=(); BEFORE_ADD=""; CHANGES=""; PRESENT=""
  TREE_ONLY=0; DEST_KNOWN=0; DEST=""; PUSH_REF=""; UNKNOWN=1
  case "$MOMENT" in
    commit) _sel_args && _sel_commit || return 1 ;;
    push) _sel_args && _sel_push || return 1 ;;
  esac
  case "$SCOPE" in
    *..HEAD) SCOPE="${SCOPE%HEAD}$HEADSHA" ;;
    'HEAD^!') SCOPE="$HEADSHA^!" ;;
  esac
  S1_REGISTRY_STATE=""
  if [[ $MOMENT != commit ]] || _s1_paths "$CHANGES"; then
      _sel_spec || return 1
  fi
  UNKNOWN=0
}

S1_UNAVAILABLE='Check unavailable. Stop and restore Python 3, the installed plugin and its guides before retrying.'

# Resolve explicit runtime references in the selected registration files before
# exempting documentation or tests. An unreadable registration is ambiguous.
_s1_registry() {
    local p data hash S1_SOURCE files idx refs
    S1_REGISTRY_STATE=unknown
    S1_REGISTRY=""
    files="$(_sel_git ls-tree -r --name-only "$HEADSHA")" || return 1
    if [[ $MOMENT == commit ]]; then
        idx="$(_sel_git ls-files)" || return 1
        if ((WORK)); then files+=$'\n'"$PRESENT"; else files=$idx; fi
    fi
    while IFS= read -r p; do
        [[ $p =~ (^|/)(plugin|hooks|inventory|marketplace|GENERATED)\.json$ ]] || continue
        _s1_read "$p" || return 1
        refs="$(jq -r '.. | strings' <<<"$data")" || return 1
        S1_REGISTRY+=$'\n'"$refs"
    done <<<"$files"
    S1_REGISTRY_STATE=ready
}

_s1_registered() {
    [[ -n $S1_REGISTRY_STATE ]] || _s1_registry || return 0
    [[ $S1_REGISTRY_STATE != ready || $S1_REGISTRY == *"${1##*/}"* || $S1_REGISTRY == *"${1%/*}/"* ]]
}

_s1_paths() {
    local p
    S1_PATHS=""
    while IFS= read -r p; do
        [[ -n $p ]] || continue
        case "/$p" in
            */skills/*|*/agents/*|*/prompts/*|*/hooks/*|*/commands/*|*/.claude*/*|*/.codex*/*|*/.antigravity*/*|*/SKILL.md|*/AGENTS.md|*/CLAUDE.md|*/GEMINI.md|*/plugin.json|*/hooks.json) ;;
            */tests/*|*/test/*|*/__tests__/*|/specs/*.md|/spec/*.md|/rfcs/*.md|*/docs/*.md|*/docs/*.txt|*/README.md|/notes.md|/guide.md|*/CHANGELOG.md|*/LICENSE*)
                _s1_registered "$p" || continue ;;
        esac
        S1_PATHS+="${S1_PATHS:+$'\n'}$p"
    done <<<"$1"
    [[ -n $S1_PATHS ]]
}

_s1_check() {
    [[ -z ${S1_LEVEL:-} ]] || return 0
    local rc paths
    if [[ $MOMENT != commit ]]; then
        paths="$(_r_scope_paths)" || { S1_LEVEL=unavailable; return; }
        _s1_paths "$paths" || :
    fi
    S1_RESULT="$(bash "$HERE/../skills/spec/clarify-check.sh" --selected "${SPECFILE##*/}" "$SIBLINGS" \
        3<<<"$SPEC_DATA" 4<<<"$HUMAN_DATA" 5<<<"$LOG_DATA" 6<<<"$PROFILE_DATA" 7<<<"$S1_PATHS" 8<<<"$PRIOR_DATA" 2>/dev/null)" && rc=0 || rc=$?
    case "$rc:$S1_RESULT" in
        0:Minor|0:Standard|0:Critical) S1_LEVEL=$S1_RESULT ;;
        1:'S1 evidence '*|1:'Decision pending.'*) S1_LEVEL=missing ;;
        *) S1_LEVEL=unavailable; S1_RESULT="$S1_UNAVAILABLE" ;;
    esac
}
