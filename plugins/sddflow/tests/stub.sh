#!/usr/bin/env bash
# Stub for the must-fail runs: stands in for hooks/gate.sh (UNDER_TEST=plugins/sddflow/tests/stub.sh). It reads the
# hook payload, does nothing and allows everything, so every test that expects a refusal or a ledger line must fail
# against it. Replaced in use by the real gate; it never writes anything.
cat >/dev/null
exit 0
