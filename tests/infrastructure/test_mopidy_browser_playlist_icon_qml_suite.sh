#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/mopidy/browser_playlist_icon_styles.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" ]] || {
    echo 'Mopidy browser/playlist icon QML suite or runner is missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 3 ]] || {
    echo 'Mopidy browser/playlist icon QML suite must contain exactly three cases' >&2
    exit 1
}
grep -Fq 'Test.finish("mopidy-browser-playlist-icon-styles", 3)' "$SUITE" || {
    echo 'Mopidy browser/playlist icon QML suite result marker is incorrect' >&2
    exit 1
}
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_mopidy_browser_playlist_icon_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Mopidy browser/playlist icon QML suite must be registered exactly once' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Mopidy browser/playlist icon QML suite delimiters'
bash -n "$RUNNER"

if binary="$($RUNNER --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || {
        printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
        exit "$status"
    }
    printf 'SKIP: Mopidy browser/playlist icon QML suite not executed: %s\n' "$binary"
fi
printf 'Mopidy browser/playlist icon QML suite: three runtime cases registered and guarded: OK\n'
