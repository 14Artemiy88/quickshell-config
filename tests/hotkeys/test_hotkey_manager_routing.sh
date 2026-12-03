#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"
HOTKEYS_SECTION="$ROOT/components/settings/sections/SettingsHotkeysSection.qml"
HOTKEY_ROWS="$ROOT/components/settings/sections/HotkeyActionRows.qml"
SHELL_QML="$ROOT/shell.qml"
QMLDIR="$ROOT/qmldir"
SETTINGS_WIDGET="$ROOT/components/settings/SettingsWidget.qml"
DASHBOARD="$ROOT/components/Dashboard.qml"
PAGE_CONTENT="$ROOT/components/settings/SettingsPageContent.qml"
ids=(shell.toggleLauncher shell.openDashboard shell.openSettings shell.toggleDnd)
for index in {1..9} 0; do ids+=("launcher.tab.$index"); done
ids+=(launcher.showApps launcher.emoji.toggleFavorite launcher.nix.openAddCommand settings.exitMoveMode settings.close settings.search.next settings.search.previous dashboard.openNotificationHistory dashboard.backOrClose dashboard.toggleCardEditMode)
for id in "${ids[@]}"; do
    accessor=sequenceFor
    [[ "$id" == shell.* ]] && accessor=localSequenceFor
    qsw_assert_contains "$MANAGER" "root.$accessor(\"$id\")" "Shortcut binding accessor for $id"
    qsw_assert_contains "$MANAGER" "root.activate(\"$id\")" "Central dispatcher route for $id"
done
qsw_assert_contains "$MANAGER" 'function localSequenceFor(actionId)' 'Local shortcut sequence helper'
qsw_assert_contains "$MANAGER" 'HotkeyRegistry.isModifierOnlySequence(sequence) ? "" : sequence' 'Modifier-only chords stay out of QML shortcuts'
qsw_assert_contains "$SHELL_QML" 'HotkeyManager {' 'Manager is mounted by shell'
qsw_assert_contains "$SHELL_QML" 'settingsHost: settingsWidget' 'Settings host wiring'
qsw_assert_contains "$SHELL_QML" 'dashboardHost: dashboardPanel' 'Dashboard host wiring'
qsw_assert_contains "$SHELL_QML" 'launcherHost: launcherLoader.status === Loader.Ready ? launcherLoader.item : null' 'Launcher host wiring'
grep -Eq '^import "\.\./\.\."$' "$MANAGER" || { echo 'HotkeyManager root module import missing' >&2; exit 1; }
grep -Eq '^import "\.\./\.\./\.\."$' "$HOTKEYS_SECTION" || { echo 'SettingsHotkeysSection root module import missing' >&2; exit 1; }
grep -Eq '^singleton Config [0-9]+\.[0-9]+ Config\.qml$' "$QMLDIR" || { echo 'Config singleton export missing' >&2; exit 1; }
if grep -Eq '^[[:space:]]*Shortcut[[:space:]]*\{' "$SETTINGS_WIDGET"; then echo 'SettingsWidget contains duplicate shortcuts' >&2; exit 1; fi
if grep -Eq '^[[:space:]]*Shortcut[[:space:]]*\{' "$DASHBOARD"; then echo 'Dashboard contains duplicate shortcuts' >&2; exit 1; fi
for fragment in \
  '!shellHost.settingsVisible && !shellHost.settingsMoveMode' \
  'function inLauncherContext()' 'launcherHost.visible' \
  'function activateLauncherTab(index)' 'launcherHost.displayedModeTabs' \
  'KdeSignalParser.consumeLine' 'activateKdeAction(result.actionId)' \
  'case "shell.toggleDnd"' 'Config.notificationsDoNotDisturb = !Config.notificationsDoNotDisturb' 'Settings.save()' \
  '!(settingsHost && settingsHost.hotkeyCaptureActive)' \
  'function inSettingsCloseContext()' 'String(settingsHost.settingsSearchQuery || "").trim().length === 0' \
  'dashboardHost.historyClearConfirmationPending' 'dashboardHost.historyGroupDeleteConfirmationPending' 'dashboardHost.keyboardReorderCardId' \
  'case "dashboard.openNotificationHistory"' 'dashboardHost.historyRequested()' \
  'case "dashboard.toggleCardEditMode"' 'dashboardHost.toggleDashboardCardEditMode()' \
  'dashboardHost.historyViewActive' 'Settings.notifications' \
  'dashboardHost.historyViewActive = false' 'shellHost.dashboardVisible = false'; do
    qsw_assert_contains "$MANAGER" "$fragment" "Hotkey routing: $fragment"
done
qsw_assert_contains "$HOTKEYS_SECTION" 'function toggleRecording(actionId)' 'Hotkey recording toggle'
qsw_assert_contains "$HOTKEYS_SECTION" 'Запись сочетания отменена.' 'Recording cancellation text'
qsw_assert_contains "$HOTKEY_ROWS" 'root.controller.toggleRecording(modelData.id)' 'Shared hotkey row recording action'
qsw_assert_contains "$PAGE_CONTENT" 'hotkeysSectionSettingsSection.recordingActionId.length > 0' 'Recording state from hotkey section'
qsw_assert_contains "$SETTINGS_WIDGET" 'settingsPageContent.hotkeyCaptureActive' 'Capture state exposed by SettingsWidget'
echo 'central hotkey manager routing, focus contexts and legacy removal: PASS'
