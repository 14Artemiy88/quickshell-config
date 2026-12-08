#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
SHELL_QML="$ROOT/shell.qml"; LAUNCHER="$ROOT/components/launcher/Launcher.qml"
for token in 'active: false' 'asynchronous: true' 'source: "components/launcher/Launcher.qml"'; do qsw_assert_section_contains "$SHELL_QML" 'id: launcherLoader' 'onLoaded:' "$token"; done
for token in 'interval: 1800' 'repeat: false' 'Settings.loaded && Config.launcherEnabled && launcherLoader.status === Loader.Null' 'launcherLoader.active = true'; do qsw_assert_section_contains "$SHELL_QML" 'id: launcherWarmupTimer' $'Loader {\n        id: launcherLoader' "$token"; done
qsw_assert_section_before "$SHELL_QML" 'id: launcherWarmupTimer' $'Loader {\n        id: launcherLoader' 'Settings.loaded && Config.launcherEnabled' 'launcherLoader.active = true'
qsw_assert_contains "$LAUNCHER" 'property bool launcherInitialized: false'
INIT='function initializeLauncher()'; END='function beginLayoutEdit()'
for token in 'loadRunHistoryFromDisk()' 'loadCalculatorHistoryFromDisk()' 'loadEmojiPickerDataFromDisk()' 'loadWallpaperPickerDataFromDisk()' 'appModel.refreshUsageHistory()' 'root.resetSelection()' 'if (root.launcherInitialized) return false' 'root.launcherInitialized = true'; do qsw_assert_section_contains "$LAUNCHER" "$INIT" "$END" "$token"; done
qsw_assert_section_contains "$LAUNCHER" 'function beginLayoutEdit()' 'function cancelLayoutDrag()' 'root.initializeLauncher()'
qsw_assert_section_contains "$LAUNCHER" 'function showLauncher()' 'function hideLauncher()' 'root.presentLauncher(root.configuredDefaultMode())'
qsw_assert_section_contains "$LAUNCHER" 'function openMode(modeName)' 'function setMode(newMode)' 'root.presentLauncher(requestedMode)'
qsw_assert_not_contains "$LAUNCHER" $'Component.onCompleted: {\n        loadRunHistoryFromDisk()'
echo 'launcher async warm-up: OK'
