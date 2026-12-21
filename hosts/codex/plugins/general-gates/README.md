# general-gates

Needs: nothing.

Two PreToolUse gates on the Bash tool. A refused command never runs and the model is told why and what to do instead.

| Gate | Refuses |
|---|---|
| `tmux-destructive` | `tmux kill-server`, `kill-session`, `kill-window`, `kill-pane` (the `killw`, `killp` aliases, and a prefix of a kill verb such as `kill-ser`) unless that same tmux invocation names its socket with `-L` or `-S`. `TMUX_TMPDIR` never counts: an empty or missing directory silently falls back to the default server. |
| `payload-provenance` | A `curl` whose request body is read from a file (`-d @f`, `--data-binary @f`, `--json @f`, ...) in a shared temp directory (`/tmp`, `/var/tmp`, `/dev/shm`) unless the path is inside the calling session's own scratchpad, the directory whose path contains the hook's `session_id`. |

Both read only the command text and the hook payload. They never run tmux or curl.

## Prefixes and nested code

tmux accepts any unambiguous prefix of a command name, so `tmux kill-ser` kills the server. `tmux-destructive` refuses a word that is a prefix of `kill-server`, `kill-session`, `kill-window` or `kill-pane` (at least `kill-` and one more character), and a word tmux would itself reject as ambiguous (`kill-s`), unless the tmux invocation names its socket.

A command is read twice: once with quoted text masked, and once as the shell would run it. Code run by `bash -c`, `sh -c` and the like (also behind `env`, `sudo`, `timeout`, `xargs`, ...), by `eval`, inside `$( )` or backticks, and text piped, herestring-ed or heredoc-ed to a shell, is read as commands of its own, to a depth of 4. The stricter reading wins. A kill verb found only inside such code is refused even if the nested tmux names its socket: run the tmux command directly, with `-L` or `-S`. A shell fed text that cannot be read before it runs (`curl URL | sh`) is ambiguous and refused by every gate. `$(cat <<'EOF' ... EOF)` with a quoted delimiter is data, not code.

Not covered here: `kill`, `pkill` and `killall` (that is `seat-safety`).

## Switching a gate off

`${XDG_CONFIG_HOME:-$HOME/.config}/agent-tools/gates.json`:

    { "gates": { "tmux-destructive": { "enabled": false } } }

When the environment variable `AGENT_TOOLS_GATES_CONFIG` is set and not empty, that file is read instead, and the default file is not read at all. A missing, unreadable or non-JSON file named there leaves the gate on. The file is read at every call.

Ids are `tmux-destructive` and `payload-provenance`. An absent or unreadable file, or no entry, leaves a gate on. A gate that is off exits 0 with no output.

## Library functions a consumer may source

`hooks/lib/command-intent.sh` offers `require_parseable_command`, `gate_intent`, `classify_command` and `command_skeleton`; `hooks/lib/gated-repo.sh` offers `require_gated_git_dir`. A consumer's own gates may source them from the pinned plugin directory instead of keeping a copy. Their names, arguments and results are part of the plugin's version: a change to them changes the version. The other files in `hooks/lib/` that `command-intent.sh` sources must travel with it.

Since 0.4.0 the gates, and `require_parseable_command`, answer exit 3 ("cannot decide") where 0.3.0 answered exit 2, when `jq` or `awk` is missing, an awk file is missing, or the input is not JSON. Exit 3 does not block a command. Register a gate through `hooks/guard-run.sh`, which turns it into a refusal of the guarded kind of command; or, in a consumer's own gate, treat exit 3 from `require_parseable_command` and from these gates as "cannot decide" and refuse. Without one of these a consumer that upgrades fails open. `guard-run.sh` refuses every command for a guard name it does not know, so as it stands it runs only this plugin's own gates.

## Hooks

Both gates are `PreToolUse` guards on the `Bash` tool, started through `hooks/guard-run.sh`, a small launcher that takes the gate's file name as its argument.

| Script | Event | Matcher | Kind | On its own failure |
|---|---|---|---|---|
| `tmux-destructive-gate.sh` | PreToolUse | Bash | guard | Narrow fail-closed: when the gate cannot run, a command that mentions both `tmux` and `kill` is refused; every other command goes ahead. |
| `payload-provenance-gate.sh` | PreToolUse | Bash | guard | Narrow fail-closed: when the gate cannot run, a command that mentions `curl` and `@` is refused; every other command goes ahead. |

A gate that cannot do its job (no `jq`, no `awk`, a library or awk file that is missing or does not parse, input that is not JSON, a crash, no answer in 10 seconds where `timeout` exists) says so with exit 3, or simply fails. The launcher then applies the narrow rule above, and the refusal names the cause and how to repair or switch the gate off. Exit 2 alone is not taken as a refusal: a refusal is exit 2 with a message that begins `BLOCKED`. The `PowerShell` tool is not seen by either gate. Without `timeout`, a hanging gate lasts until Claude Code's own limit and the command then goes ahead.

Tests: `tests/run.sh general-gates`.
