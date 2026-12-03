#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
QML="$ROOT/components/settings/sections/SettingsWindowSection.qml"
source "$ROOT/tests/lib/assertions.sh"
for needle in \
 'heading: "Положение и размер окна"' \
 'showFrame: true' \
 'model: ["X", "Y", "Width", "Height"]' \
 'value: Number(settings.settingsGeometry[fieldIndex])' \
 'text: "УМНОЕ ПЕРЕМЕЩЕНИЕ"' \
 'onClicked: host.settingsMoveRequested()' \
 'Esc — завершить перемещение и вернуться сюда.'; do
 qsw_assert_contains "$QML" "$needle" "settings window smart-move frame: $needle"
done
qsw_assert_before "$QML" 'heading: "Положение и размер окна"' 'text: "УМНОЕ ПЕРЕМЕЩЕНИЕ"' 'smart move follows the position/size heading'
echo 'Settings Window Smart Moving controls share the coordinates frame: OK'
