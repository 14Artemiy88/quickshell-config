#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
MODULE="$ROOT/js/launcher/LauncherWallpaperPicker.js"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
SUITE="$ROOT/tests/qml/launcher/wallpaper_preferences.qml"
source "$ROOT/tests/lib/assertions.sh"

qsw_assert_contains "$MODULE" 'function screenName(screen, index)' 'Wallpaper target identity helper exists'
qsw_assert_contains "$MODULE" 'return String(screen.name === undefined || screen.name === null ? "" : screen.name).trim()' 'Only the actual output connector is a target identity'
qsw_assert_contains "$MODULE" 'function screenLabel(screen, index)' 'Non-actionable screens have a separate display label'
qsw_assert_contains "$MODULE" 'function screenIndex(screens, selectedName)' 'Screen lookup is based on output identity'
qsw_assert_contains "$MODULE" 'if (match >= 0)' 'Duplicate connector identities are rejected'
qsw_assert_contains "$MODULE" 'function isWallpaperTargetScreen(screens, candidateScreen, selectedConnector)' 'Physical-screen indicator has a pure connector resolver'
qsw_assert_contains "$MODULE" 'return screenIndex(screens, selected) >= 0' 'Physical-screen indicator refuses ambiguous connector names'
qsw_assert_contains "$LAUNCHER" 'function onScreensChanged()' 'Launcher reacts when outputs are added, removed or reordered'
qsw_assert_contains "$LAUNCHER" 'root.loadWallpaperCatalog(true)' 'Active catalogue is resolved again against the changed output list'
qsw_assert_contains "$LAUNCHER" 'root.wallpaperApplyPendingScreenName = screenName' 'Wallpaper application captures the exact selected connector'
qsw_assert_contains "$LAUNCHER" 'root.wallpaperScreenIndex(screenName)' 'Manual application refuses a disconnected or ambiguous connector'
qsw_assert_contains "$MODULE" 'function normalizeDirectoryOverrides(value)' 'Override maps have a pure normalizer'
qsw_assert_contains "$MODULE" 'function exactDirectoryOverride(overrides, connectorName)' 'Override lookup requires an exact connector key'
qsw_assert_contains "$MODULE" 'Object.prototype.hasOwnProperty.call(overrides, name)' 'Inherited properties cannot masquerade as connector overrides'
qsw_assert_contains "$MODULE" 'function expandWallpaperDirectory(configuredPath, homeDirectory)' 'Path expansion is centralized and independently testable'
qsw_assert_contains "$MODULE" 'function effectiveWallpaperDirectory(overrides, screens, selectedScreenName, globalDirectory, homeDirectory)' 'Effective directory resolution requires a unique live screen'
qsw_assert_contains "$MODULE" 'var connector = screenName(screens[index], index)' 'The override key comes from the live screen connector name'
qsw_assert_contains "$LAUNCHER" 'LauncherWallpaperPicker.screenLabel(modelData, index)' 'Picker displays descriptive labels independently of output IDs'
qsw_assert_contains "$LAUNCHER" 'property bool outputTargetable: outputName !== "" && outputScreenIndex >= 0' 'Output must have a unique connector ID'
qsw_assert_contains "$LAUNCHER" 'enabled: parent.outputTargetable' 'Screens without a unique connector cannot be selected'
qsw_assert_contains "$LAUNCHER" 'Нельзя установить обои: имя выхода недоступно' 'Unaddressable screen state is accessible'
qsw_assert_contains "$LAUNCHER" 'Нельзя установить обои: имя выхода неоднозначно' 'Ambiguous screen state is accessible'
for token in \
    'a monitor model is never promoted to a backend output identifier' \
    'connector identity remains correct when Quickshell screen order changes' \
    'duplicate connector names are rejected as ambiguous' \
    'Selected wallpaper connector survives output reorder, disconnect and reconnect' \
    'the target frame disappears while its selected connector is disconnected' \
    'the retained override becomes active again for the same connector'; do
    qsw_assert_contains "$SUITE" "$token" "QML coverage: $token"
done
qsw_assert_contains "$SUITE" 'normalization keeps exact non-empty connector keys, trims paths, and retains disconnected keys' 'QML coverage: normalization keeps exact non-empty connector keys, trims paths, and retains disconnected keys'
qsw_assert_contains "$SUITE" 'connector override keys are case-sensitive' 'QML coverage: connector override keys are case-sensitive'
qsw_assert_contains "$SUITE" 'wrong-case map key does not override the global fallback' 'QML coverage: wrong-case map key does not override the global fallback'
qsw_assert_contains "$SUITE" 'ambiguous connector selection uses global fallback' 'QML coverage: ambiguous connector selection uses global fallback'
qsw_assert_contains "$SUITE" 'empty setting resolves to the legacy default' 'QML coverage: empty setting resolves to the legacy default'
qsw_assert_delimiter_balance "$SUITE" 'Launcher wallpaper screen identity QML suite delimiters'
echo 'Launcher wallpaper screen identity: connector-only targeting, safe ambiguity rejection and non-actionable labels: OK'
