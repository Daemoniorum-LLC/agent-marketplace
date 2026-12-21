#!/usr/bin/env bash
# Handoff storage and the check.
#
# A handoff is markdown: its first line is `turn: <turn-id>` (the turn the request named), then one `## <Section>`
# per field, each with content (`Pending`, `Open waits and owed items` and `Watches and loops to re-arm` may say "none"). At most 6,000 characters and 9,000 bytes, so injection
# never has to cut it (spec P5), and no line may open or close a <handoff> tag, so it cannot leave the fence the
# clear puts around it.
#
# Files in the worktree's state dir, per session id:
#   state-<sid>.json  stop.sh. status: requested -> handed-off -> (retired) cooldown -> requested;
#                     requested -> (two failed checks) cooldown; gave-up only for P6 (over the threshold on turn 1).
#                     Also holds the requested handoff path, so a moved working directory does not lose it.
#   seen-<sid>        stop.sh: the newest turn measured, so the next Stop can tell a stale transcript read.
#   fresh-<sid>.json  written by session-clear.sh at a clear, counted by stop.sh (spec P6).
#   <sid>.md          the handoff, written by the session. <sid>.ok marks it checked (stop.sh); session-clear.sh
#                     renames it .injected, .refused or .expired, and stop.sh renames it .retired.
#   hook.log          problems nobody would otherwise see; trimmed past 64 KB.
# Session files older than 7 days are pruned (session-clear.sh at a clear, stop.sh when a session starts).
# The per-process pointer that links a clear to its handoff is in lib/owner.sh.
# The one section both shapes share, named here so the check, the request and the clear's text never spell it twice.
CF_NEXT="Next steps"
CF_SECTIONS=("Goal" "Done" "In progress" "$CF_NEXT" "Pending" "Open waits and owed items" "Watches and loops to re-arm" "Decisions" "References")
# CONTEXTFLOW_HANDOFF_SHAPE=orchestrator (set at an orchestrator's launch) swaps the required sections for the eight an
# orchestrator hands over (nine); any other value, or none, keeps CF_SECTIONS. The check and the request share cf_sections.
CF_ORCH_SECTIONS=("Where things stand" "$CF_NEXT" "Decisions" "Facts not to re-derive" "Queue" "Waiting on and owed" "Watches and loops to re-arm" "Working agreements" "Patterns to carry forward")
cf_sections() {
  if [[ "${CONTEXTFLOW_HANDOFF_SHAPE:-}" == "orchestrator" ]]; then printf '%s\n' "${CF_ORCH_SECTIONS[@]}"; else printf '%s\n' "${CF_SECTIONS[@]}"; fi
}
CF_MAX_CHARS=6000
CF_MAX_BYTES=9000

cf_hash() {
  if command -v sha1sum >/dev/null 2>&1; then sha1sum; elif command -v shasum >/dev/null 2>&1; then shasum; else cksum; fi \
    | cut -c1-16
}

# cf_state_dir <cwd>: a directory private to this worktree (its own git dir, so two worktrees of one repo never
# share handoffs). Outside a worktree, one directory per working directory under the user's home. A bare repo's
# directory is never used: a bare repo can arrive as ordinary cloned content, with files planted in it. Nor is an
# existing directory the user does not own, or a symlink.
cf_state_dir() {
  local gitdir d
  gitdir=$(git -C "$1" rev-parse --path-format=absolute --git-dir 2>/dev/null)
  if [[ -n "$gitdir" && "$gitdir" == /* && "$(git -C "$1" rev-parse --is-bare-repository 2>/dev/null)" == false ]]; then
    d="$gitdir/contextflow"
    if [[ ! -e "$d" ]] || [[ -d "$d" && ! -L "$d" && -O "$d" ]]; then
      echo "$d"
      return 0
    fi
  fi
  echo "$HOME/.claude/contextflow/$(printf '%s' "$1" | cf_hash)"
}

# cf_md_path_ok <path>: a handoff path the plugin itself could have written (a .md directly in a contextflow dir).
cf_md_path_ok() { [[ "$1" =~ ^/.+/contextflow(/[0-9a-f]{16})?/[A-Za-z0-9._-]+\.md$ && "$1" != *"/../"* ]]; }

# cf_prune <dir>...: delete session files older than 7 days (never hook.log).
cf_prune() { find "$@" -maxdepth 1 -type f -mtime +7 ! -name hook.log -delete 2>/dev/null; return 0; }

# cf_log <dir> <message>: one line in <dir>/hook.log, else ~/.claude/contextflow/hook.log. Trimmed past 64 KB.
cf_log() {
  local d=$1 line
  shift
  line="$(date -u +%Y-%m-%dT%H:%M:%SZ) $*"
  { mkdir -p "$d" && cf_log_append "$d/hook.log" "$line"; } 2>/dev/null && return 0
  { mkdir -p "$HOME/.claude/contextflow" && cf_log_append "$HOME/.claude/contextflow/hook.log" "$line ($d)"; } 2>/dev/null
}
# Writes never follow a symlink: a planted link would turn a log line into a write to any file the user owns.
cf_log_append() {
  local tmp
  [[ -L "$1" ]] && return 1
  if [[ -f "$1" ]] && (( $(wc -c < "$1") > 65536 )); then
    tmp=$(mktemp "${1%/*}/.hook.log.XXXXXX") && tail -c 32768 "$1" > "$tmp" && mv -f "$tmp" "$1"
  fi
  printf '%s\n' "$2" >> "$1"
}

# cf_save_json <file> <json>: write it and read it back; fails (quietly) when the file cannot be written.
cf_save_json() {
  [[ -L "$1" ]] && return 1
  { printf '%s\n' "$2" > "$1"; } 2>/dev/null && [[ "$(cat "$1" 2>/dev/null)" == "$2" ]]
}

# cf_int <value> <default>: the value in base 10 when it is a non-negative integer, else the default. Anything read
# from a file goes through this before arithmetic: bash evaluates $(...) inside an arithmetic subscript, and reads a
# leading 0 as octal.
cf_int() { [[ "$1" =~ ^[0-9]+$ ]] && echo $(( 10#$1 )) || echo "$2"; }

# cf_section <file> <name>: the body of one section, with whitespace removed (empty when absent).
cf_section() {
  awk -v h="## $2" '$0 == h { f = 1; next } /^## / { f = 0 } f' "$1" | tr -d '[:space:]'
}

# cf_section_raw <file> <name>: the body of one section, as written.
cf_section_raw() {
  awk -v h="## $2" '$0 == h { f = 1; next } /^## / { f = 0 } f' "$1"
}

# cf_check_next_steps <file>: the problems with the Next steps section's three lines, one per line of output.
cf_check_next_steps() {
  local body first
  body=$(cf_section_raw "$1" "$CF_NEXT")
  first=$(grep -m1 -E '^1\. +[^ ]' <<<"$body")
  if [[ -z "$first" ]]; then
    echo "$CF_NEXT needs a first action on a line starting \"1. \""
  else
    first=$(sed -E 's/^1\. +//; s/\.?[[:space:]]*$//' <<<"$first" | tr '[:upper:]' '[:lower:]')
    case "$first" in none|n/a|nothing) echo "$CF_NEXT item 1 cannot be \"none\": name the first action, even if it is a check" ;; esac
  fi
  grep -qE '^Uncommitted work: +[^ ]' <<<"$body" || echo "$CF_NEXT needs a line starting \"Uncommitted work: \" (what and where, or none)"
  grep -qE '^Unanswered messages: +[^ ]' <<<"$body" || echo "$CF_NEXT needs a line starting \"Unanswered messages: \" (id, from whom, what it asks; or none)"
}

# cf_check_handoff <file> <turn-id>: returns 0 when the handoff passes; otherwise prints the problems and returns 1.
# Characters are counted by jq, so the result does not depend on the hook's locale.
cf_check_handoff() {
  local file="$1" turn="$2" problems=() s p chars bytes first
  [[ -r "$file" ]] || { echo "no handoff at $file; "; return 1; }
  chars=$(cf_int "$(jq -Rs 'length' < "$file" 2>/dev/null)" 0)
  bytes=$(cf_int "$(wc -c < "$file" | tr -d ' ')" 0)
  first=$(head -n 1 "$file")
  (( chars <= CF_MAX_CHARS )) || problems+=("over $CF_MAX_CHARS characters ($chars)")
  (( bytes <= CF_MAX_BYTES )) || problems+=("over $CF_MAX_BYTES bytes ($bytes)")
  [[ "$first" == "turn: $turn" ]] || problems+=("first line must be exactly: turn: $turn")
  awk 'tolower($0) ~ /<[[:space:]]*\/?[[:space:]]*handoff/ { f = 1 } END { exit !f }' "$file" \
    && problems+=("it must not contain a <handoff> or </handoff> tag")
  while IFS= read -r s; do
    if [[ -z "$(cf_section "$file" "$s")" ]]; then
      problems+=("missing or empty: $s")
    elif [[ "$s" == "$CF_NEXT" ]]; then
      while IFS= read -r p; do problems+=("$p"); done < <(cf_check_next_steps "$file")
    fi
  done < <(cf_sections)
  (( ${#problems[@]} )) || return 0
  printf '%s; ' "${problems[@]}"
  return 1
}

# cf_request_text <file> <turn> <tokens> <percent> <window> <threshold> <note>: the handoff request, built from the
# same section list and limits the check uses.
cf_request_text() {
  printf 'Context is %s tokens, %s%% of a %s-token window (threshold %s).%s %s' "$3" "$4" "$5" "$6" "$7" "$(cf_request_body "$1" "$2")"
}

# cf_rotate_text <file> <turn>: request a handoff for a managed restart
# regardless of context size.
cf_rotate_text() {
  printf "The session manager requested a restart. The new conversation will start from this handoff. %s" "$(cf_request_body "$1" "$2")"
}

# cf_request_body <file> <turn>: what to write and where, shared by both requests.
cf_request_body() {
  local sections="" s
  while IFS= read -r s; do sections+="## $s, "; done < <(cf_sections)
  printf 'Write a handoff to %s (the directory already exists). Its first line must be exactly: turn: %s . Then one section each, with content: %s. Keep it under %s characters. Name every unfinished edit, every running background task and where its output goes, and every pending question or approval by id. Under %s, number the steps: item 1 is the first concrete action after the clear, not "continue". In the same section add a line starting "Uncommitted work: " naming every uncommitted or unpushed change, where it is and what to do with it, and a line starting "Unanswered messages: " naming each message you have received and not yet acted on, with its id and sender; write "none" on either line if there are none. Under Open waits and owed items (or Waiting on and owed), list each thing you are waiting on and each answer or report you owe, with its id and who it is from or to; write "none" if there are none; a registered but unlaunched cloud seat, or a queued action, is an open wait, naming who must act. Under Watches and loops to re-arm, list each recurring watch, poller, /loop, monitor or wake-up you rely on, what it is for, and the exact command or tool call that restarts it; write "none" if there are none. Write the handoff only; do not start new work.' \
    "$1" "$2" "${sections%, }" "$CF_MAX_CHARS" "$CF_NEXT"
}
