#!/usr/bin/env bash
# hooks/lib/cli.sh: the plugin's own rules, for a session manager that clears sessions (the server must not keep a
# second copy of them). Each command prints one answer and exits 0, or exits 1 with the problem.

cli() { bash "$HOOKS/lib/cli.sh" "$@"; }
r=$(repo z1 "$CFG")
ok "$(cli state-dir "$r")" "$(sdir "$r")" "cli state-dir names the worktree's state dir"

line 120000 a1 > "$T/z1.jsonl"
ok "$(cli measure "$T/z1.jsonl")" "120000|claude-opus-5-5|a1" "cli measure prints tokens, model and turn"
ok "$(cli measure "$T/missing.jsonl"; echo "rc=$?")" "rc=1" "cli measure fails without a transcript"

ok "$(cli threshold claude-opus-5-5 "$r")" "100000 1000000 known" "cli threshold applies the repo's settings"
ok "$(CONTEXTFLOW_ENABLED=false cli threshold claude-opus-5-5 "$r"; echo "rc=$?")" "rc=1" "cli threshold fails when contextflow is off"

pass_cycle "$r" sa "$T/z1.jsonl" a1 >/dev/null
ok "$(cli check "$(sdir "$r")/sa.md" a1; echo "rc=$?")" "rc=0" "cli check passes a good handoff"
has "$(cli check "$(sdir "$r")/sa.md" other-turn)" 'first line must be exactly' "cli check names a problem"
ok "$(cli state "$r" sa | jq -r .status)" "handed-off" "cli state prints the session's cycle state"
ok "$(cli state "$r" nobody; echo "rc=$?")" "rc=1" "cli state fails for a session with no state"
ok "$(cli bogus 2>/dev/null; echo "rc=$?")" "rc=2" "cli rejects an unknown command"

# The handed-off state says who clears and whether the handoff will load by itself, so a session manager clears only a
# session launched for it, and never one whose handoff would not come back.
ok "$(cli state "$r" sa | jq -r '"\(.clearBy) \(.loads)"')" "person true" "the handed-off state records clearBy and that the handoff loads"
r2=$(repo z2 "$CFG")
CONTEXTFLOW_CLEAR_BY=external pass_cycle "$r2" sb "$T/z1.jsonl" a1 >/dev/null
ok "$(cli state "$r2" sb | jq -r .clearBy)" "external" "a session launched with CONTEXTFLOW_CLEAR_BY=external says so in its state"
r3=$(repo z3 "$CFG")
CONTEXTFLOW_PROC_ROOT="$NOPROC" pass_cycle "$r3" sc "$T/z1.jsonl" a1 >/dev/null
ok "$(cli state "$r3" sc | jq -r .loads)" "false" "a handoff with no owning process is recorded as not loading by itself"
ok "$(cli max-age "$r")" "60" "cli max-age prints handoffMaxAgeMinutes"
