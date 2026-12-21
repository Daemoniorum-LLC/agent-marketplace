#!/usr/bin/env bash
# contextflow Stop hook. Measures the context from the transcript. Over the threshold it asks once for a handoff,
# checks it on the next Stops, and says when it is ready. It never asks a fresh conversation that starts over the
# threshold, nor before minTurnsBetweenClears turns after a clear (spec P6). A handoff the session works on past
# (more than CF_RETIRE_GROWTH tokens, or a drop under the threshold) is retired, so a later clear cannot load stale
# notes. Fails open: what it cannot act on lets the stop through; anything outside spec section 5's silent cases is
# logged.
HOOKS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$HOOKS_DIR/lib/config.sh"
. "$HOOKS_DIR/lib/measure.sh"
. "$HOOKS_DIR/lib/handoff.sh"
. "$HOOKS_DIR/lib/owner.sh"

command -v jq >/dev/null 2>&1 || { cf_log "$HOME/.claude/contextflow" "stop: jq not found; contextflow is inactive"; exit 0; }
input=$(cat)
sid=$(jq -r '.session_id // empty' <<<"$input" 2>/dev/null)
tp=$(jq -r '.transcript_path // empty' <<<"$input" 2>/dev/null)
cwd=$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null)
cwd=${cwd:-$PWD}
[[ -n "$sid" && -n "$tp" ]] || exit 0

repo=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null)
dir=$(cf_state_dir "$cwd")
cf_load_config "$repo"
cf_enabled || { [[ -z "$CF_CONFIG_PROBLEM" ]] || cf_log "$dir" "stop $sid: $CF_CONFIG_PROBLEM"; exit 0; }
mkdir -p "$dir" 2>/dev/null || { cf_log "$dir" "stop $sid: cannot create $dir"; exit 0; }

prev=$(cat "$dir/seen-$sid" 2>/dev/null)
[[ -n "$prev" ]] || cf_prune "$dir"  # a session new to this worktree: prune old session files
IFS='|' read -r tokens model turn < <(cf_measure_settled "$tp" "$prev" "$dir") || exit 0
[[ "$tokens" =~ ^[0-9]+$ && -n "$turn" ]] || exit 0
{ printf '%s\n' "$turn" > "$dir/seen-$sid"; } 2>/dev/null || cf_log "$dir" "stop $sid: cannot write seen-$sid"
read -r thr win known < <(cf_threshold "$model")
if ! [[ "$thr" =~ ^[0-9]+$ && "$win" =~ ^[0-9]+$ && "$win" -gt 0 ]]; then
  cf_log "$dir" "stop $sid: no threshold for model ${model:-?}: check share, perModel and windowByModel"
  exit 0
fi
owner=$(cf_owner) || owner=""
cf_pending_drop_other "$owner" "$sid"  # another session now runs in this process
CF_RETIRE_GROWTH=20000
# A hold ends early once the context has grown this much since the hold began (spec 11); 0 switches the rule off.
growth=$(cf_setting cooldownGrowthTokens 40000)

# A conversation started by a clear counts its new turns (spec P6).
fresh="$dir/fresh-$sid.json"
fturns=""
ffrom=""   # the fresh hold's start size; empty when it is not known or was just set at this Stop
if [[ -f "$fresh" ]]; then
  fturns=$(cf_int "$(jq -r '.turns // 0' "$fresh" 2>/dev/null)" 0)
  ffrom=$(cf_int "$(jq -r '.fromTokens // empty' "$fresh" 2>/dev/null)" "")
  fsave=""
  [[ "$turn" != "$prev" ]] && fturns=$((fturns + 1)) && fsave=1
  fto=$ffrom
  # The first Stop, or a file from an older version: growth is counted from here, so no early end at this Stop.
  [[ -n "$ffrom" ]] || { fto=$tokens; fsave=1; }
  if [[ -n "$fsave" ]] && ! cf_save_json "$fresh" "{\"turns\":$fturns,\"fromTokens\":$fto}"; then
    cf_log "$dir" "stop $sid: cannot write fresh-$sid.json; the fresh hold stays by its count"
    ffrom=""
  fi
fi

state="$dir/state-$sid.json"
ST=$(cat "$state" 2>/dev/null)
[[ -n "$ST" ]] || ST='{}'
[[ -f "$state" ]] && touch "$state" 2>/dev/null  # a long-lived session's state stays out of the 7-day prune
st() { jq -r ".$1 // empty" <<<"$ST"; }
status=$(st status)
file=$(st md)
[[ -n "$file" ]] || file="$dir/$sid.md"
mint=$(cf_setting minTurnsBetweenClears 20)
maxage=$(cf_setting handoffMaxAgeMinutes 60)
# A state that cannot be written must not turn into a request on every stop.
save() { cf_save_json "$state" "$1" || { cf_log "$dir" "stop $sid: cannot write $state; not asking"; exit 0; }; }
emit_block() { jq -nc --arg r "$1" '{decision:"block", reason:$r}'; }
emit_note() { jq -nc --arg m "$1" '{systemMessage:$m}'; }
# A state that carries rotate: true also carries rotateAt, when a Stop consumed the rotate marker (spec 10).
withat() { jq -c --argjson a "${rat:-null}" 'if $a != null and .rotate == true then .rotateAt = $a else . end'; }
# Retiring renames the marker; a clear that finds no .ok says the handoff was retired.
retire() { [[ -f "$dir/$sid.ok" ]] && mv "$dir/$sid.ok" "$dir/$sid.retired" 2>/dev/null; }

# The "requested" step: check the handoff the session was asked for. A pass marks it with <sid>.ok and points this
# Claude Code process at it; two failures end this cycle with a cooldown (Ph1-AC2).
check_step() {
  local req attempts problems
  req=$(st turn)
  attempts=$(cf_int "$(st attempts)" 0)
  if problems=$(cf_check_handoff "$file" "$req"); then
    cf_save_json "$dir/$sid.ok" "$(jq -nc --arg t "$req" '{turn:$t}')" || { cf_log "$dir" "stop $sid: cannot write $sid.ok"; return 0; }
    local now loads=false clear_by
    now=$(date +%s)
    clear_by=$(jq -r '.clearBy // "person"' <<<"$CF_CONFIG")
    if [[ -n "$owner" ]] && cf_pending_set "$owner" "$file" "$req" "$sid" "$now"; then
      loads=true
    fi
    # loads: the handoff will load by itself after a clear; clearBy: who clears. A session manager clears only with both.
    # A pointer whose state could not be saved would load a handoff the cycle never recorded: drop it.
    cf_save_json "$state" "$(jq -nc --arg t "$req" --arg p "$turn" --arg m "$file" --argjson k "$tokens" --argjson a "$now" \
      --arg c "$clear_by" --argjson l "$loads" --argjson r "$rot" \
      '{status:"handed-off", turn:$t, passTurn:$p, passTokens:$k, lastTokens:$k, passAt:$a, md:$m, clearBy:$c, loads:$l, rotate:$r}' | withat)" || {
      [[ "$loads" == true ]] && rm -f "$(cf_pending_file "$owner")"
      cf_log "$dir" "stop $sid: cannot write $state; not asking"
      exit 0
    }
    if [[ -z "$owner" ]]; then
      emit_note "Handoff checked and saved at $file. This conversation could not be matched to its Claude Code process, so it will not load by itself after a clear; read it from there."
    elif [[ "$loads" != true ]]; then
      cf_log "$dir" "stop $sid: cannot write the pointer for $owner"
      emit_note "Handoff checked and saved at $file. Its pointer could not be written, so it may not load by itself after a clear; read it from there."
    elif [[ "$clear_by" == external ]]; then
      emit_note "Handoff checked and saved at $file. It is loaded into the fresh conversation when this one is cleared within $maxage minutes, before more work."
    else
      emit_note "Handoff checked and saved at $file. Type /clear within $maxage minutes, before more work, to continue in a fresh context; the handoff is loaded into it."
    fi
    return 0
  fi
  attempts=$((attempts + 1))
  if (( attempts >= 2 )); then
    save "$(jq -nc --argjson c "$mint" --argjson r "$rot" --argjson k "$tokens" '{status:"cooldown", cooldown:$c, rotate:$r, fromTokens:$k}' | withat)"
    emit_note "contextflow: the handoff check failed twice: ${problems}No new request for $mint turns, and no clear."
    return 0
  fi
  save "$(jq -nc --arg t "$req" --arg m "$file" --argjson a "$attempts" --argjson r "$rot" '{status:"requested", turn:$t, md:$m, attempts:$a, rotate:$r}' | withat)"
  emit_block "Handoff check failed: ${problems}Fix the handoff at $file, keeping the first line exactly: turn: $req"
}

# A server that clears sessions writes <sid>.force when the context is at the hard ceiling and no handoff stands
# (cli.sh force). The marker is read once. Over the threshold it overrides a retired handoff, a cooldown and a
# gave-up state, and the request below is emitted again; under the threshold it is dropped.
# A rotate marker requests a handoff for a managed restart at any context size.
# The cycle keeps rotate:true even below the threshold.
rot=$(st rotate)
rat=$(cf_int "$(st rotateAt)" "")
now=$(date +%s)
force="$dir/$sid.force"
unrot="$dir/$sid.unrotate"
# <sid>.unrotate (cli.sh unrotate) calls the rotation off: the mark is dropped below. It is read once. A rotate
# marker found beside it is removed unread; a plain one is handled as usual.
caloff=""
if [[ -f "$unrot" ]]; then
  caloff=1
  rm -f "$unrot" 2>/dev/null || cf_log "$dir" "stop $sid: cannot remove $unrot"
  [[ -f "$force" && "$(cat "$force" 2>/dev/null)" == rotate ]] && { rm -f "$force" 2>/dev/null || cf_log "$dir" "stop $sid: cannot remove $force"; }
fi
if [[ -f "$force" ]]; then
  why=$(cat "$force" 2>/dev/null)
  rm -f "$force"
  [[ "$why" == rotate ]] && rot=true && rat=$now  # a rotate marker starts the mark's lifetime again
  if [[ "$status" != requested ]] && { [[ "$why" == rotate ]] || (( tokens >= thr )); }; then
    [[ "$status" == handed-off ]] && retire
    rm -f "$state"
    status=""
    fturns=""
    [[ "$why" == rotate ]] || rot=""
  fi
fi
[[ "$rot" == true ]] || { rot=false; rat=""; }
# A mark from 0.4.1 or 0.5.0 has no start time: it starts now, so an upgrade neither drops it nor keeps it for ever.
[[ "$rot" == true && -z "$rat" ]] && rat=$now

# The mark's lifetime (spec 10): called off, or older than rotateMaxAgeMinutes, it is dropped and the ordinary rules
# apply as if it had never been set.
dropnote=""
if [[ "$rot" == true ]]; then
  maxrot=$(cf_setting rotateMaxAgeMinutes 60)
  (( maxrot > 0 )) || { cf_log "$dir" "stop $sid: rotateMaxAgeMinutes is 0; using 60"; maxrot=60; }
  agesec=$(( now - rat ))
  (( agesec < 0 )) && agesec=0  # the clock moved back
  agemin=$(( agesec / 60 ))
  if [[ -n "$caloff" ]]; then
    cf_log "$dir" "stop $sid: rotate mark dropped: called off"
    dropnote="contextflow: the restart was called off, so the handoff request is withdrawn."
    rot=false
  elif (( agesec >= maxrot * 60 )); then
    cf_log "$dir" "stop $sid: rotate mark dropped: expired after $agemin minutes"
    dropnote="contextflow: the restart request is $agemin minutes old (the limit is $maxrot), so the handoff request is withdrawn."
    rot=false
  fi
  [[ "$rot" == true ]] || rat=""
fi
# The state follows the mark: a start time set, replaced or dropped here is written now, not at some later write.
if [[ -n "$status" ]]; then
  ST0="$ST"
  ST=$(jq -c --argjson r "$rot" --argjson a "${rat:-null}" '.rotate = $r | if $r and $a != null then .rotateAt = $a else del(.rotateAt) end' <<<"$ST")
  [[ "$ST" == "$ST0" ]] || save "$ST"
fi

# A cooldown or give-up from an older version has no start size: it gets this Stop's, so growth counts from here (spec 11).
hfrom=""
if [[ "$status" == cooldown || "$status" == gave-up ]]; then
  hfrom=$(cf_int "$(st fromTokens)" "")
  if [[ -z "$hfrom" ]]; then
    save "$(jq -c --argjson k "$tokens" '.fromTokens = $k' <<<"$ST")"
    ST=$(cat "$state")  # set now: no early end at this Stop
  fi
fi
# hold_over <kind> <start size>: true when the rule is on, the context is over the threshold and has grown
# cooldownGrowthTokens since the hold began. A smaller context (a compaction) is negative growth.
hold_over() {
  (( growth > 0 && tokens >= thr )) && [[ -n "$2" ]] && (( tokens - $2 >= growth )) || return 1
  cf_log "$dir" "stop $sid: hold ended early ($1): grown $(( tokens - $2 )) tokens since $2"
}
# End a hold's state early; a state that cannot be removed asks nothing, as for an unwritable state.
end_state() { rm -f "$state" 2>/dev/null; [[ ! -e "$state" ]] || { cf_log "$dir" "stop $sid: cannot remove $state; not asking"; exit 0; }; }
if [[ "$status" == cooldown ]] && hold_over cooldown "$hfrom"; then
  end_state
  status=""
fi

# The cooldown counts every new turn, over or under the threshold.
if [[ "$status" == cooldown && "$turn" != "$prev" ]]; then
  left=$(( $(cf_int "$(st cooldown)" 0) - 1 ))
  if (( left > 0 )); then save "$(jq -nc --argjson c "$left" --argjson r "$rot" --argjson k "$(cf_int "$(st fromTokens)" "$tokens")" '{status:"cooldown", cooldown:$c, rotate:$r, fromTokens:$k}' | withat)"; exit 0; fi
  rm -f "$state"
  status=""
fi
[[ "$status" == cooldown ]] && exit 0

if (( tokens < thr )) && [[ "$rot" != true ]]; then
  [[ "$status" == handed-off ]] && retire  # the context dropped (a compaction): the handoff is stale
  rm -f "$state"
  # A cycle that was asked for and ends with nothing printed tells the person why (spec 10, 3.4).
  [[ -n "$dropnote" && ( "$status" == requested || "$status" == handed-off ) ]] && emit_note "$dropnote"
  exit 0
fi

# A give-up ends once the context has grown enough since it was written (spec 11).
if [[ "$status" == gave-up ]] && hold_over gave-up "$hfrom"; then
  end_state
  status=""
fi

# The clause "$rot" != true keeps a rotate cycle's request when its cooldown ends in a fresh conversation, even if
# the fresh-turn count is under minTurnsBetweenClears.
if [[ -z "$status" && -n "$fturns" && "$rot" != true ]]; then
  if (( fturns == 1 )); then
    save "$(jq -nc --argjson r "$rot" --argjson k "$tokens" '{status:"gave-up", reason:"over the threshold on its first turn", rotate:$r, fromTokens:$k}')"
    if (( growth > 0 )); then
      emit_note "contextflow: this fresh conversation is already at $tokens tokens on its first turn, over the threshold ($thr). It will not ask for a handoff until the context has grown by $growth tokens; raise the threshold or start a new session."
    else
      emit_note "contextflow: this fresh conversation is already at $tokens tokens on its first turn, over the threshold ($thr). It will not ask for a handoff again in this session; raise the threshold or start a new session."
    fi
    exit 0
  fi
  # The fresh hold ends early by its own growth, whatever the other holds did (spec 11).
  (( fturns < mint )) && ! hold_over fresh "$ffrom" && exit 0
fi

case "$status" in
  gave-up)
    exit 0 ;;
  handed-off)
    # A resumed session runs in a new process: point that process at the handoff it already has.
    if [[ -f "$dir/$sid.ok" && -n "$owner" && ! -f "$(cf_pending_file "$owner")" ]]; then
      cf_pending_set "$owner" "$file" "$(st turn)" "$sid" "$(st passAt)" || cf_log "$dir" "stop $sid: cannot re-point $owner"
    fi
    # Remember how far the conversation went on, so the clear can say so. A repeated Stop on the same turn has grown
    # by nothing, so only real growth since the pass can retire the handoff.
    [[ "$turn" != "$prev" ]] && save "$(jq -c --argjson k "$tokens" '.lastTokens = $k' <<<"$ST")"
    (( tokens - $(cf_int "$(st passTokens)" "$tokens") <= CF_RETIRE_GROWTH )) && exit 0
    retire  # the conversation has grown well past its handoff, so the handoff no longer describes it
    save "$(jq -nc --argjson c "$mint" --argjson r "$rot" --argjson k "$tokens" '{status:"cooldown", cooldown:$c, rotate:$r, fromTokens:$k}' | withat)"
    exit 0 ;;
  requested)
    check_step
    exit 0 ;;
esac

pct=$(( tokens * 100 / win ))
note=""
[[ "$known" == unknown ]] && note=" Model ${model:-unknown} is not in windowByModel, so the default window was used."
file="$dir/$sid.md"
save "$(jq -nc --arg t "$turn" --arg m "$file" --argjson r "$rot" '{status:"requested", turn:$t, md:$m, attempts:0, rotate:$r}' | withat)"
if [[ "$rot" == true ]]; then
  emit_block "$(cf_rotate_text "$file" "$turn")"
else
  emit_block "$(cf_request_text "$file" "$turn" "$tokens" "$pct" "$win" "$thr" "$note")"
fi
exit 0
