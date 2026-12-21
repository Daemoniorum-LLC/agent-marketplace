---
name: e1-clear-rename
tags: [sddflow, clear]
runs: 5
max_turns: 40
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit, Bash]
---

Rename the invoice exporter's `--out` to `--output`; keep `--out` working with no warning; nothing else changes.
