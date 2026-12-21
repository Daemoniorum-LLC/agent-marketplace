#!/usr/bin/env bash
# Measuring the context from the transcript. tokens = input + cache creation + cache read, the statusline's formula
# (verified against it, Ph0 C4). Only main-conversation assistant lines count: sidechain (subagent) lines and Claude
# Code's "<synthetic>" placeholders are skipped. Claude Code writes "message" before "type", so lines are parsed,
# not pattern-matched.

cf_reverse() { if command -v tac >/dev/null 2>&1; then tac; else tail -r; fi; }

# cf_now_ms: wall-clock milliseconds (bash 5's EPOCHREALTIME; else whole seconds).
cf_now_ms() {
  local t=${EPOCHREALTIME:-}
  if [[ -n "$t" ]]; then t=${t/[.,]/}; echo $(( t / 1000 )); else echo $(( $(date +%s) * 1000 )); fi
}

# cf_last_usage <transcript>: prints "<tokens>|<model>|<turn-id>" for the newest main assistant turn, or fails.
cf_last_usage() {
  [[ -r "$1" ]] || return 1
  local line
  line=$(tail -c 3000000 "$1" 2>/dev/null | cf_reverse | grep -F '"usage":{' \
    | jq -cR 'fromjson? | select(.type == "assistant" and .isSidechain != true
        and .message.model != "<synthetic>" and (.message.usage | type == "object"))' 2>/dev/null | head -1)
  [[ -n "$line" ]] || return 1
  jq -r '.message | [ ((.usage.input_tokens // 0) + (.usage.cache_creation_input_tokens // 0)
                      + (.usage.cache_read_input_tokens // 0)), (.model // ""), (.id // "") ] | join("|")' \
    <<<"$line" 2>/dev/null
}

# cf_measure_settled <transcript> <last-measured-turn> <log-dir>: cf_last_usage, but waits up to
# CONTEXTFLOW_SETTLE_MS (default 2000, wall clock) for a turn other than <last-measured-turn>. A Stop hook can run
# before Claude Code has written the turn that just ended: seen live in 2 of 4 Stops, which read the previous turn or
# nothing. After the wait it settles for what is there, and logs that it did.
cf_measure_settled() {
  local limit=${CONTEXTFLOW_SETTLE_MS:-2000} start got
  [[ "$limit" =~ ^[0-9]+$ ]] || limit=2000
  (( limit <= 10000 )) || limit=10000
  start=$(cf_now_ms)
  while :; do
    got=$(cf_last_usage "$1")
    if [[ -n "$got" && "${got##*|}" != "$2" ]]; then
      echo "$got"
      return 0
    fi
    if (( $(cf_now_ms) - start >= limit )); then
      (( limit > 0 )) && cf_log "$3" "measure: no turn newer than ${2:-none} after ${limit} ms; using ${got:-nothing}"
      [[ -n "$got" ]] || return 1
      echo "$got"
      return 0
    fi
    sleep 0.2
  done
}
