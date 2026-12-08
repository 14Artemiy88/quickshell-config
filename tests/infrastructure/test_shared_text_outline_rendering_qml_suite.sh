#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/settings/shared_text_outline_rendering.qml"
CHECK="$ROOT/CHECK.sh"
[[ -x "$RUNNER" && -f "$SUITE" ]] || { echo 'shared text outline QML suite sources are missing' >&2; exit 1; }
grep -Fq 'styleId: "mopidyStatusFont"' "$SUITE" || { echo 'Mopidy status role is not exercised by shared outline QML suite' >&2; exit 1; }
grep -Fq 'Config.textStyleOutlineSettings = ({' "$SUITE" || { echo 'QML suite does not exercise live outline map replacement' >&2; exit 1; }
grep -Fq 'mopidyStatus.outlineOffsets.length, 16' "$SUITE" || { echo 'QML suite does not verify expanded stroke layers' >&2; exit 1; }
[[ "$(grep -c 'Test.runCase(' "$SUITE" || true)" -eq 1 ]] || { echo 'shared text outline QML suite case count mismatch' >&2; exit 1; }
grep -Fq 'Test.finish("shared-text-outline-rendering", 1)' "$SUITE" || { echo 'shared text outline QML suite finish marker mismatch' >&2; exit 1; }
[[ "$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_shared_text_outline_rendering_qml_suite.sh"' "$CHECK" || true)" -eq 1 ]] || { echo 'shared text outline QML suite must be registered exactly once' >&2; exit 1; }
qsw_assert_delimiter_balance "$SUITE" 'shared text outline QML suite delimiters'
if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || { printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2; exit "$status"; }
    printf 'SKIP: shared text outline QML suite not executed: %s\n' "$binary"
fi
printf 'Shared text outline live-render QML suite: registered: OK\n'
