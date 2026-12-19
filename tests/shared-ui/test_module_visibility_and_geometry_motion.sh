#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
BOTTOM="$ROOT/components/BottomWidget.qml"
WINDOW="$ROOT/components/WidgetWindow.qml"
SHELL_QML="$ROOT/shell.qml"

for host in "$BOTTOM" "$WINDOW"; do
    for token in \
        'property bool moduleEnabled: true' \
        'property bool moduleMotionReady: false' \
        'property real moduleVisibilityProgress: 1' \
        'property real animatedContentWidth:' \
        'property real animatedContentHeight:' \
        'Behavior on animatedContentWidth' \
        'Behavior on animatedContentHeight' \
        'Behavior on moduleVisibilityProgress' \
        'duration: Config.animationDuration(180, "appearance")' \
        'duration: Config.animationDuration(190, "size")' \
        'contentHost.enabled = false' \
        'contentHost.visible = false' \
        'opacity: root.moduleVisibilityProgress' \
        'scale: root.moduleAppearanceScale' \
        'readonly property string presentationMode: contentHost.presentationMode' \
        'readonly property real widthBudget: contentHost.widthBudget' \
        'readonly property bool active: contentHost.active'; do
        qsw_assert_contains "$host" "$token" "module motion host contract: $token"
    done
    qsw_assert_delimiter_balance "$host" "balanced QML delimiters: ${host#$ROOT/}"
done

# Every ordinary module is kept mounted and activated through moduleEnabled,
# while the Settings window remains a permanently visible dedicated surface.
modules=(time cpu cpuGraph topAppsCpu topAppsRam networkStat weatherNow weatherHourly weatherDaily timer calendar volumes player mopidy cava networks)
for module in "${modules[@]}"; do
    qsw_assert_contains "$SHELL_QML" "moduleEnabled: Settings.$module" "$module uses animated enable/disable state"
done
qsw_assert_contains "$SHELL_QML" 'visible: ScreenTopology.surfacesReady && ScreenTopology.isCurrentScreen(timerWindow.screen) && Settings.timer' 'Timer options overlay keeps its independent parent lifecycle while respecting screen recovery'
qsw_assert_not_contains "$BOTTOM" 'Behavior on offsetX' 'position animation is not enabled before visual review'
qsw_assert_not_contains "$BOTTOM" 'Behavior on offsetY' 'position animation is not enabled before visual review'
qsw_assert_not_contains "$WINDOW" 'Behavior on offsetX' 'dedicated-window position animation remains deferred'
qsw_assert_not_contains "$WINDOW" 'Behavior on offsetY' 'dedicated-window position animation remains deferred'

for file in "$SHELL_QML"; do
    qsw_assert_delimiter_balance "$file" "balanced QML delimiters: ${file#$ROOT/}"
done

printf 'Module toggles fade/scale, content sizes morph, hit-testing clears immediately, coordinate motion remains deferred: OK\n'
