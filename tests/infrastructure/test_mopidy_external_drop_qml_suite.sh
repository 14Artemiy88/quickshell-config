#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/mopidy/external_drop.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" ]] || {
    echo 'Mopidy external drop QML suite or runner is missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 5 ]] || {
    echo 'Mopidy external drop QML suite must contain exactly five cases' >&2
    exit 1
}
grep -Fq 'Test.finish("mopidy-external-file-drop", 5)' "$SUITE" || {
    echo 'Mopidy external drop QML suite result marker is incorrect' >&2
    exit 1
}
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_mopidy_external_drop_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Mopidy external drop QML suite must be registered exactly once' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Mopidy external drop QML suite delimiters'
bash -n "$RUNNER"

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || {
        printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
        exit "$status"
    }
    printf 'SKIP: Mopidy external drop QML suite not executed: %s\n' "$binary"
fi
printf 'Mopidy external drop QML suite: five runtime cases registered and guarded: OK\n'
