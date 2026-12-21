# agent-tools

Plugins for Claude Code: development and review workflows, context management, safety gates, spec-driven evidence checks, and skill writing. Each plugin is small, has its own README and changelog, and can be installed on its own.

This repository carries versioned releases only. Nothing is developed here; each release is generated from a tagged commit of a separate source repository.

| Plugin | Scope | Does |
|---|---|---|
| `seat-safety` | any repo | PreToolUse guard: refuses process signals that can take down the desktop session or other sessions |
| `devflow` | any repo | Triage, investigate, implement test-first and manage tickets; nothing is written before the approval point |
| `reviewflow` | any repo | Review a local diff or a hosted PR against a ten-category review map, with typed findings |
| `contextflow` | any repo | Keeps a session's context small: a structured handoff at a threshold, restored after `/clear`. Normally loaded per launch, not enabled globally |
| `general-gates` | any repo | PreToolUse gates: a destructive tmux verb must name its socket; a curl body file in shared temp must be the session's own. Switch off in `gates.json` |
| `perspectives` | any repo | Challenge a design or a plan before the approval point, from several independent perspectives. Read-only; advice, never an approval |
| `sddflow` | any repo | Checks at commit, push and PR/MR open that the spec-driven evidence exists and is current. Learn, strict or autonomous; no file needed in the repo |
| `skillcraft` | any repo | Write Agent Skills and evaluate them: an agent that writes and tests SKILL.md files, and a skill that measures selection and A/B against a baseline |

Each plugin's README has a `Needs:` line naming the other plugins it relies on, or `nothing`.

## Install

    claude plugin marketplace add Daemoniorum-LLC/agent-marketplace
    claude plugin install <name>@agent-tools

A local checkout works too: `claude plugin marketplace add /path/to/this/directory`.
contextflow is normally loaded per launch (`claude --plugin-dir`), not enabled globally.

Tests: `tests/run.sh`.

## Licence

Everything here is under either the MIT licence (`LICENSE-MIT`) or the Apache License 2.0 (`LICENSE-APACHE`), at your option, except the methodology guides under `docs/methodologies` and the copies bundled in plugins, which are CC0 1.0 and say so in their own text. Unless you state otherwise, a contribution you submit is accepted under both licences. The marketplace manifest has no licence field at its top level, because its schema has none there; each plugin entry in it, and each plugin manifest, declares `MIT OR Apache-2.0`.

Keep the required notices. The perspectives and reviewflow NOTICE files require specific prior written permission to use the publisher's name or associated trademarks to endorse or promote derived products.
