# Security

## 1. Report a vulnerability

Only the latest release is supported. In the agent-marketplace repository on
GitHub, open Security and choose Report a vulnerability. Include the release,
plugin, host version, operating system, expected behaviour, impact and a
minimal example using invented data. Remove secrets, transcripts and local
paths. If private reporting is unavailable, withhold the details. Never post
them in a public issue.

## 2. Data and network

Hooks receive session or tool data. The listed hooks have no intended network
calls or telemetry. The host can send context, including hook output, to its
model provider. Skills may ask the agent to use gh, glab, curl or Git with
your credentials. Check the destination and payload before granting access.

Contextflow keeps handoffs, state and hook.log under the home directory in
`.claude/contextflow/`, grouped by project. This location is fixed. Treat
handoffs as untrusted text. Sddflow keeps evidence and ledger.jsonl under
`sddflow/` in the Git common directory. SDDFLOW_EVIDENCE_DIR can redirect
evidence. Review files before sharing them. Devflow, perspectives, reviewflow
and skillcraft register no hooks here. Their instructions can lead to tool
calls and project edits. Removing a plugin can leave state, caches and
project settings behind. Inspect them and preserve local edits.

## 3. How the checks run

These checks run as your user inside the agent session. They provide no
filesystem or network isolation. Disable the relevant plugin in the host
and restart the session to switch off its hooks. Confirm the active hooks
before relying on them. Codex embeds registrations in its plugin manifests.
Antigravity uses a shell adapter and jq to translate payloads. The table
lists registrations, not a guarantee that a host runs them.

### Host coverage

The inventory describes registrations for these specific builds. Only
live tests can establish which checks run and what they enforce.

- Claude Code 2.1.346 uses the plugin hook manifests.
- Antigravity CLI 1.5.32 uses the adapter. It cannot show sddflow learn-mode advice before a command runs.
- Codex CLI 0.162.1 is experimental and unverified. Do not rely on it to block changes.
- Antigravity IDE is untested. CLI results do not establish IDE support.

## 4. What the checks can miss

Pattern checks can miss indirection through a variable, another interpreter,
a script or a tool outside the matcher. General-gates checks selected tmux
and curl forms. It cannot inspect an external program or prove who wrote a
payload. Keep permission prompts enabled. Before approving a destructive
command, review what it will run and which resources it will affect.
Before sending data, inspect the outgoing payload and its destination.

Seat-safety checks selected shell signals against a process snapshot.
It relies on trusted local account storage. A matching service profile and
fingerprint can be replaced together by the account owner. Independently
verify both before enabling and after each change. Missing settings stop
signals that require an identity check.
Targets can change between check and execution. Before approving a sensitive
process operation, manually confirm the process ID, owner and command line
against the intended target. Stop if the target has changed or is uncertain.
These hooks provide no operating-system isolation.

Sddflow checks evidence
structure and cannot determine whether the evidence is true.

A session with file access can change configuration or disable gates.
Disabled plugins and hooks provide no protection. Skipping permission prompts
removes a separate opportunity to catch mistakes. A host can ignore a failed
hook. Keep the guard launchers enabled. If a guard fails, a running launcher
refuses commands that match its guard’s triggers. The sddflow evidence gate
is an exception in learn or off mode, where it allows the command.
Other commands can proceed. Observers allow work on failure.
Antigravity pre-tool translation also denies oversized input, missing commands
and unexpected launcher exits when the adapter can respond.

## 5. Hook inventory and review

Every hook reads its event payload. The table lists additional inputs,
persistent writes, principal programs, network use and failure behaviour.
Use the plugin switch described in section 3 for each row.

Host | Plugin | Event | Matcher | Script | Reads | Writes | Runs | Network | On failure
--- | --- | --- | --- | --- | --- | --- | --- | --- | ---
Claude Code | contextflow | Stop | any | stop.sh | transcript, settings, handoff | contextflow state and log | Bash, jq, awk | none | allow
Claude Code | contextflow | SessionStart | clear | session-clear.sh | settings, state, handoff | contextflow state and log | Bash, jq | none | allow
Claude Code | contextflow | SessionStart | startup or resume | session-clear.sh | settings, state, handoff | contextflow state and log | Bash, jq | none | allow
Claude Code | general-gates | PreToolUse | Bash | tmux-destructive-gate.sh | gates.json | none | sh, jq, awk | none | refuse tmux with kill
Claude Code | general-gates | PreToolUse | Bash | payload-provenance-gate.sh | gates.json | none | sh, jq, awk | none | refuse curl with @
Claude Code | sddflow | SessionStart | startup or resume or clear | session-start.sh | Git, policy, waivers | none | Bash, Git, jq | none | allow
Claude Code | sddflow | PreToolUse | Bash | gate.sh | Git, policy, evidence, guides | ledger | Bash, Git, jq, awk, Python 3 | none | strict and autonomous refuse commit, push, gh pr or glab mr, learn allows
Claude Code | sddflow | PreToolUse | AskUserQuestion | clarify-stop.sh | policy, guides, evidence | none | Bash, Git, jq, Python 3 | none | allow
Claude Code | sddflow | Stop | any | clarify-stop.sh | policy, guides, evidence | none | Bash, Git, jq, Python 3 | none | allow
Claude Code | sddflow | PostToolUse | Bash | observe.sh | Git, gate settings | ledger | Bash, Git, jq | none | allow
Claude Code | sddflow | PostToolUseFailure | Bash | observe.sh | Git, gate settings | ledger | Bash, Git, jq | none | allow
Claude Code | seat-safety | PreToolUse | Bash | kill-guard.py | process list and ancestry, local account file, service profile and fingerprint | none | sh, Python, ps | none | refuse kill, pkill or killall
Codex | contextflow | Stop | any | stop.sh | transcript, settings, handoff | contextflow state and log | Bash, jq, awk | none | allow
Codex | contextflow | SessionStart | clear | session-clear.sh | settings, state, handoff | contextflow state and log | Bash, jq | none | allow
Codex | contextflow | SessionStart | startup or resume | session-clear.sh | settings, state, handoff | contextflow state and log | Bash, jq | none | allow
Codex | general-gates | PreToolUse | Bash | tmux-destructive-gate.sh | gates.json | none | sh, jq, awk | none | refuse tmux with kill
Codex | general-gates | PreToolUse | Bash | payload-provenance-gate.sh | gates.json | none | sh, jq, awk | none | refuse curl with @
Codex | sddflow | SessionStart | startup or resume or clear | session-start.sh | Git, policy, waivers | none | Bash, Git, jq | none | allow
Codex | sddflow | PreToolUse | Bash | gate.sh | Git, policy, evidence, guides | ledger | Bash, Git, jq, awk, Python 3 | none | strict and autonomous refuse commit, push, gh pr or glab mr, learn allows
Codex | sddflow | PreToolUse | AskUserQuestion | clarify-stop.sh | policy, guides, evidence | none | Bash, Git, jq, Python 3 | none | allow
Codex | sddflow | Stop | any | clarify-stop.sh | policy, guides, evidence | none | Bash, Git, jq, Python 3 | none | allow
Codex | sddflow | PostToolUse | Bash | observe.sh | Git, gate settings | ledger | Bash, Git, jq | none | allow
Codex | seat-safety | PreToolUse | Bash | kill-guard.py | process list and ancestry, local account file, service profile and fingerprint | none | sh, Python, ps | none | refuse kill, pkill or killall
Antigravity | contextflow | Stop | any | stop.sh | transcript, settings, handoff | contextflow state and log | Bash, jq, awk | none | allow
Antigravity | contextflow | SessionStart | any | session-clear.sh | settings, state, handoff | contextflow state and log | Bash, jq | none | allow
Antigravity | general-gates | PreToolUse | run_command | tmux-destructive-gate.sh | gates.json | none | sh, jq, awk | none | refuse tmux with kill
Antigravity | general-gates | PreToolUse | run_command | payload-provenance-gate.sh | gates.json | none | sh, jq, awk | none | refuse curl with @
Antigravity | sddflow | SessionStart | any | session-start.sh | Git, policy, waivers | none | Bash, Git, jq | none | allow
Antigravity | sddflow | PreToolUse | run_command | gate.sh | Git, policy, evidence, guides | ledger | Bash, Git, jq, awk, Python 3 | none | strict and autonomous refuse commit, push, gh pr or glab mr, learn allows
Antigravity | sddflow | Stop | any | clarify-stop.sh | policy, guides, evidence | none | Bash, Git, jq, Python 3 | none | allow
Antigravity | sddflow | PostToolUse | run_command | observe.sh | Git, gate settings | ledger | Bash, Git, jq | none | allow
Antigravity | seat-safety | PreToolUse | run_command | kill-guard.py | process list and ancestry, local account file, service profile and fingerprint | none | sh, Python, ps | none | refuse kill, pkill or killall

Finding | Disposition
--- | ---
G1 Nested shell commands escaping the original tmux check | fixed in general-gates 0.4.0
G2 Indirect commands and payload origin | accepted: documented in part 4
G3 Process snapshot races and host failure behaviour | accepted: documented in part 4
