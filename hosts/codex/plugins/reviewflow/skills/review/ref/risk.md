# Risk profile and review shape

Score the diff before reading it closely. The score sets how much you read and
whether to split the work. It never lets you skip the repo's own rules.

## Measure

- `files` — changed files (`git diff --stat`)
- `lines` — added + deleted
- `dirs` — distinct top-level directories touched
- `surfaces` — tags from the table below that the diff's **behaviour** touches
  (what the code does, not what a filename suggests)

| Surface | The diff changes… |
|---|---|
| `auth` | authentication, authorisation, permissions, tokens, tenancy or ownership scoping |
| `data` | queries, schema, migrations, persistence, caches |
| `concurrency` | locks, async ordering, threads, timers, retries, cancellation |
| `lifecycle` | opening or closing resources: connections, files, processes, subscriptions |
| `external` | calls to another service, a network fetch, a subprocess, a tool or model output used as input |
| `contract` | an exported API, a wire or file format, an event or message shape, a CLI flag |
| `config` | configuration, environment, feature flags, CI or build definitions |
| `secrets` | credentials, keys, crypto |

## Classify

| Risk | When |
|---|---|
| low | ≤ 2 files, ≤ 50 lines, no surface tag |
| high | ≥ 8 files, or ≥ 250 lines, or any of `auth`, `secrets`, `data` with a migration, `concurrency` |
| medium | everything else |

## Shape

| Risk | Shape |
|---|---|
| low | inline, all ten categories, no subagents |
| medium | inline, unless the diff spans ≥ 3 directories; then fan out |
| high | fan out |

The shape the table gives is **required**, not advice. "The files look alike",
"I can read it all myself" and "it is faster inline" do not change it: the point
of fan-out on a high-risk diff is independent readers, not speed. Only two
things may change the shape or the thresholds, and the profile line names
which one did:

- a rule the repo states (its review document or `CLAUDE.md`), quoted;
- an explicit request from the user in this conversation.

You may not override it yourself.

Fan-out groups (one `lens` agent each, all started in one message):

| Group | Categories |
|---|---|
| A | Correctness, Tests |
| B | Design and placement, Simplicity, Reuse, Maintainability |
| C | Security, Performance, Observability |
| D | Conventions (repo rules, docs, diagrams) |

Never more than these four. Never let a lens start its own subagents. If agents
cannot be started, run inline and add "fan-out unavailable, reviewed inline" to
Could not verify.

## Breakers (adversarial agents)

Breakers run **in addition to** the lenses, in the same message, one
`reviewflow:breaker` agent per surface: security, design, operations, tests.

| When | Breakers |
|---|---|
| risk is high | all four |
| the user asks for an adversarial review ("adversarial", "try to break it", the `adversarial` argument) | all four, whatever the risk |
| otherwise | none |

The same overrides as the shape apply, and the profile line names them. If agents
cannot be started, say so in Could not verify. Never imitate a breaker inline:
its value is a reader that has not seen your reasoning.

A surface tag means its categories get a close read even inline: `auth`,
`secrets`, `external` → Security; `data`, `lifecycle` → Correctness and
Observability; `concurrency` → Correctness and Tests (a reading of the code is
never proof for an ordering bug; see `evidence.md`); `contract` → Correctness
plus a search for every caller.

## Profile line

Print exactly one line:

```
profile: risk=<low|medium|high> files=<n> lines=<n> dirs=<n> surfaces=<tags|none> shape=<inline|fanout:<groups>> breakers=<none|security,design,operations,tests> [overrides=<repo:"quoted rule" | user:"quoted request">]
```
