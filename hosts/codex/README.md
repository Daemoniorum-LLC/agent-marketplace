# agent-tools for Codex CLI

This tree is generated from the Claude Code plugins in `plugins/` by `marketplace/adapters/hostbuild.py` (spec 34). Do not edit it by hand. What it says was observed live on **Codex CLI 0.162.1**. Another Codex build may behave differently.

## Install

From a checkout of this repository:

```sh
codex plugin marketplace add <checkout>/hosts/codex
codex plugin add devflow@agent-tools        # one line per plugin you want
codex plugin list                           # each should read "installed, enabled"
```

The plugins are contextflow, devflow, general-gates, perspectives, reviewflow, sddflow, seat-safety and skillcraft. To switch one off without removing it, set `enabled = false` under its `[plugins."<name>@agent-tools"]` entry in `$CODEX_HOME/config.toml`. A per-command `-c plugins."<name>@agent-tools".enabled=false` override had no effect on 0.162.1.

## Trust the hooks, or the gates do nothing

general-gates, sddflow, seat-safety and contextflow work through hooks. **Codex runs no plugin hook until you trust it, so the gates do nothing until you trust them:** a commit, a `tmux` kill or a `pkill` that general-gates, sddflow or seat-safety would refuse goes ahead, and `codex exec` gives no warning that hooks were skipped.

To trust them, start the interactive `codex` once after installing. It shows **Hooks need review** ("N hooks are new or changed. Hooks can run outside the sandbox after you trust them"). Choose **Review hooks** to see each hook's plugin, event, matcher and command, then **Trust all** (or `t` on the list). Choosing "Continue without trusting" leaves the hooks off. Codex keeps your choice in `$CODEX_HOME/config.toml` under `[hooks.state]`. After that, the hooks also run in `codex exec`.

Trust again after an update. Codex trusts each hook by a hash of its definition, so when a plugin update changes a hook, the screen comes back ("1 hook is new or changed"). Until you trust it again, that hook is off, again without a warning in `codex exec`.

Trust survives removal. `codex plugin remove` leaves the `[hooks.state]` entries in place. If the same hooks are installed again, they run at once, with no review screen. Delete the entries by hand if you want to be asked again.

`--dangerously-bypass-hook-trust` runs hooks without stored trust for one invocation. It is meant for automation that already vets hook sources. It is not the normal route.

What the hooks do once trusted:

- **general-gates and seat-safety** refuse the commands they guard. Codex reports "Command blocked by PreToolUse hook" with the guard's own message.
- **sddflow** in strict mode (`SDDFLOW_MODE=strict`) refuses a commit that its rules refuse. In learn mode it lets the commit through and its advice reaches the model. Its clarify-stop check (`AskUserQuestion`) has not been run on Codex. `PostToolUseFailure` does not exist on Codex, so that hook is left out.
- **contextflow**'s hooks run, but it measures nothing on Codex: the Codex session log has no turn with the token usage it reads. It never asks for a handoff here.

Under the default `workspace-write` sandbox, Codex makes `.git` read-only, so `git commit` fails there with or without these plugins.

## Skills: use `$plugin:skill`, there is no slash command

Plugin skills are not slash commands in Codex: the `/` menu lists only Codex's own commands. To start a skill by name, mention it with `$`, for example `$devflow:investigate <question>` or `$reviewflow:review staged`. Typing `$` in the composer lists the enabled plugin skills. Codex also picks a skill on its own when a request matches its description. Skills are namespaced, so `reviewflow:review` and `sddflow:review` do not clash.

`sddflow:rules` is meant to be started only by a person. Codex has no way to hide a skill from the model, so only the skill's own description asks the model not to start it.

Where a skill names `${CLAUDE_PLUGIN_ROOT}`, the generated copy carries a note giving the plugin folder. Codex does not expand the variable in skill text.

## Agents: no route on Codex

Codex 0.162.1 has no route for agents shipped by a plugin. Its `spawn_agent` tool takes a task name and a message, but no role. So the plugins' named agents (devflow's cold-reader, perspectives' architect, devils-advocate, optimist, pessimist and adversarial-reviewer, reviewflow's lens and breaker, skillcraft's skill-writer) are left out of this tree. A skill that asks for one of them may start a generic subagent and give it the role's text, or do the work itself. Either way, the named agent with its own tools and model is not available.

`skillcraft:skill-evaluation` stays in judged mode here, and it never runs `claude`. In the live run (skillcraft 0.3.0) its judged report still named `claude -p` for later. skillcraft 0.3.1 changes the skill so that on a host other than Claude Code the report names no `claude` command, but 0.3.1 has not been run live on Codex.
