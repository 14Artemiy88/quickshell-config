#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SETTINGS="$ROOT/components/settings"
source "$ROOT/tests/lib/assertions.sh"
for pair in \
 "$SETTINGS/primitives/SettingsTabBase.qml|property color normalBackground: \"transparent\"" \
 "$SETTINGS/primitives/SettingsTabBase.qml|property color selectedBackground: \"transparent\"" \
 "$SETTINGS/primitives/SettingsTabBase.qml|property color persistentSelectedBackground: \"transparent\"" \
 "$SETTINGS/primitives/SettingsInputField.qml|color: \"transparent\"" \
 "$SETTINGS/primitives/SettingsComboBox.qml|color: \"transparent\"" \
 "$SETTINGS/primitives/SettingsComboBox.qml|color: Config.settingsBackground" \
 "$SETTINGS/primitives/SettingsCheckBox.qml|color: root.checked ? Config.accent : \"transparent\"" \
 "$SETTINGS/primitives/SettingsSaveButton.qml|property color backgroundColor: \"transparent\"" \
 "$SETTINGS/primitives/SettingsResetButton.qml|property color backgroundColor: \"transparent\"" \
 "$SETTINGS/SettingsWidget.qml|color: Config.settingsBackground"; do
 file="${pair%%|*}"; needle="${pair#*|}"
 qsw_assert_contains "$file" "$needle" "transparent settings surfaces: $file $needle"
done
schedule_popup="$SETTINGS/sections/SettingsTimerScheduleSection.qml"
qsw_assert_section_contains "$schedule_popup" 'id: datePopup' '    SettingsGroup {' 'color: Config.settingsBackground' 'Date picker overlay keeps its own readable popup surface'
qsw_assert_section_contains "$schedule_popup" 'id: datePopup' '    SettingsGroup {' 'border.width: Config.popupBordersEnabled' 'Date picker overlay follows popup border category'
qsw_assert_count "$schedule_popup" 'color: Config.settingsBackground' 1 'Date picker popup is the only filled surface in the schedule section'
while IFS= read -r -d '' file; do
 case "$(basename "$file")" in SettingsWidget.qml|SettingsComboBox.qml|SettingsTimerScheduleSection.qml|SettingsInfoPopup.qml) continue ;; esac
 if grep -Fq 'color: Config.settingsBackground' "$file" || grep -Fq 'backgroundColor: Config.settingsBackground' "$file"; then
  echo "section-local resting fill remains in ${file#"$ROOT/"}" >&2; exit 1
 fi
done < <(find "$SETTINGS" -type f -name '*.qml' -print0)
echo 'Settings controls and tabs use transparent resting surfaces; window and popup menu remain readable: OK'
