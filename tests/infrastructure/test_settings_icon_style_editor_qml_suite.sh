#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/settings/icon_style_editor.qml"
EDITOR="$ROOT/components/settings/groups/SettingsIconStyleEditor.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -f "$SUITE" && -f "$EDITOR" ]] || {
    echo 'Shared icon-style QML suite sources are missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 6 ]] || {
    echo 'Shared icon-style QML suite must contain six cases' >&2
    exit 1
}
grep -Fq 'Test.finish("settings-icon-style-editor", 6)' "$SUITE" || {
    echo 'Shared icon-style QML suite case count is not finalized' >&2
    exit 1
}
grep -Fq 'function normalizedIcon(value)' "$EDITOR" || {
    echo 'Shared icon editor does not normalize glyph values' >&2
    exit 1
}
grep -Fq 'onExternalValueRevisionChanged:' "$EDITOR" || {
    echo 'Shared icon editor does not refresh after profile/reset changes' >&2
    exit 1
}
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_settings_icon_style_editor_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Shared icon-style QML suite must be registered exactly once' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'shared icon-style QML suite delimiters'
qsw_assert_delimiter_balance "$EDITOR" 'shared icon-style editor delimiters'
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
    printf 'SKIP: shared icon-style QML suite not executed: %s\n' "$binary"
fi
printf 'Shared icon-style QML suite: six icon-style binding/write/profile/reset cases registered: OK\n'
