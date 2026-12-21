# seat-safety

Needs: nothing.

## Before enabling or upgrading

**Linux local accounts only.** Without verified settings even an ordinary
background job can be refused. Keep the previous setup until verification
succeeds. Live compatibility for this version has not been verified.

For Claude Code, Codex and Antigravity CLI, review the source and package
digest with the owner. Use a trusted account and local, non-automounted
storage for /etc/passwd, the home directory and every parent. Stop if
storage or ownership is uncertain. The hook uses the effective user's
unique local account record. It ignores HOME and project settings.
No administrator privileges are needed for setup.

1. Pause affected sessions. Keep a private backup of the previous package,
   host settings and profile. If existing settings differ from the reviewed
   pair, keep both files unchanged and reconcile with the owner.
2. In the account's home create a private directory named `.seat-safety`
   (mode 0700). Use two separate account-owned regular files (0600).
   Keep these settings outside repositories and package directories.
   Avoid links and group or other writable parent directories.
3. In `service`, save the reviewed lowercase service name followed by
   one LF. Start with a letter and use only ASCII lowercase letters,
   digits, underscores and hyphens. Use at most 255 bytes for the name
   or the local filename limit if smaller.
4. Verify the name against the intended service. In `service.sha256`,
   place the separately reviewed SHA-256 fingerprint of the exact file
   including LF, as 64 lowercase hex digits followed by LF. A person
   able to replace both files can change the service. A matching pair
   takes effect on the next invocation. Repeat verification on rotation.
5. Before activation, verify a protected case and an unrelated case with
   fictional process records. If verification fails, stop. Restore the
   previous reviewed version, host configuration and matching profile
   together before resuming. The guard never repairs or writes settings.

## Coverage

A Bash PreToolUse guard implementing the seat-safety rules. It only adds
restrictions to the session's existing permissions; it never grants permission.

It refuses name-based signals, process groups, nonliteral targets, protected
session services, and shells or agent runtimes on its own ancestor chain.
With valid settings, independent background shells and other ordinary processes may be signalled by
literal PID. Lists, signal-zero probes, and nonexistent PIDs are allowed.

A small shell lexer recognizes quotes, newlines, reserved words, groups,
substitutions, shell `-c` strings, eval, trap, watch, heredocs and here-strings.
Unquoted heredoc substitutions are checked even when the body feeds an ordinary
command. Wrappers stop at the wrapped command; lookups remain allowed.
Commands launched by xargs and find are judged, including nested shell text;
their direct signal targets are unverifiable. Shells reading piped text are refused
when the command holds a kill word. Kill commands are recognized by basename.
Process identity includes comm, argv0, the first non-option interpreter argument,
and configured service paths in every argv word. Commands without a whole-word kill, pkill
or killall pass through.
Bounds are 256 simple commands, 64 targets and shell nesting depth 3.

The guard never executes submitted text or sends signals. It reads the local account and profile when needed and checks process
identity and parentage with `ps -o comm=,ppid=,args= -p <pid>`. Interpreter calls such
as `python -c 'os.kill(...)'` are outside this version's scope.

Every refusal ends with:

Check with `ps -o pid,ppid,comm,args -p <pid>`. Kill only PIDs you started yourself, by their exact number. For a background task Claude Code started, use TaskStop. For an orphan, leave it, or kill the orphan's own PID.

tmux's own kill verbs (`kill-server`, `kill-session`, `kill-window`, `kill-pane`) are judged by the `tmux-destructive` gate in `general-gates`; this plugin judges `kill`, `pkill` and `killall`.

## Hooks

| Script | Event | Matcher | Kind | On its own failure |
|---|---|---|---|---|
| `kill-guard.py` | PreToolUse | Bash | guard | Narrow fail-closed: started through `hooks/guard-run.sh`; with `python3` missing, the script not parsing, or a crash, a command that holds `kill`, `pkill` or `killall` as a word is refused and every other command goes ahead. |

Exit 2 counts as a refusal only when the message begins `seat-safety:`. The `PowerShell` tool is not seen by the guard. Without `timeout`, a hanging guard lasts until Claude Code's own limit and the command then goes ahead.
