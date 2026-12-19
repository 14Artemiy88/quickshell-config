#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
RUNNER="$ROOT/tests/lib/run_quickshell_qml_test.sh"
SUITE="$ROOT/tests/qml/launcher/screen_resolution.qml"
HELPER="$ROOT/js/launcher/LauncherScreen.js"
LAUNCHER="$ROOT/components/launcher/Launcher.qml"

[[ -x "$RUNNER" && -s "$SUITE" && -s "$HELPER" ]] || {
    echo 'Launcher screen resolution QML suite, runner, or production helper is missing' >&2
    exit 1
}
[[ "$(grep -Fc 'Test.runCase(' "$SUITE" || true)" -eq 1 ]] || {
    echo 'Launcher screen resolution QML suite must contain exactly one case' >&2
    exit 1
}
grep -Fq 'Test.finish("launcher-screen-resolution", 1)' "$SUITE" || {
    echo 'Launcher screen resolution QML suite result marker is incorrect' >&2
    exit 1
}
qsw_assert_contains "$LAUNCHER" 'readonly property var launcherTargetScreen: ScreenTopology.surfacesReady' 'Launcher resolves its target screen independently before binding PanelWindow.screen'
qsw_assert_contains "$LAUNCHER" 'screen: root.launcherTargetScreen' 'PanelWindow receives the independent resolved target screen'
qsw_assert_not_contains "$LAUNCHER" 'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(root.screen)' 'Launcher visibility does not read its own effective PanelWindow.screen'
qsw_assert_contains "$LAUNCHER" 'onScreenChanged: {' 'PanelWindow reacts to a changed selected output'
qsw_assert_contains "$LAUNCHER" 'root.handleLauncherSurfaceGeometryChanged()' 'Output migration invalidates cached panel geometry'
qsw_assert_contains "$LAUNCHER" 'root.handleLauncherScreenChanged()' 'Output migration restores focus without replaying entrance motion'
qsw_assert_delimiter_balance "$SUITE" 'Launcher screen resolution QML suite delimiters'
registered="$(grep -Fxc 'run_test "$ROOT/tests/infrastructure/test_launcher_screen_resolution_qml_suite.sh"' "$ROOT/CHECK.sh" || true)"
[[ "$registered" -eq 1 ]] || {
    echo 'Launcher screen resolution QML suite must be registered exactly once' >&2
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
    printf 'SKIP: Launcher screen resolution QML suite not executed: %s\n' "$binary"
fi
printf 'Launcher screen resolution QML suite: hotplug-safe screen matching, drag targeting, and migration focus coverage registered: OK\n'
