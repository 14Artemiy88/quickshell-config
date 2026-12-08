#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SEARCH_CONTROLLER="$ROOT/components/settings/SettingsSearchController.qml"
SETTINGS_WIDGET="$ROOT/components/settings/SettingsWidget.qml"
SHELL_QML="$ROOT/shell.qml"
MANAGER="$ROOT/components/hotkeys/HotkeyManager.qml"

# Search consumes Escape only when there is something to clear.
qsw_assert_contains "$SEARCH_CONTROLLER" $'            if (String(root.settingsSearchQuery || "").trim().length > 0) {\n                root.settingsSearchQuery = ""\n                root.settingsSearchActiveMatchId = ""\n                root.settingsSearchResults = []\n                root.applySettingsSearchHighlights()\n                if (root.searchInput)\n                    root.searchInput.text = ""\n                root.host.clearSettingsFocus()\n                event.accepted = true\n            }' \
    'Only non-empty search consumes Escape'

# The close shortcut belongs to the actual Settings window, not ShellRoot.
qsw_assert_contains "$SHELL_QML" 'sequence: hotkeyManager.sequenceFor("settings.close")' \
    'Settings window uses the configured close binding'
qsw_assert_contains "$SHELL_QML" 'context: Qt.WindowShortcut' \
    'Settings close shortcut is scoped to the Settings window'
qsw_assert_section_contains "$SHELL_QML" 'id: settingsWindow' 'LayoutEditorProxyWindow {' \
    'sequence: hotkeyManager.sequenceFor("settings.close")' \
    'Settings close shortcut is physically owned by settingsWindow'
qsw_assert_contains "$SHELL_QML" 'onActivated: hotkeyManager.activate("settings.close")' \
    'Window shortcut uses the shared hotkey dispatcher'
qsw_assert_contains "$SHELL_QML" 'enabled: hotkeyManager.sequenceFor("settings.close").length > 0' \
    'Close shortcut requires a configured binding'
qsw_assert_contains "$SHELL_QML" '&& hotkeyManager.inSettingsCloseContext()' \
    'Close shortcut respects search and hotkey-capture contexts'
qsw_assert_not_contains "$MANAGER" 'sequence: root.sequenceFor("settings.close")' \
    'No duplicate ShellRoot-level Settings close shortcut remains'
qsw_assert_contains "$MANAGER" 'case "settings.close":' \
    'Shared dispatcher still owns Settings close action'

# A visible mouse action makes closing independent from surface switching.
qsw_assert_contains "$SETTINGS_WIDGET" 'tooltip: "Закрыть настройки (Esc)"' \
    'Settings header exposes an accessible close action'
qsw_assert_contains "$SETTINGS_WIDGET" 'onClicked: root.closeRequested()' \
    'Close button emits the SettingsWidget close signal'
qsw_assert_contains "$SHELL_QML" 'onCloseRequested: {' \
    'Shell handles SettingsWidget close requests'
qsw_assert_contains "$SHELL_QML" 'shell.settingsVisible = false' \
    'Close requests hide the Settings surface'

echo 'Settings window close button and Escape routing: PASS'
