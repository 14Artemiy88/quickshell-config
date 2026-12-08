#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SETTINGS="$ROOT/Settings.qml"
EDITOR="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"

qsw_assert_contains "$SETTINGS" 'property int textStyleResetRevision: 0' 'a dedicated revision exists for explicit Reset/profile changes'
qsw_assert_contains "$SETTINGS" 'onActiveProfileChanged: textStyleResetRevision++' 'switching profile invalidates text controls'
qsw_assert_contains "$SETTINGS" 'function markTextStyleReset() { root.textStyleResetRevision++ }' 'global reset entry points can invalidate text controls'
qsw_assert_not_contains "$SETTINGS" 'textStyleValuesRevision' 'snapshot changes never trigger a global editor fan-out'
qsw_assert_contains "$EDITOR" 'root.settingsObject.textStyleResetRevision' 'editors observe explicit Reset/profile invalidation'
qsw_assert_not_contains "$EDITOR" 'root.settingsObject.resetOverridesRevision' 'ordinary dirty-cache updates do not refresh all text fields'
qsw_assert_not_contains "$EDITOR" 'onValueEdited: root.noteValueEdited()' 'ordinary edits do not trigger a row-wide revision'
qsw_assert_not_contains "$SETTINGS" 'textStyleProfileDefaultsCache' 'row-level profile-default cache is removed with primitive Reset'
qsw_assert_not_contains "$EDITOR" 'resetAvailable' 'no per-row Reset availability binding can form a loop'
qsw_assert_not_contains "$EDITOR" 'SettingsResetButton {' 'all text Reset actions are owned by the containing page/profile'

echo 'Text-style targeted revisions and non-blocking edit path: PASS'
