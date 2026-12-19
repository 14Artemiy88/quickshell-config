#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/Dashboard.qml"
for token in 'id: settingsButton' 'text: "󰒓"' 'font.family: "Symbols Nerd Font Mono"' 'Accessible.role: Accessible.Button' 'Accessible.name: "Открыть настройки"' 'SettingsPrimitives.SettingsToolTip {' 'parent: settingsButton' 'visible: settingsMouse.containsMouse' 'text: "Настройки"' 'root.registerNavigationTarget(settingsButton)' 'root.unregisterNavigationTarget(settingsButton)' 'root.closeRequested()' 'root.settingsRequested()' 'id: cardEditButton' 'Нажми «Изменить» в заголовке'; do qsw_assert_contains "$QML" "$token"; done
for token in 'component QuickAction:' 'QuickAction {' 'label: "Лаунчер"' 'label: "Календарь"' 'Настроить карточки' 'color: "#55000000"'; do qsw_assert_not_contains "$QML" "$token" 'obsolete Dashboard quick action removed'; done
for token in 'Layout.preferredWidth: 36' 'Layout.preferredHeight: 36' 'font.pixelSize: Config.uiFontSize(16)'; do qsw_assert_section_contains "$QML" 'id: settingsButton' 'id: closeButton' "$token" 'compact Settings button geometry'; done
for token in 'visible: root.open && !root.layoutEditMode' 'MouseArea {' 'anchors.fill: parent' 'onClicked: root.closeRequested()'; do qsw_assert_section_contains "$QML" $'Item {\n        id: dashboardDismissLayer' $'\n    Rectangle {\n        id: drawer' "$token" 'Dashboard dismiss layer'; done
qsw_assert_section_not_contains "$QML" $'Item {\n        id: dashboardDismissLayer' $'\n    Rectangle {\n        id: drawer' 'color:' 'dismiss backdrop has no filled background'
qsw_assert_section_not_contains "$QML" $'Item {\n        id: dashboardDismissLayer' $'\n    Rectangle {\n        id: drawer' 'opacity:' 'dismiss backdrop has no animated opacity'
printf 'Dashboard icon-only corner Settings button: PASS\n'
