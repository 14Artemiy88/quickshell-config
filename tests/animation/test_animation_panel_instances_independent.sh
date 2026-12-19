#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/tests/lib/assertions.sh"
QML="$ROOT/components/primitives/AnimatedVisibility.qml"
SHELL_QML="$ROOT/shell.qml"

# Animation state and both animation drivers belong to each component instance.
qsw_assert_contains "$QML" 'property real transitionProgress: 0' 'per-instance transition progress property'
qsw_assert_count "$QML" 'target: root' 2 'both animation drivers target the local instance'
qsw_assert_count "$QML" 'property: "transitionProgress"' 2 'both drivers animate local progress'
qsw_assert_not_contains "$QML" 'target: Config' 'no global Config animation target'
qsw_assert_not_contains "$QML" 'target: Settings' 'no global Settings animation target'

# Independently animated windows own their blur geometry and running state.
for instance in calendarVisibility mopidyVisibility settingsVisibility; do
    qsw_assert_contains "$SHELL_QML" "id: $instance" "independent animation instance $instance"
    qsw_assert_contains "$SHELL_QML" "backgroundBlurItem: $instance.blurRegionItem" "$instance owns its blur geometry"
    qsw_assert_contains "$SHELL_QML" "$instance.running" "$instance exposes its own running state"
done

# Networks now uses the same dedicated WidgetWindow/AnimatedVisibility pattern as Mopidy.
qsw_assert_contains "$SHELL_QML" 'id: networksVisibility' 'Networks owns a separate visibility animation instance'
qsw_assert_contains "$SHELL_QML" 'backgroundBlurItem: networksVisibility.blurRegionItem' 'Networks blur follows its actual animated content'
qsw_assert_contains "$SHELL_QML" 'networksVisibility.running' 'Networks keeps its own transition-running state' 

# Each panel keeps a separate visibility flag.
for flag in calendarVisible mopidyVisible networksVisible settingsVisible; do
    qsw_assert_contains "$SHELL_QML" "property bool $flag: false" "independent visibility state $flag"
done

echo 'Concurrent panel animations keep independent progress, blur and visibility state: OK'
