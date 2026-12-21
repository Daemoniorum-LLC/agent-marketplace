# The full classifier: four bounded awk passes (command-intent-bound.sh). Sourced by lib/command-intent.sh, which
# also defines _ci_part_set, _ci_unread and the fast tiers that answer before this runs (command-intent-fast.sh).

# Sets _CI_VERDICT (execute | mention | none | ambiguous), and _CI_KIND and _CI_REASON when ambiguous.
_ci_classify_full() {
  local cmd="$1" pattern="$2" status flat intent skeleton first_pass executed
  _ci_part_set "$cmd" status; status="$_CI_PART_OUT"
  _CI_VERDICT="ambiguous"
  _ci_unread && return 0
  case "$status" in
    hard:*) _ci_status_kind "$status"; return 0 ;;
  esac
  _ci_set_kind structure

  # First pass: the raw text plus the continuation-joined, per-word-dequoted
  # text, so `"gh" pr create` and a line-continued trigger get past it.
  _ci_part_set "$cmd" flat; flat="$_CI_PART_OUT"
  _ci_unread && return 0
  first_pass="$cmd"$'\n'"$flat"
  if ! grep -qE "$pattern" <<<"$first_pass"; then
    _CI_VERDICT="none"
    return 0
  fi

  _ci_part_set "$cmd" skel; skeleton="$_CI_PART_OUT"
  _ci_unread && return 0
  [ "$skeleton" = "GATE-AMBIGUOUS" ] && return 0

  # Two readings of what runs; the stricter wins. The skeleton is the
  # original one (quotes masked), the intent text is 's.
  _ci_part_set "$cmd" intent; intent="$_CI_PART_OUT"
  _ci_unread && return 0
  executed="$skeleton"$'\n'"$intent"
  if grep -qE "$pattern" <<<"$executed"; then
    _CI_VERDICT="execute"
  elif [ "$status" = "soft" ]; then
    :
  elif _ci_herestring_floor "$cmd"; then
    _CI_REASON="it feeds a here-string (<<<) to a command that may read it as code"
    _ci_unread || true   # a sentinel from the legacy pass makes this not-checked / too-complex instead
  else
    _CI_VERDICT="mention"
  fi
}

# Review finding (high): develop's skeleton called any here-string
# ambiguous; read properly, it missed stdin by other names (`bash //dev/stdin <<<…`,
# `exec <<<…; bash`). A mention is ambiguous wherever develop's reading was: never
# weaker than develop, never stricter (a Doc that QUOTES `<<<` stays a mention).
_ci_herestring_floor() {
  case "$1" in *"<<<"*) ;; *) return 1 ;; esac
  _ci_part_set "$1" legacy
  [ "$_CI_PART_OUT" = "GATE-AMBIGUOUS" ] || [ "$_CI_PART_OUT" = "$_CI_UNREAD" ] || [ "$_CI_PART_OUT" = "$_CI_COMPLEX" ]
}
