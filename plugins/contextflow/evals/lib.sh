#!/usr/bin/env bash
# Shared helpers for the contextflow evals, sourced by evals/run.sh. Every case runs against a throwaway HOME and
# throwaway git repos. The caller's CONTEXTFLOW_* and GIT_* variables are cleared first, so a developer's shell
# settings cannot turn a check red or green. CONTEXTFLOW_OWNER stands in for the Claude Code process.
CF_PLUGIN="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOKS="$CF_PLUGIN/hooks"
BASH_BIN=$(command -v bash)
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
while read -r v; do unset "$v"; done < <(compgen -e | grep '^CONTEXTFLOW_')
T=$(mktemp -d) && [ -d "$T" ] || { echo "contextflow evals: cannot make a temporary directory" >&2; exit 1; }
trap 'rm -rf "$T"' EXIT
export HOME="$T/home"
mkdir -p "$HOME/.claude" "$T/proc-none" "$T/fakeproc"
# Every hook runs under a fake /proc chain bash(800) <- sh(801) <- claude(802, start 4000), so the owner is
# "<CONTEXTFLOW_OWNER>@802_4000": owner-main by default, another prefix where a case needs a second session manager's
# process. A case that needs no claude ancestor at all points CONTEXTFLOW_PROC_ROOT at $T/proc-none.
export CONTEXTFLOW_SETTLE_MS=0 CONTEXTFLOW_OWNER=owner-main CONTEXTFLOW_PROC_ROOT="$T/fakeproc" CONTEXTFLOW_PROC_FROM=800
pass=0
fail=0

ok() { if [[ "$1" == "$2" ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $3: want [$2] got [$1]"; fi; }
has() { if [[ "$1" == *"$2"* ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $3: missing [$2] in [${1:0:300}]"; fi; }
hasnt() { if [[ "$1" != *"$2"* ]]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL $3: unexpected [$2]"; fi; }
# A misspelled helper in a case file counts as a failure instead of skipping the check.
# bash runs this handler in a separate environment, so it records a marker that run.sh counts.
command_not_found_handle() { echo "$1" >> "$T/unknown-commands"; echo "FAIL unknown command in an eval: $1"; return 127; }

# repo <name> [settings-json]: a fresh git repo under $T, with an optional .contextflow.json; prints its path.
repo() {
  local r="$T/$1"
  mkdir -p "$r" && git -C "$r" init -q
  [[ -n "${2:-}" ]] && printf '%s\n' "$2" > "$r/.contextflow.json"
  echo "$r"
}
# sdir <repo>: the plugin's state dir for that repo's main worktree.
# pending <prefix>: the pointer of the default claude process under that CONTEXTFLOW_OWNER prefix.
# pending_raw <owner>: a pointer by its full owner id.
sdir() { echo "$1/.git/contextflow"; }
pending() { echo "$HOME/.claude/contextflow/pending/$1@802_4000.json"; }
pending_raw() { echo "$HOME/.claude/contextflow/pending/$1.json"; }

# line <total> <id> [model]: one main-conversation assistant line in Claude Code's key order ("message" before
# "type"). Two thirds of the total is cache creation, as on a real fresh session, so a measure that drops any of the
# three usage fields reads under a threshold the total is over.
line() {
  local total=$1 create=$(( $1 * 2 / 3 ))
  printf '{"parentUuid":"p","isSidechain":false,"message":{"id":"%s","model":"%s","stop_reason":"end_turn","usage":{"input_tokens":2,"cache_creation_input_tokens":%s,"cache_read_input_tokens":%s,"output_tokens":9}},"type":"assistant"}\n' \
    "$2" "${3:-claude-opus-5-5}" "$create" "$(( total - create - 2 ))"
}
# side_line <total> <id>: a sidechain (subagent) assistant line. synthetic_line <id>: Claude Code's zero-usage placeholder.
side_line() { line "$1" "$2" | jq -c '.isSidechain = true'; }
synthetic_line() { line 0 "$1" "<synthetic>" | jq -c '.message.usage = {input_tokens:0, cache_creation_input_tokens:0, cache_read_input_tokens:0, output_tokens:0}'; }

# stop_run <repo> <sid> <transcript>: the Stop hook as Claude Code runs it. clear_run <repo> <new-sid>: SessionStart(clear).
stop_run() { jq -nc --arg s "$2" --arg t "$3" --arg c "$1" '{session_id:$s, transcript_path:$t, cwd:$c, stop_hook_active:false}' | "$BASH_BIN" "$HOOKS/stop.sh"; }
clear_run() { jq -nc --arg s "$2" --arg c "$1" --arg src "${3:-clear}" '{session_id:$s, cwd:$c, source:$src}' | "$BASH_BIN" "$HOOKS/session-clear.sh"; }

# fakeproc <pid> <comm> <ppid> <start>: one process in the fake /proc tree at $T/fakeproc (Linux stat layout:
# field 4 is the parent, field 22 the start time).
fakeproc() {
  mkdir -p "$T/fakeproc/$1"
  echo "$2" > "$T/fakeproc/$1/comm"
  echo "$1 ($2) S $3 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 $4 0 0" > "$T/fakeproc/$1/stat"
}

# sbody <section> <turn>: the body the helpers give one section; Next steps carries its three required lines.
sbody() {
  if [[ "$1" == "Next steps" ]]; then printf '1. first action for %s\nUncommitted work: none\nUnanswered messages: none\n' "$2"; else echo "- $1 for $2"; fi
}

# handoff <file> <turn> [goal] [omit-section] [empty-section]: write a handoff, optionally missing or emptying one section.
handoff() {
  local f=$1 turn=$2 goal=${3:-Finish the plugin.} omit=${4:-} empty=${5:-} s
  {
    echo "turn: $turn"
    for s in "Goal" "Done" "In progress" "Next steps" "Pending" "Open waits and owed items" "Watches and loops to re-arm" "Decisions" "References"; do
      [[ "$s" == "$omit" ]] && continue
      echo "## $s"
      [[ "$s" == "$empty" ]] && continue
      case "$s" in Goal) echo "$goal" ;; Pending|"Open waits and owed items"|"Watches and loops to re-arm") echo "none" ;; *) sbody "$s" "$turn" ;; esac
    done
  } > "$f"
}

# pass_cycle <repo> <sid> <transcript> <turn> [goal]: request a handoff, write a passing one, run the Stop that checks it.
pass_cycle() {
  stop_run "$1" "$2" "$3" >/dev/null
  handoff "$(sdir "$1")/$2.md" "$4" "${5:-goal of $2}"
  stop_run "$1" "$2" "$3"
}

# stubbed <name> <script-body>: a directory holding one stub command, for PATH-prefix tests; prints the directory.
stubbed() {
  local d="$T/stub-$1-$RANDOM"
  mkdir -p "$d" && printf '#!/usr/bin/env bash\n%s\n' "$2" > "$d/$1" && chmod +x "$d/$1"
  echo "$d"
}

# Most cases use Opus at a 100,000-token threshold, so fixtures stay small.
CFG='{"perModel":{"claude-opus-5":{"tokens":100000}}}'
NOPROC="$T/proc-none"

# The default process chain every hook runs under (see CONTEXTFLOW_PROC_FROM above).
fakeproc 800 bash 801 0
fakeproc 801 sh 802 0
fakeproc 802 claude 1 4000
