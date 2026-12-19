#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
MODULE="$ROOT/js/launcher/LauncherScreen.js"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"
SUITE="$ROOT/tests/qml/launcher/screen_resolution.qml"
source "$ROOT/tests/lib/assertions.sh"

qsw_assert_contains "$LAUNCHER" 'import "../../js/launcher/LauncherScreen.js" as LauncherScreen' 'Launcher imports shared monitor resolver'
qsw_assert_contains "$LAUNCHER" 'LauncherScreen.resolveScreen(Quickshell.screens, preferred, fallback)' 'Configured module monitor and global fallback are resolved independently'
qsw_assert_contains "$LAUNCHER" 'LauncherScreen.storageName(screen, Quickshell.screens)' 'Geometry drag persists only an unambiguous monitor identity'
qsw_assert_contains "$LAUNCHER" 'LauncherScreen.screenForGlobalPoint(' 'Geometry drag uses filtered live screen geometry'
qsw_assert_contains "$LAUNCHER" 'function handleLauncherSurfaceGeometryChanged()' 'Selected-screen geometry changes have one lifecycle handler'
qsw_assert_contains "$LAUNCHER" 'onWidthChanged: root.handleLauncherSurfaceGeometryChanged()' 'Resolution changes invalidate the drag surface'
qsw_assert_contains "$LAUNCHER" 'root.handleLauncherScreenChanged()' 'A live output migration gets dedicated focus and transition handling'
qsw_assert_contains "$LAUNCHER" 'migrationGeneration !== root.launcherScreenMigrationGeneration' 'A newer monitor migration invalidates an older deferred completion'
qsw_assert_contains "$LAUNCHER" 'root.visibilityAnimationReady = true' 'Focus recovery waits for settled output geometry'
qsw_assert_contains "$LAUNCHER" 'root.restoreLauncherKeyboardFocus()' 'The active tab target receives focus after migration geometry settles'
qsw_assert_contains "$MODULE" 'function shouldRestoreFocusAfterMigration(hasKeyboardFocus, sessionHadFocus, focusLossPending)' 'Focus restoration distinguishes migration from an already pending user focus loss'
qsw_assert_contains "$LAUNCHER" 'if (root.layoutDragging)' 'Screen changes cancel an in-flight drag'
qsw_assert_contains "$LAUNCHER" 'root.cancelLayoutDrag()' 'Screen removal clears the drag proxy and transient geometry'
qsw_assert_contains "$LAUNCHER" 'if (!targetMonitorName)' 'Ambiguous monitor targets cannot commit persisted geometry'
qsw_assert_contains "$MODULE" 'function uniqueMatch(screens, wanted, propertyName)' 'Monitor lookup rejects non-unique identities'
qsw_assert_contains "$MODULE" 'function resolveScreen(screens, preferredName, fallbackName)' 'Monitor resolver supports saved and default outputs'
qsw_assert_contains "$MODULE" 'function screenForGlobalPoint(screens, globalX, globalY, fallbackScreen)' 'Cross-monitor drag uses current screen geometry'
for token in 'screen enumeration reordering does not change the selected connector' 'ambiguous legacy model is rejected' 'disconnected saved output falls back' 'zero-sized hotplug transition screens are excluded' 'fallback selection skips a transient zero-sized screen' 'removed fallback screens are not returned' 'monitor without a unique connector or model is not persisted' 'model fallback is rejected when it collides with another connector name' 'drag selection cancels when every output has transient invalid geometry' 'active keyboard focus is restored after the Launcher changes output' 'a focus-loss close already pending before migration is not cancelled' 'screen migration does not invent a keyboard-focus session'; do
    qsw_assert_contains "$SUITE" "$token" "QML coverage: $token"
done
qsw_assert_delimiter_balance "$SUITE" 'Launcher screen resolution QML suite delimiters'
echo 'Launcher screen resolution: unique connector matching, legacy fallback and hotplug-safe drag targeting: OK'
