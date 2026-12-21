# Proof of a fix

A fix is done when an observation that **fails before** the fix **passes after**
it, for the defect's own reason. Choose that observation before writing the fix.

## Choose the cheapest form that can see the defect

| Form | Use when the defect shows up as… |
|---|---|
| `automated test` | behaviour reachable from a test: a calculation, a guard, parsing, validation, a contract, an error path |
| `query or log` | a fact about stored data, a log line, a metric |
| `running app` | something only real when the app runs: a screen value, a dialog, a full request through the live service |
| `screenshot` | a layout or rendering defect; the image is the proof |
| `static` | pure structure a compiler, type checker or linter decides, with no feasible runtime check; say why |

Take the first form that can actually observe this defect. A more expensive form
is a reason to look for a cheaper one, never a reason to drop the fix.

**`static` is never enough** for:
- races, deadlocks, ordering or visibility between threads, tasks or processes;
- leaks and teardown: connections, files, timers, subscriptions;
- state machines: login, reconnect, retry, failover.

These need a runtime proof, at least a test that drives the ordering. If none is
possible here, say so: the fix is not proven, and the report says that in its
first line.

## Recording it

```
proof: <form>
  observe: <the command, query or step that shows the defect>
  before: <what it shows now, the failure>
  after: <what it must show once fixed>
```

For `automated test`, `before` must be a failure **on the assertion**. A compile
error, a missing import or a missing file proves nothing about the defect.

## When nothing can prove it

Stop only when the defect can neither be traced to a cause nor observed by any
form above: not reproducible, missing the detail needed to choose a form, or not
a defect (a feature request). Say which, and what would unblock it.
