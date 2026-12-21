#!/usr/bin/env bash
# Spec P6 (no loop) and robustness of the Stop hook.

# MIN_TURNS=0 so that only the stored gave-up state can keep turn 2 silent.
r=$(repo p1 "$CFG")
clear_run "$r" n1 >/dev/null
line 120000 q1 > "$T/p1.jsonl"
out=$(CONTEXTFLOW_MIN_TURNS=0 stop_run "$r" n1 "$T/p1.jsonl")
has "$out" 'on its first turn' "P6 a fresh conversation already over the threshold reports"
hasnt "$out" '"decision":"block"' "P6 a fresh conversation already over the threshold is not asked for a handoff"
line 125000 q2 >> "$T/p1.jsonl"
ok "$(CONTEXTFLOW_MIN_TURNS=0 stop_run "$r" n1 "$T/p1.jsonl")" "" "P6 and it is not asked again in that session"

r=$(repo p2 "$CFG")
clear_run "$r" n2 >/dev/null
line 85000 u1 > "$T/p2.jsonl"
ok "$(CONTEXTFLOW_MIN_TURNS=3 stop_run "$r" n2 "$T/p2.jsonl")" "" "P6 turn 1 under the threshold"
line 120000 u2 >> "$T/p2.jsonl"
ok "$(CONTEXTFLOW_MIN_TURNS=3 stop_run "$r" n2 "$T/p2.jsonl")" "" "P6 no request before minTurnsBetweenClears turns"
ok "$(CONTEXTFLOW_MIN_TURNS=3 stop_run "$r" n2 "$T/p2.jsonl")" "" "P6 a repeated Stop on the same turn does not count as a turn"
line 121000 u3 >> "$T/p2.jsonl"
has "$(CONTEXTFLOW_MIN_TURNS=3 stop_run "$r" n2 "$T/p2.jsonl")" '"decision":"block"' "P6 a request once minTurnsBetweenClears is reached"

# Session files and pointers older than 7 days are pruned; hook.log is not.
r=$(repo p3 "$CFG")
clear_run "$r" n3 >/dev/null
mkdir -p "$HOME/.claude/contextflow/pending"
touch -d '10 days ago' "$(sdir "$r")/seen-old" "$(sdir "$r")/hook.log" "$HOME/.claude/contextflow/pending/dead.json"
clear_run "$r" n4 >/dev/null
ok "$([[ -e "$(sdir "$r")/seen-old" ]] && echo kept || echo pruned)" "pruned" "session files older than 7 days are pruned at a clear"
ok "$([[ -e "$HOME/.claude/contextflow/pending/dead.json" ]] && echo kept || echo pruned)" "pruned" "pointers older than 7 days are pruned"
ok "$([[ -e "$(sdir "$r")/hook.log" ]] && echo kept || echo pruned)" "kept" "hook.log is not pruned"
touch -d '10 days ago' "$(sdir "$r")/seen-old2"
line 50000 w1 > "$T/p3.jsonl"
stop_run "$r" brand-new "$T/p3.jsonl" >/dev/null
ok "$([[ -e "$(sdir "$r")/seen-old2" ]] && echo kept || echo pruned)" "pruned" "a session new to the worktree prunes old files at its first Stop"

if (( EUID != 0 )); then
  r=$(repo w1 "$CFG")
  mkdir -p "$(sdir "$r")" && chmod 500 "$(sdir "$r")"
  line 120000 v1 > "$T/w1.jsonl"
  out=$(stop_run "$r" sw "$T/w1.jsonl" 2>&1)
  hasnt "$out" '"decision":"block"' "an unwritable state dir lets the stop through instead of blocking every turn"
  hasnt "$out" 'Permission denied' "an unwritable state dir prints no shell errors"
  chmod 700 "$(sdir "$r")"
fi
