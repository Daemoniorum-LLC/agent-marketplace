#!/usr/bin/env bash
# tests/run.sh [plugin ...]: run every plugins/<p>/tests/*.test.sh, plus tests/*.test.sh (all of them when no plugin is named).
# Each test file prints TAP lines ("ok N - …" / "not ok N - …" / "ok N - … # SKIP COULD-NOT-LOOK …") and exits
# non-zero if any test failed. UNDER_TEST=<path> is passed through, so a stub implementation can be run against
# the same tests (the must-fail runs in each spec's §10). PLUGINS_DIR overrides plugins/ (tests/selftest.sh).
# Per test file: a "not ok" line or a non-zero exit is FAIL; zero ok/not-ok lines is COULD-NOT-LOOK (it ran nothing).
# Exit: 1 if anything FAILED (a failure outranks a could-not-look); else 2 if anything could not look (a named plugin
# with no test file, a test file that ran nothing, no plugins at all); else 0.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PD="${PLUGINS_DIR:-$ROOT/plugins}"
pass=0 fail=0 skip=0 failed=0 nolook=0
# run_file <label> <file>: run one test file and fold its TAP lines into the counts.
run_file() {
    local label="$1" f="$2" out frc ok sk no
    out="$(bash "$f" 2>&1)"; frc=$?
    printf '%s\n' "$out" | sed "s|^|[$label/$(basename "$f")] |"
    # Accept TAP with or without a number. A diagnostic beginning with # is not a result.
    read -r ok sk no < <(awk '
        /^ok([[:space:]]|$)/ { ok++; if (tolower($0) ~ /[[:space:]]#[[:space:]]*skip([[:space:]]|$)/) sk++ }
        /^not ok([[:space:]]|$)/ { no++ }
        END { print ok+0, sk+0, no+0 }' <<<"$out")
    pass=$((pass + ok - sk)); skip=$((skip + sk)); fail=$((fail + no))
    if [ "$no" -gt 0 ] || [ "$frc" -ne 0 ]; then failed=1
        if [ "$no" -eq 0 ]; then fail=$((fail + 1)); echo "FAIL: $label/$(basename "$f") exited $frc with no 'not ok' line"; fi
    elif [ $((ok - sk + no)) -eq 0 ]; then nolook=1; echo "COULD-NOT-LOOK: $label/$(basename "$f") ran no test (no lines, or skips only)"; fi
}
RT_ALL=0; [ $# -gt 0 ] || RT_ALL=1
[ $# -gt 0 ] || set -- $(ls "$PD" 2>/dev/null)
[ $# -gt 0 ] || { echo "COULD-NOT-LOOK: no plugins under $PD"; echo "tests: 0 passed, 0 failed, 0 skipped (could not look)"; exit 2; }
# Keep this check self-contained because the packaged runner ships alone.
# A dedicated account makes ownership attributable. Never delete by prefix.
scratch_inventory() {
    python3 -IB - 2>/dev/null <<'PYTHON'
import hashlib, os
uid = os.getuid()
lock = "bench-sandbox-setup.%d.lock" % uid
node_tmp = os.getenv("TMPDIR") or os.getenv("TMP") or os.getenv("TEMP")
roots = {os.path.abspath(p) for p in (node_tmp, "/tmp", "/var/tmp") if p}
entries = []
scanned = False
for root in sorted(roots):
    try:
        listing = os.scandir(root)
    except FileNotFoundError:
        continue
    with listing:
        scanned = True
        for entry in listing:
            if entry.name == lock or entry.name.startswith(("bench-repo.", "split-acc-", "split-env-")):
                info = entry.stat(follow_symlinks=False)
                if info.st_uid == uid:
                    entries.append((entry.path, info.st_dev, info.st_ino, info.st_ctime_ns))
if not scanned:
    raise SystemExit(1)
print(hashlib.sha256(repr(sorted(entries)).encode()).hexdigest())
PYTHON
}
if [ "$RT_ALL" -eq 1 ]; then
    before=$(scratch_inventory) || before=""
fi
for p in "$@"; do
    files=("$PD/$p"/tests/*.test.sh)
    [ -e "${files[0]}" ] || { echo "COULD-NOT-LOOK: no tests for plugin '$p'"; nolook=1; continue; }
    for f in "${files[@]}"; do run_file "$p" "$f"; done
done
# Repo-level tests (tests/*.test.sh) run with the full suite, not when plugins are named.
# REPO_TESTS_DIR overrides tests/ (tests/selftest.sh).
if [ "$RT_ALL" -eq 1 ]; then
    for f in "${REPO_TESTS_DIR:-$ROOT/tests}"/*.test.sh; do
        [ -e "$f" ] && run_file "repo" "$f"
    done
    if after=$(scratch_inventory) && [ -n "$before" ] && [ "$before" = "$after" ]; then
        echo "Benchmark scratch unchanged"
    else
        failed=1
        fail=$((fail + 1))
        echo "FAIL: benchmark scratch changed or could not be verified"
    fi
fi
echo "tests: $pass passed, $fail failed, $skip skipped (could not look)"
[ "$failed" -eq 0 ] || exit 1
[ "$nolook" -eq 0 ] || exit 2
exit 0
