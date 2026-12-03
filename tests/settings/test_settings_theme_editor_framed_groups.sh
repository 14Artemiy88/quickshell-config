#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"

source "$ROOT/tests/lib/assertions.sh"
source_file="$ROOT/components/settings/sections/SettingsColorsSection.qml"
for needle in 'delegate: SettingsGroup {' 'showFrame: true' 'heading: modelData.title' 'SettingsSaveButton {' 'SettingsResetButton {' 'host.profileController.saveScope("colors", modelData.colors)' 'settings.resetColors(modelData.colors)' 'SettingsColorField {' 'onValueEdited: function(value) { settings.setThemeDraftColor(colorName, value) }'; do
 qsw_assert_contains "$source_file" "$needle" "$needle"
done
echo 'Theme editor palette categories have independent frames and scoped Save/Reset: OK'
