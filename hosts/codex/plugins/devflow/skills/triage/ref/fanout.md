# Read-only helpers

Split work across subagents only when the parts are independent and only read.

- **When:** several repos, or several unrelated questions, each needing real
  reading. One repo and one question: do it yourself.
- **Bound:** at most 5 helpers, one level deep. A helper starts no helpers.
- **Read-only:** a helper reads and searches. Every edit, commit and post stays
  with you.
- **Brief each one fully:** the question, the exact repo path and ref or sha to
  read, what to ignore, and the return format. A helper knows only its brief.
- **Return format:** findings only, each one `EVIDENCE` (with `path:line` or a
  command and its output) or `INFERENCE` (with what it is based on). First line:
  `SCOPE <repo> @ <sha>`, so you can see what it actually read.
- **Re-check before use:** a helper's finding is a lead. Re-read the cited lines
  yourself before you act on it or repeat it as fact.

If helpers cannot be started, do the work yourself and say so in the report.
