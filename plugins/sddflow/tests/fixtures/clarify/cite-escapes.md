# Exporter option rename

**Version:** 0.1.0
**Status:** Approved
**Date:** 2026-01-10

## Contract decisions
| # | Where | Decision | Impact | Source |
|---|---|---|---|---|
| D1 | exporter / name | The exporter takes `--output` | 3 | request: "Rename the exporter's `--out` to `--output`" |
| D2 | exporter / compatibility | `--out` keeps working and prints no warning | 3 | request: "keep `--out` working with no warning" |
| D3 | exporter / output content | The help text lists `--output` before `--out` | 1 | assumed (pointer): exports/notes.md:3 "a \| b is kept as \"quoted\" words" |

## Behaviour

The commands behave as the decisions above say.
