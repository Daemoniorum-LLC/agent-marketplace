# contextflow

Needs: nothing.

Keeps a Claude Code session's context small. A session re-sends its whole
context on every turn, so a long session pays for old history on each call.
contextflow measures the context after each turn and, past a threshold, asks
the session for a structured handoff, checks it, and puts it back into the
fresh conversation after a `/clear`.

Core plugin: works in any repo. Installing it arms a Stop hook and a
SessionStart hook. Without a session manager that can type into the pane, it
cannot clear, so it tells the person to type `/clear`.

It is listed in this repository's marketplace, `agent-tools`. Install it from a
checkout with

    claude plugin marketplace add /path/to/checkout
    claude plugin install contextflow@agent-tools

or load it for one session with `claude --plugin-dir plugins/contextflow`.

## What it does

- **Stop hook** (`hooks/stop.sh`).
  - Reads the newest main-conversation assistant `usage` from the transcript.
    Tokens are input + cache creation + cache read, the statusline's formula.
    Sidechain lines and `<synthetic>` placeholders are skipped.
  - The hook can fire before the turn that just ended is written. It waits up
    to `CONTEXTFLOW_SETTLE_MS` (default 2,000 ms, wall clock, at most 10,000)
    for a turn newer than the one it measured last. A wait that ends without
    one is logged.
  - Under the threshold it prints nothing. Over it, it asks once for a handoff
    and checks it on the next stops. Two failed checks end that cycle with a
    cooldown of `minTurnsBetweenClears` turns, which ends early when the
    context has grown `cooldownGrowthTokens` since the cooldown began.
  - After a clear, it never asks a conversation that is already over the
    threshold on its first turn, and it does not ask before
    `minTurnsBetweenClears` new turns (no loop). That count ends early on the
    same growth, measured from the conversation's first Stop. The first-turn
    give-up lasts until the context has grown `cooldownGrowthTokens`; its note
    says so.
  - A passed handoff is retired when the conversation grows more than 20,000
    tokens past it, or drops under the threshold. A later clear says so
    instead of loading stale notes.
- **SessionStart** (`hooks/session-clear.sh`).
  - On `clear`: loads the handoff its own Claude Code process points at, once,
    inside `<handoff>` tags, labelled as data from the previous conversation
    with no authority from the person. When the conversation went on after the
    handoff, it says by how many tokens. After the handoff block it adds its
    own text asking the session to check each item under `Watches and loops to
    re-arm` and restart any that is not running, then to compare the
    `Uncommitted work` line with the working tree and start with item 1 under
    `Next steps`. When the handoff is older than `handoffMaxAgeMinutes`, was
    retired, or no longer passes the check, it loads nothing: the person gets a
    note, and so does the model, which is given the handoff's path and the
    reason (never its text), labelled as data to check. When a checked handoff
    is waiting that is not linked to this conversation, only the person is told.
  - On `resume`: points the process at the resumed session's own checked
    handoff (keeping the time it passed), or drops a pointer left by a
    different session. On `startup`: drops such a pointer.

## Which conversation a clear belongs to

`/clear` runs inside the same Claude Code process, and its new session id is
all the hook is given. So each process keeps one pointer to its checked
handoff: `~/.claude/contextflow/pending/<owner>.json`, with
`{md, turn, sid, at}` (`at`: when the handoff passed its check). `owner` is the
nearest `claude` ancestor's pid and start time, read from `/proc/<pid>/stat`
(`ps` only where there is no `/proc`; its start time drifts on some kernels).
A session manager relies on this contract; `hooks/lib/owner.sh` holds it.

- Another session in the same worktree has another process, so it never gets
  this handoff.
- A Stop or a `resume` from a different session in the same process drops the
  pointer.
- `--resume` starts a new process for the same session: its resume (or its
  next Stop) points the new process at the handoff it already has.
- A process that cannot be identified gets nothing injected; any waiting
  handoff is named instead.

A session manager can set `CONTEXTFLOW_OWNER`. It prefixes the process. It
never replaces it: with no `claude` ancestor there is no owner, and a value
inherited by a nested `claude` cannot collide.

## The handoff

- Inside a git worktree: `<worktree git dir>/contextflow/<session>.md`.
- Outside git, or in a bare repo (which can arrive as cloned content):
  `~/.claude/contextflow/<hash of the directory>/<session>.md`. A state
  directory the user does not own, or a symlink, is not used, and no file is
  written through a symlink.

First line: `turn: <turn-id>`, copied from the request. Then one section per
field, each with content:

`## Goal`, `## Done`, `## In progress`, `## Next steps`, `## Pending`,
`## Open waits and owed items`, `## Watches and loops to re-arm`, `## Decisions`,
`## References`

`Next steps` is in both shapes. It numbers the steps, and item 1 (a line
starting `1. `) is the first concrete action after the clear, never "none". It
also holds a line starting `Uncommitted work: ` (every uncommitted or unpushed
change, where it is and what to do with it; or `none`) and a line starting
`Unanswered messages: ` (each message received and not yet acted on, with its
id and sender; or `none`), in any order. The check reads form only.

`Open waits and owed items` lists each thing the session is waiting on and each
answer or report it owes, with its id and who it is from or to. A registered
but unlaunched cloud seat, or a queued action, counts, naming who must act.
`Watches and loops to re-arm` lists each recurring watch, poller, `/loop`,
monitor or wake-up the session relies on, what it is for, and the exact command
or tool call that restarts it. These two and `Pending` may say `none`. At most 6,000 characters and 9,000 bytes, so the
injection never has to cut it, and no `<handoff>` or `</handoff>` tag. Session
files and pointers older than 7 days are pruned. Problems nobody would
otherwise see go to `hook.log` in the state directory, kept under 64 KB.

## Hooks

| Script | Event | Matcher | Kind | On its own failure |
|---|---|---|---|---|
| `stop.sh` | Stop | none | observer | Open: a handoff request is never the reason work stops. |
| `session-clear.sh` | SessionStart | clear; startup, resume | observer | Open: it loads or explains and never refuses. |

## Settings

Sources, later wins: `defaults.json` < `~/.claude/contextflow.json` <
`<repo>/.contextflow.json` < environment (`CONTEXTFLOW_ENABLED`,
`CONTEXTFLOW_SHARE`, `CONTEXTFLOW_MIN_TURNS`, `CONTEXTFLOW_CLEAR_BY`).

`CONTEXTFLOW_HANDOFF_SHAPE=orchestrator` (set at an orchestrator launch) makes the check and the request use the
orchestrator's nine sections ("Where things stand", "Next steps", "Decisions", "Facts not to re-derive", "Queue", "Waiting on and owed",
"Watches and loops to re-arm", "Working agreements", "Patterns to carry forward") instead of the default nine. Any other value keeps the default.

- `enabled`: `false` in any settings file turns both hooks off. A repo file
  cannot switch them back on; only `CONTEXTFLOW_ENABLED` can. A settings file
  that exists but is not a readable JSON object also turns contextflow off, and
  is logged.
- `share`: fraction of the model's window that sets the threshold (default 0.40).
- `minThresholdTokens` (default 120,000): the floor under a share-based
  threshold. A fresh session already carries 64-83K tokens here, so a lower
  threshold would ask before any work is done.
- `perModel`: `{ "<model prefix>": { "tokens": N } }` or `{ "share": f }`.
  `tokens` wins, and is used as is. A per-model entry beats `share`, so a `share` setting does not move a model
  that has one. The defaults give `claude-opus-5` and `claude-haiku-5` 200,000 tokens: their 0.40 share of a 1M
  window would be 400K, above the 300K ceiling, so the ceiling would never apply to them.
- `windowByModel`: window size by model-id prefix. The longest prefix wins.
  `claude-opus-5` and `claude-haiku-5` default to 1,000,000 (both seen past
  200,000 here). Other models use the `""` entry (200,000) and the request
  says so. The model id cannot tell a 1M run from a 200K run of the same
  model: an Opus run limited to 200K would reach its own compaction before a
  400K threshold, so keep the per-model figure below the window.
- `minTurnsBetweenClears` (default 20): new turns after a clear, a retired
  handoff or two failed checks before the next request.
- `cooldownGrowthTokens` (default 40000; 0 switches it off): the growth, in
  tokens since a hold began, at which the hold stops holding. A hold is the
  fresh-conversation count, a cooldown after a retired handoff or two failed
  checks, or the first-turn give-up. It applies only at or over the threshold,
  and the start size is kept as `fromTokens` in the file or state that holds.
  A retired handoff's own limit stays 20,000.
- `handoffMaxAgeMinutes` (default 60): an older handoff is not loaded.
- `rotateMaxAgeMinutes` (default 60): a rotate mark older than this is dropped.
- `ceilingTokens` (default 300000; env `CONTEXTFLOW_CEILING_TOKENS`): the hard ceiling. At or above it a session
  manager asks for a handoff even if one was retired or is cooling down (`cli.sh force`); a ceiling at or below the
  threshold is refused, and the server records `ceiling-invalid` once per session with both numbers. A clear still needs a handoff on disk.
- `hardCeilingTokens` (default 1.5 x `ceilingTokens`): the hard limit, above the ceiling. It must be above the ceiling;
  a value at or below it is refused and `cli.sh hard-ceiling` fails.
- `clearBy`: `person` (default) tells the person to type `/clear`; `external`
  says a session manager will clear the conversation. The handed-off state
  records it, with `loads` (whether the handoff will load by itself after a
  clear), so a session manager clears only a session launched for it.

## For a session manager

A program that clears sessions itself (`clearBy: external`) should not keep a
second copy of these rules. `hooks/lib/cli.sh` exposes them, one answer per
call: exit 0 with the answer, exit 1 with the problem, exit 2 for an unknown
command.

- `state-dir <cwd>`: the session's state directory.
- `ceiling <model> <cwd>`: the hard ceiling in tokens; exit 1 when off or not above the threshold.
- `max-age <cwd>`: `handoffMaxAgeMinutes` under that directory's settings; an older handoff is not loaded.
- `hard-ceiling <model> <cwd>`: the hard limit in tokens (default 1.5 x the ceiling); exit 1 when off or not above the ceiling.
- `force <cwd> <sid>`: writes `<sid>.force`; the next Stop demands a handoff (one read, then removed).
- `force <cwd> <sid> rotate`: request a handoff for a restart at any context size.
  The cycle keeps its `rotate: true` mark below the threshold. The session manager
  resumes from the handoff in a new conversation. The mark lasts
  `rotateMaxAgeMinutes` from the Stop that reads the marker. A second request resets
  the timer. The state records the start time in `rotateAt`.
- `unrotate <cwd> <sid>`: calls the rotation off. Removes a pending rotate marker and writes `<sid>.unrotate`; the
  next Stop drops the mark and applies the ordinary rules. A later `force ... rotate` removes it.
- `measure <transcript>`: `tokens|model|turn` for the newest main-chain turn.
- `threshold <model> <cwd>`: the threshold under that directory's settings;
  exit 1 when contextflow is off there.
- `check <handoff.md> <turn>`: the handoff check; prints the problems.
- `state <cwd> <session id>`: the session's cycle state as JSON.

Clear only when the state says `handed-off`, `clearBy` `external` and `loads`
true, the `.ok` marker exists, the check still passes, and your own measurement
is over the threshold. The clear loaded the handoff when `<sid>.ok` has become
`<sid>.injected`.

Test seams: `CONTEXTFLOW_SETTLE_MS`, `CONTEXTFLOW_PROC_ROOT`,
`CONTEXTFLOW_PROC_FROM`.

## Requirements

`bash`, `git`, `jq`, and `tac` (or `tail -r`); `/proc` or `ps`. Without `jq`
the plugin is inactive and says so in `~/.claude/contextflow/hook.log`.

## Tests

    bash plugins/contextflow/evals/run.sh

Runs against a throwaway HOME, throwaway repos and a fake `/proc`, with
transcript lines in Claude Code's real shape.
`server/scripts/contextflow-plugin.test.ts` runs it with the server suite. It
does not cover a real `/clear` in a live session.
