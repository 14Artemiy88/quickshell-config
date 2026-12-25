#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/settings/text_style_global_refresh.qml"
EDITOR="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"
SETTINGS="$ROOT/Settings.qml"
FIELD="$ROOT/components/settings/primitives/SettingsFontField.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -f "$SUITE" && -f "$EDITOR" && -f "$SETTINGS" && -f "$FIELD" ]] || {
    echo 'Text-style global-refresh QML suite sources are missing' >&2
    exit 1
}
[[ "$(grep -c 'Test\.runCase(' "$SUITE" || true)" -eq 4 ]] || {
    echo 'Text-style global-refresh suite must contain four cases' >&2
    exit 1
}
grep -Fq 'Test.finish("settings-text-style-global-refresh", 4)' "$SUITE" || {
    echo 'Text-style global-refresh suite case count is not finalized' >&2
    exit 1
}
grep -Fq 'root.settingsObject.textStyleResetRevision' "$EDITOR" || {
    echo 'Text editor does not observe global Reset/profile invalidation' >&2
    exit 1
}
grep -Fq 'root.settingsObject.profilesRevision' "$EDITOR" || {
    echo 'Text editor does not observe saved profile changes' >&2
    exit 1
}
! grep -Fq 'SettingsResetButton {' "$EDITOR" || {
    echo 'Text editor must not contain a per-row Reset button' >&2
    exit 1
}
! grep -Fq 'resetAvailable' "$EDITOR" || {
    echo 'Text editor must not compute per-row Reset availability' >&2
    exit 1
}
grep -Fq 'property int textStyleResetRevision: 0' "$SETTINGS" || {
    echo 'Settings global Reset revision is missing' >&2
    exit 1
}
grep -Fq 'onActiveProfileChanged: textStyleResetRevision++' "$SETTINGS" || {
    echo 'Profile switching does not refresh dynamic text-field values' >&2
    exit 1
}
grep -Fq 'field.text = next' "$FIELD" || {
    echo 'Font field does not synchronize externally changed values' >&2
    exit 1
}
grep -Fq 'onTextEdited: root.draftValue = text' "$FIELD" || {
    echo 'Font field does not keep typed text in its draft owner' >&2
    exit 1
}
! grep -Fq 'Binding {' "$FIELD" || {
    echo 'Font field must not swap TextField.text bindings on focus' >&2
    exit 1
}
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_settings_text_style_global_refresh_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Text-style global-refresh QML suite must be registered exactly once' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Text-style global-refresh QML suite delimiters'
qsw_assert_delimiter_balance "$EDITOR" 'Text-style editor delimiters'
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
    printf 'SKIP: text-style global-refresh QML suite not executed: %s\n' "$binary"
fi
printf 'Text-style global-refresh suite: four global Reset/profile/font-draft cases registered: OK\n'
