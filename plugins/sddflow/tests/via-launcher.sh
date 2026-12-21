#!/usr/bin/env bash
# Stand-in for hooks/gate.sh in the rule suites (UNDER_TEST=plugins/sddflow/tests/via-launcher.sh): runs the real
# gate through the launcher, as hooks.json does, so the same cases show the launcher changes no healthy verdict.
exec sh "$(dirname "${BASH_SOURCE[0]}")/../hooks/guard-run.sh" gate.sh "$@"
