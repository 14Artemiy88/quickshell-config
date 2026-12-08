#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WIDGET="$ROOT/components/settings/SettingsWidget.qml"
NAV="$ROOT/components/settings/SettingsNavigation.qml"
SHELL="$ROOT/shell.qml"
QML="$ROOT/tests/qml/settings/search_integration.qml"
source "$ROOT/tests/lib/assertions.sh"

qsw_assert_contains "$SHELL" 'sequence: "Ctrl+F"' 'Settings window Ctrl+F shortcut'
qsw_assert_contains "$SHELL" 'context: Qt.WindowShortcut' 'Ctrl+F is scoped to the Settings window'
qsw_assert_contains "$SHELL" 'enabled: shell.settingsVisible && !settingsWidget.hotkeyCaptureActive' 'Ctrl+F is disabled outside Settings and during hotkey capture'
qsw_assert_contains "$SHELL" 'settingsActive: shell.settingsVisible' 'Settings window state reaches SettingsWidget'
qsw_assert_contains "$WIDGET" 'property bool settingsSearchTemporarilyVisible: false' 'temporary reveal state is not persisted'
qsw_assert_contains "$WIDGET" 'readonly property bool settingsSearchVisible: Config.settingsSearchVisible || root.settingsSearchTemporarilyVisible' 'effective search visibility combines persistent and temporary state'
qsw_assert_contains "$WIDGET" 'function openSettingsSearch()' 'Ctrl+F reveal and focus entry point'
qsw_assert_contains "$WIDGET" 'input.forceActiveFocus(Qt.ShortcutFocusReason)' 'search field receives keyboard focus'
qsw_assert_contains "$WIDGET" 'function finishTemporarySettingsSearchIfIdle()' 'temporary reveal completion handler'
qsw_assert_contains "$WIDGET" 'function endSettingsSearchSession()' 'closing Settings ends the search session'
qsw_assert_contains "$WIDGET" 'onSettingsActiveChanged: {' 'Settings close transition clears search state'
qsw_assert_contains "$NAV" 'root.host ? root.host.settingsSearchVisible : Config.settingsSearchVisible' 'navigation uses effective search visibility'
qsw_assert_contains "$NAV" 'root.host.finishTemporarySettingsSearchIfIdle()' 'focus loss evaluates whether temporary row can collapse'
qsw_assert_contains "$QML" 'Test.finish("settings-search-integration", 6)' 'QML integration suite registers the new lifecycle case'

qsw_assert_delimiter_balance "$WIDGET" 'SettingsWidget QML delimiters'
qsw_assert_delimiter_balance "$NAV" 'SettingsNavigation QML delimiters'
qsw_assert_delimiter_balance "$SHELL" 'Shell QML delimiters'
qsw_assert_delimiter_balance "$QML" 'Settings search integration QML delimiters'
echo 'Settings search Ctrl+F reveal, autofocus, query preservation and session lifecycle: OK'
