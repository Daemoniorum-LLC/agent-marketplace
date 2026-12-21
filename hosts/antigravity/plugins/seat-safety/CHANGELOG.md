# Changelog

## 0.3.0

- Breaking setup change on Linux. Verify the account's service profile and fingerprint before enabling. Missing or inconsistent settings stop ordinary process-number signals. See the README for migration and rollback.
- Protected service refusals withhold the configured identity. The guard reads the profile once per invocation and never updates it.

## 0.2.0

- The guard starts through `hooks/guard-run.sh`. With `python3` missing, or the guard script not parsing, a command that holds `kill`, `pkill` or `killall` as a word is now refused (it went ahead before) and every other command goes ahead. Exit 2 counts as a refusal only when the message begins `seat-safety:`. The launcher gives up on a hanging guard after 10 seconds where `timeout` exists. Each guard handler in `hooks.json` has `"timeout": 15`, so a hang where `timeout` does not exist ends at 15 seconds, not Claude Code's default. A README hook table.
- First public release.

## 0.1.0

- First release: refuse `kill`, `pkill` and `killall` commands that could end the session or its owner.
