# Changelog

- 0.2.0: Moved into this plugin. No behaviour change.
- 0.3.0: hard context ceiling that demands a handoff, orchestrator handoff shape.
- 0.3.1: a 200K threshold for Opus and Haiku so the ceiling applies; the ceiling refusal names both numbers.
- 0.4.0: hard limit (hard-ceiling), rotate reason on force, nine/eight handoff sections, re-arm reminder after a clear.
- 0.4.1: a rotate cycle keeps its rotate mark through a cooldown, and a cooldown that ends rotate asks again at any context size; the README documents hardCeilingTokens, hard-ceiling and max-age, and a test keeps every cli.sh command in it.
- 0.5.0: a `Next steps` section in both handoff shapes (the default shape's `Next` is renamed), with a numbered first action and `Uncommitted work:` and `Unanswered messages:` lines that the check requires; the clear's closing text says to compare the uncommitted work and start with item 1; a clear that loads nothing now gives the model the handoff's path and the reason. A handoff written to the 0.4.0 shape fails its check and is rewritten.
- 0.6.0: A restart request now expires after `rotateMaxAgeMinutes` (default 60). The state records when Stop read the marker in `rotateAt`. Use `cli.sh unrotate <cwd> <sid>` to cancel the request. A later `force ... rotate` starts a new one. Stop logs cancellations and expiry and withdraws the associated handoff with a note. An eval checks the first-turn guard.
- 0.7.0: a hold on the handoff request ends early once the context has grown `cooldownGrowthTokens` (new setting, default 40000, 0 switches it off) since the hold began: the fresh-conversation count after a clear, the cooldown after a retired handoff or two failed checks, and the give-up of a fresh conversation that starts over the threshold. The start size is recorded as `fromTokens` in `fresh-<sid>.json`, the `cooldown` state and the `gave-up` state; a file from an older version gets it at its next Stop. The give-up note says it lasts until that growth. A cleared conversation that went from 62,000 to over 320,000 tokens in 13 turns is now asked at the first Stop at or over the threshold. Spec 11.
- 0.7.1: a README hook table. No behaviour change.

Adapted from work by Jacob Leonard Crook. Distributed by Daemoniorum, LLC.
