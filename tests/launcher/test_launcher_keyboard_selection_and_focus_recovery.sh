#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
qsw_assert_contains "$LAUNCHER" 'readonly property var selectedDelegate: GridView.view ? GridView.view.currentItem' 'launcher selection frame chooses visible delegates'
qsw_assert_contains "$LAUNCHER" 'ListView.view ? ListView.view.currentItem : null)' 'launcher selection frame supports ListView delegates'
for prop in x y width height; do qsw_assert_contains "$LAUNCHER" "Behavior on $prop {" "selection-frame $prop must animate"; done
qsw_assert_count "$LAUNCHER" 'highlightFollowsCurrentItem: false' 10 'launcher highlights disable built-in geometry following'
qsw_assert_count "$LAUNCHER" 'highlight: launcherSelectionHighlight' 10 'all ten list/grid views share the animated selection frame'
qsw_assert_not_contains "$LAUNCHER" 'highlightMoveDuration:' 'built-in highlight move duration is not used'
qsw_assert_not_contains "$LAUNCHER" 'highlightResizeDuration:' 'built-in highlight resize duration is not used'
for fn in moveSelectionDown moveSelectionUp; do qsw_assert_function_contains "$LAUNCHER" "$fn" 'positionViewAtIndex' "$fn keeps selected items visible while the frame animates"; done
qsw_assert_not_contains "$LAUNCHER" 'onActiveChanged:' 'PanelWindow active signal is not used'
if grep -Eq 'root\.active([^[:alnum:]_]|$)' "$LAUNCHER"; then echo 'Launcher must not read Window.active' >&2; exit 1; fi
for token in 'function launcherKeyboardFocusIsActive()' 'return launcherBox.activeFocus' 'return searchField.activeFocus' 'function handleLauncherKeyboardFocusChanged()' 'root.launcherScreenMigrationFocusPending' 'launcherFocusLossTimer.restart()' 'interval: 100' 'root.launcherOpen && !root.launcherKeyboardFocusIsActive()' 'function restoreLauncherKeyboardFocus()' 'launcherBox.forceActiveFocus()' 'searchField.forceActiveFocus()' 'Qt.callLater(root.restoreLauncherKeyboardFocus)' 'Keys.onPressed: function(event)' 'function moveSelectionDown()' 'function moveSelectionUp()'; do qsw_assert_contains "$LAUNCHER" "$token" "launcher focus recovery: $token"; done
qsw_assert_count "$LAUNCHER" 'onActiveFocusChanged: root.handleLauncherKeyboardFocusChanged()' 2 'only search field and power-mode keyboard target report focus changes'
qsw_assert_section_contains "$LAUNCHER" 'id: launcherFocusLossTimer' 'color: theme.transparent' 'root.hideLauncher()' 'focus loss timer defers closure until focus handoff settles'
qsw_assert_function_contains "$LAUNCHER" hideLauncher 'launcherFocusLossTimer.stop()' 'hideLauncher stops the pending focus-loss timer'
qsw_assert_function_contains "$LAUNCHER" hideLauncher 'root.launcherSessionHadFocus = false' 'hideLauncher clears session focus state'
qsw_assert_contains "$LAUNCHER" 'root.launcherScreenMigrationFocusPending = false' 'closing the Launcher invalidates deferred monitor focus restoration'
qsw_assert_contains "$LAUNCHER" 'LauncherScreen.shouldRestoreFocusAfterMigration(' 'Screen migration restores only an established focus session'
qsw_assert_contains "$LAUNCHER" 'launcherFocusLossTimer.stop()' 'Screen migration stops a focus-loss timer caused by the surface handoff'
qsw_assert_contains "$LAUNCHER" 'root.restoreLauncherKeyboardFocus()' 'focus is restored after the new output geometry settles'
echo 'Launcher keyboard selection animation and focus recovery wiring: OK'