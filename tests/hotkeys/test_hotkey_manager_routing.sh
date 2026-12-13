#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"
REGISTRY="$ROOT/js/hotkeys/HotkeyRegistry.js"
HOTKEYS_SECTION="$ROOT/components/settings/sections/SettingsHotkeysSection.qml"
HOTKEY_ROWS="$ROOT/components/settings/sections/HotkeyActionRows.qml"
HOTKEY_EDITOR="$ROOT/components/settings/primitives/SettingsHotkeyEditor.qml"
SHELL_QML="$ROOT/shell.qml"
QMLDIR="$ROOT/qmldir"
SETTINGS_WIDGET="$ROOT/components/settings/SettingsWidget.qml"
DASHBOARD="$ROOT/components/Dashboard.qml"
PAGE_CONTENT="$ROOT/components/settings/SettingsPageContent.qml"
ids=(shell.toggleLauncher shell.openDashboard shell.openSettings shell.toggleDnd shell.togglePowerWindow powerWindow.close)
for index in {1..9} 0; do ids+=("launcher.tab.$index"); done
ids+=(launcher.showApps launcher.emoji.toggleFavorite launcher.nix.openAddCommand settings.exitMoveMode settings.search.next settings.search.previous dashboard.openNotificationHistory dashboard.backOrClose dashboard.toggleCardEditMode)
for id in "${ids[@]}"; do
    if [[ "$id" == "powerWindow.close" ]]; then
        qsw_assert_contains "$SHELL_QML" 'hotkeyManager.sequenceFor("powerWindow.close")' 'Power window close binding is supplied to its own window'
        qsw_assert_contains "$MANAGER" 'case "powerWindow.close":' 'Power window close dispatcher remains available'
        continue
    fi
    if [[ "$id" == "dashboard.backOrClose" ]]; then
        qsw_assert_contains "$SHELL_QML" 'hotkeyManager.sequenceFor("dashboard.backOrClose")' 'Dashboard close binding is supplied to the Dashboard window'
        qsw_assert_contains "$MANAGER" 'case "dashboard.backOrClose":' 'Dashboard back/close dispatcher remains centralized'
        qsw_assert_contains "$DASHBOARD" 'sequence: root.backOrCloseSequence' 'Dashboard window owns the local Escape sequence'
        qsw_assert_contains "$DASHBOARD" 'context: Qt.WindowShortcut' 'Dashboard Escape is scoped to its focused window'
        qsw_assert_contains "$DASHBOARD" 'onActivated: root.backOrCloseRequested()' 'Dashboard window forwards Escape to the central dispatcher'
        continue
    fi
    accessor=sequenceFor
    [[ "$id" == shell.* ]] && accessor=localSequenceFor
    qsw_assert_contains "$MANAGER" "root.$accessor(\"$id\")" "Shortcut binding accessor for $id"
    qsw_assert_contains "$MANAGER" "root.activate(\"$id\")" "Central dispatcher route for $id"
done
qsw_assert_contains "$MANAGER" 'case "settings.close":' 'Central dispatcher retains the Settings close action'
qsw_assert_contains "$REGISTRY" 'id: "dashboard.backOrClose", category: "Dashboard", label: "Назад или закрыть Dashboard", description: "Возвращает из истории или закрывает Dashboard.", defaultSequence: "Esc"' 'Dashboard back/close keeps Escape as its default binding'
qsw_assert_section_contains "$MANAGER" 'case "dashboard.backOrClose":' 'case "dashboard.toggleCardEditMode":' 'if (dashboardHost.historyViewActive) dashboardHost.historyViewActive = false' 'Escape returns from history to Dashboard before closing the overlay'
qsw_assert_section_contains "$MANAGER" 'case "dashboard.backOrClose":' 'case "dashboard.toggleCardEditMode":' 'shellHost.dashboardVisible = false' 'Escape closes Dashboard when history is not active'
qsw_assert_section_contains "$MANAGER" 'function inSettingsContext()' 'function inSettingsCloseContext()' '!shellHost.dashboardVisible' 'Settings shortcuts yield while Dashboard is the active overlay'
qsw_assert_section_not_contains "$MANAGER" 'function inDashboardContext()' 'function inLauncherContext()' 'shellHost.settingsVisible' 'Dashboard owns keyboard input while Settings remains mounted underneath'
qsw_assert_contains "$SHELL_QML" 'hotkeyManager.sequenceFor("settings.close")' 'Settings window owns the close shortcut binding'
qsw_assert_contains "$MANAGER" 'function localSequenceFor(actionId)' 'Local shortcut sequence helper'
qsw_assert_contains "$MANAGER" 'HotkeyRegistry.isModifierOnlySequence(sequence) ? "" : sequence' 'Modifier-only chords stay out of QML shortcuts'
qsw_assert_contains "$SHELL_QML" 'HotkeyManager {' 'Manager is mounted by shell'
qsw_assert_contains "$SHELL_QML" 'settingsHost: settingsWidget' 'Settings host wiring'
qsw_assert_contains "$SHELL_QML" 'dashboardHost: dashboardPanel' 'Dashboard host wiring'
qsw_assert_contains "$SHELL_QML" 'launcherHost: launcherLoader.status === Loader.Ready ? launcherLoader.item : null' 'Launcher host wiring'
for fragment in 'function showSettings()' 'function showDashboard()' 'function showLauncherMode(modeName)' 'hideLauncherSurface()' 'settingsVisible = false' 'dashboardVisible = false'; do
    qsw_assert_contains "$SHELL_QML" "$fragment" "Surface switching: $fragment"
done
grep -Eq '^import "\.\./\.\."$' "$MANAGER" || { echo 'HotkeyManager root module import missing' >&2; exit 1; }
grep -Eq '^import "\.\./\.\./\.\."$' "$HOTKEYS_SECTION" || { echo 'SettingsHotkeysSection root module import missing' >&2; exit 1; }
grep -Eq '^singleton Config [0-9]+\.[0-9]+ Config\.qml$' "$QMLDIR" || { echo 'Config singleton export missing' >&2; exit 1; }
if grep -Eq '^[[:space:]]*Shortcut[[:space:]]*\{' "$SETTINGS_WIDGET"; then echo 'SettingsWidget contains duplicate shortcuts' >&2; exit 1; fi
qsw_assert_count "$DASHBOARD" 'sequence: root.backOrCloseSequence' 1 'Dashboard owns exactly one window-scoped back/close shortcut'
for fragment in \
  '!shellHost.settingsMoveMode && !shellHost.layoutEditMode' \
  'shellHost.showDashboard()' 'shellHost.showSettings()' 'shellHost.togglePowerWindow()' \
  'function inLauncherContext()' 'launcherHost.visible' \
  'function activateLauncherTab(index)' 'launcherHost.displayedModeTabs' \
  'KdeSignalParser.consumeLine' 'activateKdeAction(result.actionId)' \
  'case "shell.toggleDnd"' 'Config.notificationsDoNotDisturb = !Config.notificationsDoNotDisturb' 'Settings.save()' \
  'case "shell.togglePowerWindow"' 'case "powerWindow.close"' 'function inPowerWindowContext()' \
  '!(settingsHost && settingsHost.hotkeyCaptureActive)' \
  'function inSettingsCloseContext()' 'String(settingsHost.settingsSearchQuery || "").trim().length === 0' \
  '!shellHost.dashboardVisible && !shellHost.powerWindowVisible' \
  'Settings stays mounted underneath Dashboard' 'Do not treat that retained' \
  'dashboardHost.historyClearConfirmationPending' 'dashboardHost.historyGroupDeleteConfirmationPending' 'dashboardHost.keyboardReorderCardId' \
  'case "dashboard.openNotificationHistory"' 'dashboardHost.historyRequested()' \
  'case "dashboard.toggleCardEditMode"' 'dashboardHost.toggleDashboardCardEditMode()' \
  'dashboardHost.historyViewActive' 'Settings.notifications' \
  'dashboardHost.historyViewActive = false' 'shellHost.dashboardVisible = false'; do
    qsw_assert_contains "$MANAGER" "$fragment" "Hotkey routing: $fragment"
done
qsw_assert_contains "$HOTKEYS_SECTION" 'function toggleRecording(actionId)' 'Hotkey recording toggle'
qsw_assert_contains "$HOTKEYS_SECTION" 'Запись сочетания отменена.' 'Recording cancellation text'
qsw_assert_contains "$HOTKEY_ROWS" 'delegate: SettingsHotkeyEditor {' 'Hotkey list delegates to shared primitive'
qsw_assert_contains "$HOTKEY_EDITOR" 'root.assignRequested(root.actionId)' 'Shared hotkey editor emits recording request'
qsw_assert_contains "$HOTKEY_ROWS" 'root.controller.toggleRecording(actionId)' 'Hotkey list adapter routes recording request'
qsw_assert_contains "$PAGE_CONTENT" 'hotkeysSectionSettingsSection.recordingActionId.length > 0' 'Recording state from hotkey section'
qsw_assert_contains "$SETTINGS_WIDGET" 'settingsPageContent.hotkeyCaptureActive' 'Capture state exposed by SettingsWidget'
echo 'central hotkey manager routing, focus contexts and legacy removal: PASS'
