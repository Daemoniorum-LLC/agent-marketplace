#!/usr/bin/env bash
# Which conversation a clear belongs to: the nearest claude process (found by walking /proc) plus the session id.

line 120000 a1 > "$T/o1.jsonl"
walk() { CONTEXTFLOW_OWNER= CONTEXTFLOW_PROC_FROM=$1 "${@:2}"; }

# The real walk, on the fake /proc: bash <- sh <- claude, two separate claude processes.
fakeproc 900 bash 901 0; fakeproc 901 sh 902 0; fakeproc 902 claude 1 5000
fakeproc 910 bash 911 0; fakeproc 911 sh 912 0; fakeproc 912 claude 1 6000
r=$(repo o1 "$CFG")
walk 900 pass_cycle "$r" sa "$T/o1.jsonl" a1 >/dev/null
ok "$([[ -f "$(pending_raw 902_5000)" ]] && echo set)" "set" "the pointer is keyed by the claude ancestor's pid and /proc start time"
hasnt "$(walk 910 clear_run "$r" nb2)" 'goal of sa' "a clear in another claude process does not load the handoff"
has "$(walk 900 clear_run "$r" na)" 'goal of sa' "a clear in the same claude process loads it"

# The NEAREST claude wins: a claude run from another claude's Bash tool is its own process.
fakeproc 930 bash 931 0; fakeproc 931 sh 932 0; fakeproc 932 claude 933 7000; fakeproc 933 zsh 934 0; fakeproc 934 claude 1 8000
fakeproc 940 bash 941 0; fakeproc 941 sh 934 0
r=$(repo o1b "$CFG")
walk 930 pass_cycle "$r" sn "$T/o1.jsonl" a1 >/dev/null
ok "$([[ -f "$(pending_raw 932_7000)" ]] && echo set)" "set" "a nested claude's handoff is keyed by the nested process"
hasnt "$(walk 940 clear_run "$r" no1)" 'goal of sn' "the outer claude's clear does not load the nested session's handoff"

# Claude Code as pid 1 (a container) is still found.
fakeproc 1 claude 0 777; fakeproc 950 sh 1 0
r=$(repo o1c "$CFG")
walk 950 pass_cycle "$r" sp "$T/o1.jsonl" a1 >/dev/null
ok "$([[ -f "$(pending_raw 1_777)" ]] && echo set)" "set" "claude running as pid 1 is found"

# Without /proc the walk uses ps, keyed by the start time ps reports, and matches a path-qualified comm.
psstub=$(stubbed ps 'case "$*" in *"comm= -p 600"*) echo /opt/bin/claude ;; *"lstart= -p 600"*) echo "Fri Nov  6 10:00:00 2026" ;; *"ppid= -p 600"*) echo 1 ;; esac')
r=$(repo o1d "$CFG")
CONTEXTFLOW_OWNER= CONTEXTFLOW_PROC_ROOT="$T/no-such-proc" CONTEXTFLOW_PROC_FROM=600 PATH="$psstub:$PATH" pass_cycle "$r" sq "$T/o1.jsonl" a1 >/dev/null
ok "$([[ -f "$(pending_raw 600_Fri_Nov__6_10_00_00_2026)" ]] && echo set)" "set" "without /proc the owner comes from ps"

# CONTEXTFLOW_OWNER prefixes the process; it never stands in for one.
r=$(repo o2 "$CFG")
CONTEXTFLOW_OWNER=mgr CONTEXTFLOW_PROC_FROM=900 pass_cycle "$r" sb "$T/o1.jsonl" a1 >/dev/null
ok "$([[ -f "$(pending_raw mgr@902_5000)" ]] && echo set)" "set" "an override prefixes the process instead of replacing it"
hasnt "$(CONTEXTFLOW_OWNER=mgr CONTEXTFLOW_PROC_FROM=910 clear_run "$r" nb3)" 'goal of sb' "the same override in another process does not load the handoff"
r=$(repo o2b "$CFG")
out=$(CONTEXTFLOW_OWNER=mgr CONTEXTFLOW_PROC_ROOT="$NOPROC" pass_cycle "$r" sbb "$T/o1.jsonl" a1)
has "$out" 'could not be matched to its Claude Code process' "an override with no claude process is not an owner"

# Two sessions (two processes) in one worktree: each clear loads only its own process's handoff.
r=$(repo o3 "$CFG")
CONTEXTFLOW_OWNER=proc-a pass_cycle "$r" sc "$T/o1.jsonl" a1 >/dev/null
out=$(CONTEXTFLOW_OWNER=proc-b clear_run "$r" nb4)
hasnt "$out" 'goal of sc' "another session's clear in the same worktree loads nothing"
has "$out" 'not linked to this conversation' "and is told a handoff is waiting that is not linked to it"
has "$(CONTEXTFLOW_OWNER=proc-a clear_run "$r" na4)" 'goal of sc' "the session's own clear still loads its handoff"

# A different session in the same process (in-process /resume) drops the pointer: by its Stop, or by SessionStart.
r=$(repo o4 "$CFG")
CONTEXTFLOW_OWNER=proc-c pass_cycle "$r" sd "$T/o1.jsonl" a1 >/dev/null
line 50000 x1 > "$T/o4.jsonl"
CONTEXTFLOW_OWNER=proc-c stop_run "$r" other "$T/o4.jsonl" >/dev/null
hasnt "$(CONTEXTFLOW_OWNER=proc-c clear_run "$r" nc1)" 'goal of sd' "a Stop from another session in the process drops the pointer"
r=$(repo o5 "$CFG")
CONTEXTFLOW_OWNER=proc-d pass_cycle "$r" se "$T/o1.jsonl" a1 >/dev/null
CONTEXTFLOW_OWNER=proc-d clear_run "$r" resumed-other resume >/dev/null
hasnt "$(CONTEXTFLOW_OWNER=proc-d clear_run "$r" nd1)" 'goal of se' "a resume into another session drops the pointer"
r=$(repo o6 "$CFG")
CONTEXTFLOW_OWNER=proc-e pass_cycle "$r" sf "$T/o1.jsonl" a1 >/dev/null
CONTEXTFLOW_OWNER=proc-e clear_run "$r" sf resume >/dev/null
has "$(CONTEXTFLOW_OWNER=proc-e clear_run "$r" ne1)" 'goal of sf' "a resume of the same session keeps the pointer"

# --resume starts a new process for the same session: its resume (or its next Stop) points the new process at the
# handoff, keeping the time the handoff passed.
r=$(repo o7 "$CFG")
CONTEXTFLOW_OWNER=proc-f pass_cycle "$r" sg "$T/o1.jsonl" a1 >/dev/null
CONTEXTFLOW_OWNER=proc-g clear_run "$r" sg resume >/dev/null
has "$(CONTEXTFLOW_OWNER=proc-g clear_run "$r" ng1)" 'goal of sg' "after --resume, a clear straight away loads the handoff"
r=$(repo o7b "$CFG")
cp "$T/o1.jsonl" "$T/o7b.jsonl"
CONTEXTFLOW_OWNER=proc-h pass_cycle "$r" sh "$T/o7b.jsonl" a1 >/dev/null
line 125000 g2 >> "$T/o7b.jsonl"
CONTEXTFLOW_OWNER=proc-i stop_run "$r" sh "$T/o7b.jsonl" >/dev/null
has "$(CONTEXTFLOW_OWNER=proc-i clear_run "$r" ni1)" 'goal of sh' "after --resume, the next Stop also points the new process at it"
r=$(repo o7c "$CFG")
CONTEXTFLOW_OWNER=proc-j pass_cycle "$r" si "$T/o1.jsonl" a1 >/dev/null
S=$(sdir "$r")/state-si.json
jq -c '.passAt -= 7200' "$S" > "$S.tmp" && mv "$S.tmp" "$S"
CONTEXTFLOW_OWNER=proc-k clear_run "$r" si resume >/dev/null
has "$(CONTEXTFLOW_OWNER=proc-k clear_run "$r" nk1)" 'minutes old' "re-pointing keeps the pass time, so the age limit still holds"

r=$(repo o7d "$CFG")
cp "$T/o1.jsonl" "$T/o7d.jsonl"
CONTEXTFLOW_OWNER=proc-l pass_cycle "$r" sl "$T/o7d.jsonl" a1 >/dev/null
S=$(sdir "$r")/state-sl.json
jq -c '.passAt -= 7200' "$S" > "$S.tmp" && mv "$S.tmp" "$S"
line 125000 g2 >> "$T/o7d.jsonl"
CONTEXTFLOW_OWNER=proc-m stop_run "$r" sl "$T/o7d.jsonl" >/dev/null
has "$(CONTEXTFLOW_OWNER=proc-m clear_run "$r" nm1)" 'minutes old' "a Stop's re-point keeps the pass time too"
r=$(repo o7e "$CFG")
cp "$T/o1.jsonl" "$T/o7e.jsonl"
CONTEXTFLOW_OWNER=proc-n pass_cycle "$r" sm "$T/o7e.jsonl" a1 >/dev/null
P=$(pending proc-n)
jq -c '.at -= 7200' "$P" > "$P.tmp" && mv "$P.tmp" "$P"
line 125000 g2 >> "$T/o7e.jsonl"
CONTEXTFLOW_OWNER=proc-n stop_run "$r" sm "$T/o7e.jsonl" >/dev/null
has "$(CONTEXTFLOW_OWNER=proc-n clear_run "$r" nn1)" 'minutes old' "a Stop never re-writes an existing pointer's age"

# A process that cannot be identified never gets a handoff injected; a waiting one is named instead.
r=$(repo o8 "$CFG")
out=$(CONTEXTFLOW_PROC_ROOT="$NOPROC" pass_cycle "$r" sj "$T/o1.jsonl" a1)
has "$out" 'could not be matched to its Claude Code process' "an unidentified process is told the handoff will not load by itself"
hasnt "$out" 'Type /clear' "an unidentified process is not told to type /clear"
out=$(CONTEXTFLOW_PROC_ROOT="$NOPROC" clear_run "$r" nj1)
has "$out" 'not linked to this conversation' "an unidentified clear is told where a waiting handoff is"
hasnt "$out" 'additionalContext' "an unidentified clear gets nothing injected"
