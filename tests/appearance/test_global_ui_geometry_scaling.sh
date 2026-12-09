#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
CONFIG="$ROOT/Config.qml"; DEFAULTS="$ROOT/js/settings/SettingsDefaults.js"; PERSISTENCE="$ROOT/js/settings/SettingsPersistence.js"; RESETS="$ROOT/js/settings/SettingsResets.js"
HOST="$ROOT/components/WidgetWindow.qml"; DASHBOARD="$ROOT/components/Dashboard.qml"; LAUNCHER="$ROOT/components/launcher/Launcher.qml"; OSD="$ROOT/components/osd/SystemOsd.qml"; NOTIFICATIONS="$ROOT/components/notifications/Notifications.qml"; TIMER_OPTIONS="$ROOT/components/TimerOptions.qml"; SHELL_SCRIPT="$ROOT/shell.qml"; GENERAL="$ROOT/components/settings/sections/SettingsInterfaceSection.qml"; SETTINGS_WINDOW="$ROOT/components/settings/sections/SettingsWindowSection.qml"; SETTINGS_COMBO="$ROOT/components/settings/primitives/SettingsComboBox.qml"; MODULE_EDITOR="$ROOT/components/ModuleLayoutEditorWindow.qml"; PROXY="$ROOT/components/LayoutEditorProxyWindow.qml"; LAYOUT_EDITOR="$ROOT/components/LayoutEditorWindow.qml"
for key in uiScale settingsUiScale; do
    qsw_assert_contains "$CONFIG" "property int $key: SettingsDefaults.value(\"$key\")" "$key reads centralized 100% default"
    qsw_assert_contains "$DEFAULTS" "$key: 100" "$key profile default"
    qsw_assert_contains "$PERSISTENCE" "$key: config.$key" "$key persistence"
    qsw_assert_contains "$RESETS" "\"$key\"" "$key reset scope"
done
qsw_assert_section_contains "$CONFIG" 'function moduleUiScale()' 'function settingsUiScaleFactor()' 'Math.max(75, Math.min(150, value)) / 100' 'Module UI scale clamping'
qsw_assert_window_contains "$CONFIG" 'function settingsUiScaleFactor()' 220 'Math.max(75, Math.min(150, value)) / 100' 'Settings UI scale clamping'
qsw_assert_contains "$HOST" 'implicitWidth: Math.max(1, root.visualContentWidth + root.visibilityOverscanPhysicalX * 2)' 'Window physical surface width'
qsw_assert_contains "$HOST" 'implicitHeight: Math.max(1, root.visualContentHeight + root.visibilityOverscanPhysicalY * 2)' 'Window physical surface height'
qsw_assert_contains "$HOST" 'x: root.visibilityOverscanPhysicalX' 'Window content x overscan'
qsw_assert_contains "$HOST" 'y: root.visibilityOverscanPhysicalY' 'Window content y overscan'
qsw_assert_contains "$HOST" 'width: root.contentWidth' 'Window logical content width'
qsw_assert_contains "$HOST" 'height: root.contentHeight' 'Window logical content height'
qsw_assert_contains "$HOST" 'scale: root.surfaceScale' 'Window surface scale'
qsw_assert_contains "$HOST" 'transformOrigin: Item.TopLeft' 'Window surface transform origin'
qsw_assert_contains "$HOST" 'root.moduleName === "settings"' 'Settings window scale branch'
qsw_assert_contains "$HOST" 'Config.settingsUiScaleFactor()' 'Independent Settings UI scale'
qsw_assert_contains "$DASHBOARD" 'scale: root.drawerUiScale' 'Dashboard drawer scale'
qsw_assert_contains "$DASHBOARD" 'transformOrigin: Item.TopLeft' 'Dashboard drawer transform origin'
qsw_assert_contains "$DASHBOARD" 'drawer.width * root.drawerUiScale' 'Dashboard visual drawer width'
qsw_assert_contains "$DASHBOARD" 'Number(mouse.x) * root.drawerUiScale' 'Dashboard scaled pointer delta'
qsw_assert_contains "$DASHBOARD" 'Math.round(7 * root.drawerUiScale)' 'Dashboard scaled label margin'
qsw_assert_contains "$DASHBOARD" 'Math.round(16 * root.drawerUiScale)' 'Dashboard scaled label width'
qsw_assert_contains "$DASHBOARD" 'width: Math.min(300 * root.drawerUiScale, dashboardHistoryContent.width * root.drawerUiScale)' 'Dashboard history popup width'
qsw_assert_contains "$DASHBOARD" 'height: Math.min(330 * root.drawerUiScale' 'Dashboard history popup height'
qsw_assert_contains "$SETTINGS_COMBO" 'readonly property real popupUiScale: Config.settingsUiScaleFactor()' 'Settings ComboBox popup scale'
qsw_assert_contains "$SETTINGS_COMBO" 'width: parent.width * root.popupUiScale' 'Settings popup width scale'
qsw_assert_contains "$SETTINGS_COMBO" 'height: Math.round(30 * root.popupUiScale)' 'Settings popup row height scale'
qsw_assert_contains "$SETTINGS_COMBO" 'Math.round(Config.settingsUiSize(11) * root.popupUiScale)' 'Settings popup font scale'
qsw_assert_contains "$HOST" 'Math.round((Config.frameBorderWidth + 1) * root.surfaceScale)' 'Window editor border scaling'
qsw_assert_contains "$HOST" 'Math.round(5 * root.surfaceScale)' 'Window editor label scaling'
qsw_assert_contains "$MODULE_EDITOR" 'Config.moduleUiScale()' 'Module editor scale'
qsw_assert_contains "$PROXY" 'Config.moduleUiScale()' 'Layout editor proxy module scale'
qsw_assert_contains "$LAYOUT_EDITOR" 'Config.settingsUiScaleFactor()' 'Settings layout editor scale'
qsw_assert_contains "$LAUNCHER" 'scale: root.launcherEffectiveUiScale' 'Launcher fit scale is independent of visibility animation'
qsw_assert_contains "$LAUNCHER" 'Number(mouse.x) * root.layoutDragScale' 'Launcher scaled drag delta'
qsw_assert_contains "$OSD" 'Config.moduleUiScale()' 'OSD module scale'
qsw_assert_contains "$SHELL_SCRIPT" 'id: timerOptionsScaleHost' 'Timer options scale host'
qsw_assert_contains "$SHELL_SCRIPT" 'id: timerOptionsPopup' 'Timer options popup surface'
qsw_assert_contains "$SHELL_SCRIPT" 'scale: Config.moduleUiScale()' 'Timer popup module scale'
qsw_assert_contains "$SHELL_SCRIPT" 'transformOrigin: Item.Center' 'Finished timer popup centered scale'
qsw_assert_contains "$NOTIFICATIONS" 'notificationCardBaseWidth' 'Notification card base width'
qsw_assert_contains "$NOTIFICATIONS" '* notificationUiScale' 'Notification card UI scale'
qsw_assert_contains "$NOTIFICATIONS" 'Math.round(Number(Config.notificationsCardSpacing) * notificationUiScale)' 'Notification spacing scale'
qsw_assert_contains "$NOTIFICATIONS" 'Math.round(Config.scaledCornerRadius(Config.frameRadius) * notificationUiScale)' 'Notification radius scale'
qsw_assert_contains "$NOTIFICATIONS" 'Config.cardBordersEnabled' 'Notification border preference'
qsw_assert_contains "$NOTIFICATIONS" 'Math.round(Config.frameBorderWidth * notificationUiScale)' 'Notification border scale'
qsw_assert_contains "$NOTIFICATIONS" 'notificationScrollbarWidth' 'Notification scrollbar width'
qsw_assert_contains "$NOTIFICATIONS" 'notificationTimeoutIndicatorHeight' 'Notification timeout indicator height'
qsw_assert_contains "$NOTIFICATIONS" 'Math.round(24 * root.notificationUiScale)' 'Notification close affordance scale'
qsw_assert_contains "$SHELL_SCRIPT" 'Settings.geometry.mopidy[2] * Config.moduleUiScale()' 'Mopidy hover strip scale'
qsw_assert_contains "$GENERAL" 'targetProperty: "uiScale"' 'Module scale setting'
qsw_assert_contains "$GENERAL" 'targetProperty: "fontScale"' 'Module font scale setting'
qsw_assert_contains "$SETTINGS_WINDOW" 'targetProperty: "settingsUiScale"' 'Settings UI scale setting'
qsw_assert_contains "$SETTINGS_WINDOW" 'targetProperty: "settingsFontScale"' 'Settings font scale setting'
echo 'UI geometry scaling: module windows, Dashboard, Launcher, OSD and notifications; independent Settings scale: OK'
