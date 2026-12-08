#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/settings/accessibility.qml"
CHECK="$ROOT/CHECK.sh"
SOURCES=(
    "$ROOT/js/settings/SettingsAccessibility.js"
    "$ROOT/components/settings/primitives/SettingsRow.qml"
    "$ROOT/components/settings/primitives/SettingsInputField.qml"
    "$ROOT/components/settings/primitives/SettingsTextField.qml"
    "$ROOT/components/settings/primitives/SettingsNumberField.qml"
    "$ROOT/components/settings/primitives/SettingsColorField.qml"
    "$ROOT/components/settings/primitives/SettingsFontField.qml"
    "$ROOT/components/settings/primitives/SettingsComboBox.qml"
    "$ROOT/components/settings/primitives/SettingsCheckBox.qml"
    "$ROOT/components/settings/primitives/SettingsButton.qml"
    "$ROOT/components/settings/primitives/SettingsTabBase.qml"
    "$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"
)

[[ -x "$RUNNER" && -f "$SUITE" ]] || {
    echo 'Settings accessibility QML suite or runner is missing' >&2
    exit 1
}
for file in "${SOURCES[@]}"; do
    [[ -s "$file" ]] || { printf 'Missing accessibility source: %s\n' "$file" >&2; exit 1; }
done
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 9 ]] || {
    echo 'Settings accessibility suite must contain nine cases' >&2
    exit 1
}
grep -Fq 'Test.finish("settings-accessibility", 9)' "$SUITE" || {
    echo 'Settings accessibility suite case count is not finalized' >&2
    exit 1
}
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_settings_accessibility_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Settings accessibility QML suite must be registered exactly once' >&2
    exit 1
}
qsw_assert_contains "$SUITE" 'Test.same(Accessibility.ancestorRowLabel(field), "Размер времени"' 'nearest SettingsRow label resolution remains covered'
qsw_assert_contains "$SUITE" 'numeric, color and font controls inherit row names and remain tab-focusable' 'numeric/color/font fields are covered together'
qsw_assert_contains "$SUITE" 'the five shared text-style columns each have a distinct accessible label' 'all five typography columns are covered'
qsw_assert_contains "$SUITE" 'Settings buttons and tabs expose keyboard and assistive-technology actions' 'navigation and action semantics are covered'
qsw_assert_delimiter_balance "$SUITE" 'Settings accessibility QML suite delimiters'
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
    printf 'SKIP: Settings accessibility QML suite not executed: %s\n' "$binary"
fi
printf 'Settings accessibility QML suite: nine cases registered and guarded: OK\n'
