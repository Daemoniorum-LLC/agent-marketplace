# skillcraft

Needs: nothing.

Write Agent Skills and find out whether they work.

| Part | Kind | Does |
|---|---|---|
| `skill-writer` | agent | Writes, packages, fixes and tests a skill (SKILL.md). A parent session delegates to it for "turn this into a skill", "my skill never triggers", "test my skill". |
| `skillcraft:skill-evaluation` | skill | Evaluates one skill: static analysis, selection (picked when it should be, skipped for near misses), and an A/B comparison against a baseline without it. Judged by default. Measured `claude -p` runs only with your consent in the conversation, after it states the commands, model, number of runs and that they are billed to your account. |

Not for subagent definitions, slash commands, hooks or CLAUDE.md files.

Phrasings that should reach the skill, kept here so its description can stay short:

- `skillcraft:skill-evaluation`: "evaluate this skill", "does my skill work", "do agents ever pick this skill", "is this skill worth keeping", "A/B test this SKILL.md".

The guidance in the agent and skill says a description may run to 1,024 characters, the general limit for any skill. This marketplace holds its own entries to 500; the `skill-writer` description is over that for now, under a dated allowance, because shortening it lowered selection.
