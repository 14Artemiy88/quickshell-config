#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/settings/description_markers.qml"
DESCRIPTION="$ROOT/components/settings/primitives/SettingsDescription.qml"
ROW="$ROOT/components/settings/primitives/SettingsRow.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -f "$SUITE" && -f "$DESCRIPTION" && -f "$ROW" ]] || {
    echo 'Settings description marker QML suite sources are missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 5 ]] || {
    echo 'Settings description marker suite must contain four cases' >&2
    exit 1
}
grep -Fq 'Test.finish("settings-description-markers", 5)' "$SUITE" || {
    echo 'Settings description marker suite case count is not finalized' >&2
    exit 1
}
grep -Fq 'Component.onCompleted: root.attachToPreviousField()' "$DESCRIPTION" || {
    echo 'Settings description does not attach to the preceding settings field' >&2
    exit 1
}
grep -Fq 'settingsHelpMarkerVisible' "$ROW" || {
    echo 'SettingsRow does not expose the collapsed-comment marker' >&2
    exit 1
}
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_settings_description_markers_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Settings description marker QML suite must be registered exactly once' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Settings description marker QML suite delimiters'
qsw_assert_delimiter_balance "$DESCRIPTION" 'Settings description primitive delimiters'
qsw_assert_delimiter_balance "$ROW" 'Settings row marker delimiters'
qsw_assert_contains "$DESCRIPTION" 'onTargetItemChanged: root.registerTarget()' 'explicit help targets register immediately when assigned'
qsw_assert_contains "$DESCRIPTION" 'for (var i = 0; i < siblings.length; ++i)' 'adjacent field lookup iterates the QML child list safely'
qsw_assert_contains "$DESCRIPTION" 'visible: root.showText || root.height > 0.5' 'collapsed help does not leave an orphaned marker'
qsw_assert_contains "$SUITE" 'groupNote.visible, false' 'unattached group help does not show a misplaced marker'
qsw_assert_contains "$SUITE" 'marker remains visible while its comment is expanded' 'info marker stays visible while toggling its explanation'
qsw_assert_contains "$ROW" 'rowLabel.paintedWidth' 'field marker follows the label like a superscript'
qsw_assert_contains "$ROW" 'root.settingsHelpDescription.expanded = !root.settingsHelpDescription.expanded' 'row info interaction toggles the comment'
qsw_assert_contains "$ROOT/components/settings/primitives/SettingsCheckBox.qml" 'root.settingsHelpDescription.expanded = !root.settingsHelpDescription.expanded' 'checkbox info interaction toggles the comment'
qsw_assert_not_contains "$ROW" '&& !root.settingsHelpDescription.expanded' 'row marker stays visible while its comment is open'
qsw_assert_not_contains "$ROOT/components/settings/primitives/SettingsCheckBox.qml" '&& !root.settingsHelpDescription.expanded' 'checkbox marker stays visible while its comment is open'
qsw_assert_contains "$ROOT/components/settings/primitives/SettingsCheckBox.qml" 'checkboxLabel.paintedWidth' 'checkbox marker follows the label like a superscript'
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
    printf 'SKIP: Settings description marker QML suite not executed: %s\n' "$binary"
fi
printf 'Settings field comments and info marker: five QML cases registered: OK\n'
