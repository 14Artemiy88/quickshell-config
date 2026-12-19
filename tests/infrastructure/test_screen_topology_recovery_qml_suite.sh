#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/shared-ui/screen_topology.qml"
HELPER="$ROOT/js/utils/ScreenTopology.js"
SERVICE="$ROOT/services/ScreenTopology.qml"
CHECK="$ROOT/CHECK.sh"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" && -s "$SERVICE" ]] || {
    echo 'Screen-topology helper, singleton, QML suite, or runner is missing' >&2
    exit 1
}
[[ "$(grep -Fc 'Test.runCase(' "$SUITE" || true)" -eq 4 ]] || {
    echo 'Screen-topology QML suite must contain exactly four cases' >&2
    exit 1
}
grep -Fq 'Test.finish("screen-topology", 4)' "$SUITE" || {
    echo 'Screen-topology QML suite result marker is incorrect' >&2
    exit 1
}
qsw_assert_delimiter_balance "$SUITE" 'Screen-topology QML suite delimiters'
qsw_assert_contains "$ROOT/qmldir" 'singleton ScreenTopology 1.0 services/ScreenTopology.qml' 'shared screen topology singleton is registered'
qsw_assert_contains "$SERVICE" $'\nItem {\n    id: root' 'ScreenTopology singleton uses a default data property for its child Connections and Timer objects'
qsw_assert_not_contains "$SERVICE" 'QtObject {' 'ScreenTopology does not use QtObject as a parent for default-property children'
qsw_assert_contains "$SERVICE" 'function onScreensChanged()' 'connected-output changes start recovery'
qsw_assert_contains "$SERVICE" 'function onStateChanged()' 'application suspend/resume is observed'
qsw_assert_contains "$SERVICE" 'Qt.ApplicationSuspended' 'suspend state is detected'
qsw_assert_contains "$SERVICE" 'root.surfacesReady = false' 'layer surfaces are withheld during topology changes'
qsw_assert_contains "$SERVICE" 'root.lastSettledScreens = []' 'removed screen references are released when recovery begins'
qsw_assert_contains "$SERVICE" 'ScreenTopologyUtils.hasUsableScreens(Quickshell.screens)' 'rebind waits for usable current screens'
qsw_assert_contains "$SERVICE" 'interval: root.settleInterval' 'recovery is debounced before layer surfaces return'
qsw_assert_contains "$SERVICE" 'root.recoveryCooldown' 'repeat remaps are suppressed during the cooldown'
qsw_assert_contains "$SERVICE" 'maximumReadinessRetries: 40' 'late-resuming outputs receive bounded ten-second geometry retries'
qsw_assert_contains "$SERVICE" 'signature === root.lastSettledSignature' 'same geometry is part of duplicate-notification detection'
qsw_assert_contains "$SERVICE" 'ScreenTopologyUtils.sameScreenObjects(Quickshell.screens, root.lastSettledScreens)' 'replacement ShellScreen objects always trigger recovery'
qsw_assert_contains "$HELPER" 'function sameScreenObjects(left, right)' 'cooldown distinguishes unchanged objects from replacement screen references'
qsw_assert_contains "$HELPER" 'function containsScreen(screens, target)' 'stale ShellScreen refs are checked by identity'
qsw_assert_contains "$HELPER" 'function resolveScreen(screens, preferredName, fallbackName)' 'screen selection resolves only from live topology'
qsw_assert_contains "$HELPER" 'function topologySignature(screens)' 'topology identity can distinguish output changes from redundant notifications'

for file in \
    components/WidgetWindow.qml components/Dashboard.qml components/launcher/Launcher.qml \
    components/notifications/Notifications.qml components/osd/SystemOsd.qml components/PowerWindow.qml \
    components/LayoutEditorWindow.qml components/ModuleLayoutEditorWindow.qml components/LayoutEditorProxyWindow.qml; do
    qsw_assert_contains "$ROOT/$file" 'ScreenTopology.surfacesReady' "$file is hidden during screen recovery"
done
qsw_assert_contains "$ROOT/components/WidgetWindow.qml" 'ScreenTopology.resolveScreen' 'ordinary module windows resolve current screens'
qsw_assert_contains "$ROOT/components/BottomWidget.qml" 'ScreenTopology.resolveScreen' 'shared Bottom children resolve current screens'
for file in components/WidgetWindow.qml components/Dashboard.qml components/launcher/Launcher.qml components/notifications/Notifications.qml components/osd/SystemOsd.qml components/PowerWindow.qml; do
    qsw_assert_contains "$ROOT/$file" 'ScreenTopology.isCurrentScreen' "$file maps only to a current screen object"
done
for file in components/WidgetWindow.qml components/BottomWidget.qml; do
    qsw_assert_not_contains "$ROOT/$file" 'nearest || root.screen || Quickshell.screens[0]' "$file does not fall back to a potentially stale screen object"
done
# PanelWindow visibility must never inspect its own effective screen. Resolve
# the selected ShellScreen from configuration/topology in a separate property.
qsw_assert_contains "$ROOT/components/Dashboard.qml" 'readonly property var dashboardTargetScreen:' 'Dashboard has an independent target-screen value'
qsw_assert_contains "$ROOT/components/Dashboard.qml" 'ScreenTopology.isCurrentScreen(root.dashboardTargetScreen)' 'Dashboard visibility validates the independent target screen'
qsw_assert_not_contains "$ROOT/components/Dashboard.qml" 'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(root.screen)' 'Dashboard visibility never reads its own PanelWindow.screen'
qsw_assert_contains "$ROOT/components/launcher/Launcher.qml" 'readonly property var launcherTargetScreen:' 'Launcher has an independent target-screen value'
qsw_assert_contains "$ROOT/components/launcher/Launcher.qml" 'ScreenTopology.isCurrentScreen(root.launcherTargetScreen)' 'Launcher visibility validates the independent target screen'
qsw_assert_not_contains "$ROOT/components/launcher/Launcher.qml" 'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(root.screen)' 'Launcher visibility never reads its own PanelWindow.screen'
qsw_assert_contains "$ROOT/components/WidgetWindow.qml" 'readonly property var resolvedWindowScreen:' 'WidgetWindow has an independent target-screen value'
qsw_assert_not_contains "$ROOT/components/WidgetWindow.qml" 'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(root.screen)' 'WidgetWindow visibility never reads its own PanelWindow.screen'
qsw_assert_contains "$ROOT/components/osd/SystemOsd.qml" 'readonly property var resolvedOsdScreen:' 'System OSD has an independent target-screen value'
qsw_assert_not_contains "$ROOT/components/osd/SystemOsd.qml" 'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(root.screen)' 'System OSD visibility never reads its own PanelWindow.screen'
qsw_assert_contains "$ROOT/shell.qml" 'ScreenTopology.isCurrentScreen(settingsWindow.resolvedWindowScreen)' 'Settings visibility uses WidgetWindow resolved screen instead of its effective screen'
for file in components/Dashboard.qml components/launcher/Launcher.qml components/WidgetWindow.qml components/BottomWidget.qml; do
    qsw_assert_contains "$ROOT/$file" 'if (!ScreenTopology.surfacesReady)' "$file refuses point-based screen resolution during topology recovery"
done
for file in components/LayoutEditorWindow.qml components/ModuleLayoutEditorWindow.qml; do
    qsw_assert_contains "$ROOT/$file" 'ScreenTopology.isCurrentScreen(root.editScreen)' "$file validates its cached editor screen by identity"
    qsw_assert_contains "$ROOT/$file" 'root.endProxyDrag()' "$file cancels a drag when its target screen disappears"
done
qsw_assert_contains "$ROOT/components/LayoutEditorWindow.qml" 'function onTopologySettled(generation, reason)' 'Settings editor reacquires a current screen after recovery'
qsw_assert_contains "$ROOT/components/ModuleLayoutEditorWindow.qml" 'function onTopologySettled(generation, reason)' 'module editor reacquires a current screen after recovery'
for file in components/WidgetWindow.qml components/BottomWidget.qml components/Dashboard.qml components/launcher/Launcher.qml components/notifications/Notifications.qml components/LayoutEditorWindow.qml components/ModuleLayoutEditorWindow.qml; do
    qsw_assert_contains "$ROOT/$file" 'function onSurfacesReadyChanged()' "$file cancels or invalidates transient state when surfaces unmap"
done
qsw_assert_contains "$ROOT/components/Dashboard.qml" 'root.invalidateVisibilityGeometryCache()' 'Dashboard remeasures its screen geometry after recovery'
qsw_assert_contains "$ROOT/components/launcher/Launcher.qml" 'root.invalidateVisibilityGeometryCache()' 'Launcher remeasures its screen geometry after recovery'
qsw_assert_contains "$ROOT/shell.qml" 'readonly property var focusedOutputScreen: ScreenTopology.resolveScreen' 'timer-finished popup no longer retains a stale ShellScreen object'
qsw_assert_not_contains "$ROOT/shell.qml" 'shell.focusedOutputScreen =' 'focused output screen is not imperatively cached'
qsw_assert_contains "$ROOT/shell.qml" 'visible: ScreenTopology.surfacesReady' 'per-monitor Bottom surfaces remap only after recovery'

registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_screen_topology_recovery_qml_suite.sh"' "$CHECK" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Screen-topology QML suite must be registered exactly once' >&2
    exit 1
}
bash -n "$RUNNER"

if binary="$("$RUNNER" --resolve 2>&1)"; then
    printf 'Quickshell runtime available: %s\n' "$binary"
    "$RUNNER" "$SUITE"
else
    status=$?
    [[ "$status" -eq 77 ]] || {
        printf 'Unexpected QML runtime resolution failure (%s): %s\n' "$status" "$binary" >&2
        exit 1
    }
    printf 'SKIP: Screen-topology QML suite not executed: %s\n' "$binary"
fi
printf 'Screen-topology recovery suite: four current-screen identity/readiness cases and LayerShell integration guards registered: OK\n'
