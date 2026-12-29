#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"

EDITOR="$ROOT/components/settings/groups/SettingsTextStyleEditor.qml"
FONT="$ROOT/components/settings/primitives/SettingsFontField.qml"
NUMBER="$ROOT/components/settings/primitives/SettingsNumberField.qml"
COLOR="$ROOT/components/settings/primitives/SettingsColorField.qml"
SETTINGS="$ROOT/Settings.qml"

for file in "$EDITOR" "$FONT" "$NUMBER" "$COLOR" "$SETTINGS"; do
    [[ -f "$file" ]] || { printf 'Missing text-style synchronization source: %s\n' "$file" >&2; exit 1; }
done

# The editor revision invalidates dynamic targetObject[propertyName] reads only on external Reset/profile changes.
qsw_assert_contains "$EDITOR" 'root.settingsObject.textStyleResetRevision' 'all fields react to explicit global Reset changes'
qsw_assert_contains "$EDITOR" 'root.settingsObject.profilesRevision' 'all fields react to profile switches'
qsw_assert_not_contains "$EDITOR" 'localValueRevision' 'row edits do not trigger a second binding revision'
qsw_assert_not_contains "$EDITOR" 'SettingsResetButton {' 'the common text row has no primitive Reset control'
qsw_assert_contains "$EDITOR" 'var revision = root.externalValueRevision' 'dynamic target property lookup is revision-backed'
qsw_assert_count "$EDITOR" 'externalValueRevision: root.externalValueRevision' 7 'revision reaches five text fields plus shared outline color and width'

# Every primitive refreshes its visible editor from the new profile-backed value.
for file in "$FONT" "$NUMBER" "$COLOR"; do
    qsw_assert_contains "$file" 'property string externalValueRevision: ""' "$(basename "$file") receives external revisions"
    qsw_assert_contains "$file" 'onExternalValueRevisionChanged: root.syncFromValue()' "$(basename "$file") resynchronizes on Reset/profile changes"
    qsw_assert_contains "$file" 'onValueChanged: root.syncFromValue()' "$(basename "$file") follows changed values"
done

# Number and color controls must discard stale text on a non-edit focus cycle.
qsw_assert_contains "$NUMBER" 'onTextEdited: userEdited = true' 'number input distinguishes actual user edits'
qsw_assert_contains "$NUMBER" 'if (!userEdited)' 'number field never commits after focus alone'
qsw_assert_contains "$NUMBER" 'field.userEdited = false' 'number reset clears stale edit state'
qsw_assert_contains "$COLOR" 'onTextEdited: userEdited = true' 'color input distinguishes actual user edits'
qsw_assert_contains "$COLOR" 'if (!userEdited)' 'color field never commits text after focus alone'
qsw_assert_contains "$COLOR" 'field.userEdited = false' 'color reset clears stale edit state'
qsw_assert_contains "$FONT" 'var targetValue = root.targetObject[root.targetProperty]' 'font field reads the authoritative target property on external reset'
qsw_assert_contains "$FONT" 'root.lastCommittedValue = next' 'font field updates its committed baseline on external reset'
qsw_assert_contains "$FONT" 'onTextEdited: root.draftValue = text' 'font field keeps edits in its single visible draft value'
qsw_assert_not_contains "$FONT" 'Binding {' 'font field does not swap text bindings during focus changes'
qsw_assert_not_contains "$FONT" 'onActiveFocusChanged:' 'focus changes cannot restore stale font text'
qsw_assert_contains "$NUMBER" 'if (activeFocus) root.syncFromValue()' 'size and coordinate fields take the authoritative value on focus gain'
qsw_assert_contains "$COLOR" 'if (activeFocus) root.syncFromValue()' 'color field takes the authoritative value on focus gain'

# Text-style revisions are intentionally targeted: ordinary edits must not fan out
# to all rows; only global Reset and profile changes refresh dynamic Config reads.
qsw_assert_contains "$SETTINGS" 'property int textStyleResetRevision: 0' 'Settings exposes an explicit reset revision'
qsw_assert_contains "$SETTINGS" 'onActiveProfileChanged: textStyleResetRevision++' 'profile selection refreshes text controls'
qsw_assert_contains "$SETTINGS" 'function markTextStyleReset() { root.textStyleResetRevision++ }' 'global resets refresh text controls explicitly'
qsw_assert_not_contains "$SETTINGS" 'textStyleValuesRevision' 'ordinary snapshot edits do not trigger a global text-control refresh'

qsw_assert_delimiter_balance "$EDITOR" 'text-style editor delimiters'
qsw_assert_delimiter_balance "$FONT" 'font field delimiters'
qsw_assert_delimiter_balance "$NUMBER" 'number field delimiters'
qsw_assert_delimiter_balance "$COLOR" 'color field delimiters'

echo 'Text-style profile synchronization across font, size, color, X and Y: PASS'
