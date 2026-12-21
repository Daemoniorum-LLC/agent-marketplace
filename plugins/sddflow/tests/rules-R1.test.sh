#!/usr/bin/env bash
# The eight controls run both directly and through the shared guard.
set -eu
cd "$(dirname "$0")/../../.."
python3 -IB plugins/sddflow/tests/approval.py
if [[ -z ${UNDER_TEST:-} ]]; then
    python3 -IB plugins/sddflow/tests/approval_cases.py
fi
