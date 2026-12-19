#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL_QML="$ROOT/shell.qml"
NOTIFICATIONS="$ROOT/components/notifications/Notifications.qml"
GEOMETRY="$ROOT/js/settings/SettingsGeometry.js"
MODULES="$ROOT/components/settings/sections/SettingsModulesSection.qml"

qsw_assert_contains "$SHELL_QML" 'item.layoutEditor = moduleLayoutEditorWindow'
qsw_assert_contains "$SHELL_QML" 'item.layoutEditMode = shell.layoutEditMode'
qsw_assert_contains "$SHELL_QML" 'function onLayoutEditModeChanged()'
qsw_assert_contains "$SHELL_QML" 'notificationsModuleLoader.item.layoutEditMode = shell.layoutEditMode'
qsw_assert_contains "$NOTIFICATIONS" 'property bool layoutEditMode: false'
qsw_assert_contains "$NOTIFICATIONS" 'property var layoutEditor: null'
qsw_assert_contains "$NOTIFICATIONS" 'readonly property var notificationPopupScreen: notificationTargetScreen()' 'notification target screen is resolved outside the PanelWindow'
qsw_assert_contains "$NOTIFICATIONS" 'Settings.geometryForLayout("notifications")'
qsw_assert_section_contains "$NOTIFICATIONS" $'PanelWindow {\n        id: popupWindow' $'Item {\n            id: notificationContent' 'visible: ScreenTopology.surfacesReady' 'notification popup window remains mapped outside screen recovery and is withheld during topology changes'
qsw_assert_section_contains "$NOTIFICATIONS" $'PanelWindow {\n        id: popupWindow' $'Item {\n            id: notificationContent' 'screen: root.notificationPopupScreen' 'PanelWindow screen uses the root-owned target binding'
qsw_assert_section_contains "$NOTIFICATIONS" $'PanelWindow {\n        id: popupWindow' $'Item {\n            id: notificationContent' 'visible: ScreenTopology.surfacesReady && root.notificationPopupScreen !== null' 'PanelWindow visibility does not read its own screen property'
qsw_assert_section_not_contains "$NOTIFICATIONS" $'PanelWindow {\n        id: popupWindow' $'Item {\n            id: notificationContent' 'popupWindow.screen' 'PanelWindow visibility is independent of its own screen property'
qsw_assert_contains "$NOTIFICATIONS" 'root.layoutEditMode && root.visibleNotificationCount === 0'
qsw_assert_contains "$NOTIFICATIONS" 'visible: root.notificationSurfaceActive'
qsw_assert_contains "$NOTIFICATIONS" 'text: "Предварительный просмотр уведомления"'
qsw_assert_contains "$NOTIFICATIONS" 'Settings.beginGeometryDrag("notifications")'
qsw_assert_contains "$NOTIFICATIONS" 'root.layoutEditor.beginProxyDrag('
qsw_assert_contains "$NOTIFICATIONS" 'root.layoutEditor.updateProxyDrag(globalX, globalY, popupWindow.width, popupWindow.height)'
qsw_assert_contains "$NOTIFICATIONS" 'Settings.endGeometryDrag("notifications", root.screenStorageName(targetScreen), localX, localY)'
qsw_assert_contains "$NOTIFICATIONS" 'NotificationsGeometry.storedVerticalOffset('
qsw_assert_contains "$NOTIFICATIONS" 'Settings.cancelGeometryDrag("notifications")'
qsw_assert_contains "$NOTIFICATIONS" 'root.layoutEditor.endProxyDrag()'
qsw_assert_contains "$MODULES" 'notificationsGeometryValue(index)'
qsw_assert_contains "$MODULES" 'writeNotificationsGeometry(index, n)'
qsw_assert_contains "$GEOMETRY" 'function geometryForLayout(owner, moduleName)'
qsw_assert_contains "$GEOMETRY" 'monitors[moduleName] = String(monitorName)'
echo 'Notifications smart-edit wiring, empty-queue preview, absolute geometry and monitor selection: OK'
