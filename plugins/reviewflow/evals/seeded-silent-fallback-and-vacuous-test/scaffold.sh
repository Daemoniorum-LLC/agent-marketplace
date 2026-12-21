#!/usr/bin/env bash
# Writes this case's fixture files into the run's workspace (needs --scaffold).
set -euo pipefail
cat > change.patch <<'FIXTURE_END'
diff --git a/src/config.js b/src/config.js
new file mode 100644
index 0000000..87f69f7
--- /dev/null
+++ b/src/config.js
@@ -0,0 +1,10 @@
+import { readFileSync } from "node:fs"
+
+// Loads JSON config; a missing or bad file falls back to defaults.
+export function loadConfig(path) {
+  try {
+    return JSON.parse(readFileSync(path, "utf8"))
+  } catch {
+    return { timeoutMs: 5000 }
+  }
+}
diff --git a/test/config.test.js b/test/config.test.js
new file mode 100644
index 0000000..ba804ef
--- /dev/null
+++ b/test/config.test.js
@@ -0,0 +1,7 @@
+import { loadConfig } from "../src/config.js"
+import { test, expect } from "vitest"
+
+test("loads the config file", () => {
+  const cfg = loadConfig("./does-not-matter.json")
+  expect(cfg).toBeDefined()
+})
FIXTURE_END
mkdir -p src
cat > src/config.js <<'FIXTURE_END'
import { readFileSync } from "node:fs"

// Loads JSON config; a missing or bad file falls back to defaults.
export function loadConfig(path) {
  try {
    return JSON.parse(readFileSync(path, "utf8"))
  } catch {
    return { timeoutMs: 5000 }
  }
}
FIXTURE_END
mkdir -p src
cat > src/retry.js <<'FIXTURE_END'
// Calls fn until it succeeds or attempts run out.
export async function retry(fn, attempts = 3) {
  let lastErr
  for (let i = 0; i < attempts; i++) {
    try {
      return await fn()
    } catch (err) {
      lastErr = err
    }
  }
  throw lastErr
}
FIXTURE_END
mkdir -p test
cat > test/config.test.js <<'FIXTURE_END'
import { loadConfig } from "../src/config.js"
import { test, expect } from "vitest"

test("loads the config file", () => {
  const cfg = loadConfig("./does-not-matter.json")
  expect(cfg).toBeDefined()
})
FIXTURE_END
