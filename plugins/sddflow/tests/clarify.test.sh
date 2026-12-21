#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
for file in skills/spec/{SKILL.md,ref/clarify.md}; do
    grep -Fq 'Decided —' "$file"
    grep -Fq 'Never cap decisions' "$file"
    grep -Fq 'Never waive R1' "$file"
    ! grep -Ei 'two rounds|five questions|assume approval' "$file" || exit 1
done
PACKAGE="$PWD" python3 -IB tests/approval_cases.py Approval.test_pending
echo 'ok 1 - sequential questions and explicit human answers'
